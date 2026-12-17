"""Règles de confirmation et orchestration, indépendantes de Discord."""
import asyncio
from dataclasses import dataclass, field
import logging
from pathlib import Path
import shutil
import tempfile
import time
from uuid import uuid4

from artefact import Refus
from github import ErreurGitHub, URL_ACTIONS, URL_DEPOT
from installation import ecrire_json, lire_json, synchroniser


LOG = logging.getLogger(__name__)
DUREE_CONFIRMATION = 120
DUREE_CONSTRUCTION = 85 * 60


@dataclass
class Demande:
    action: str
    auteur: int
    identifiant: str = field(default_factory=lambda: uuid4().hex)
    expiration: float = 0.0
    confirmee: bool = False
    cible: str = ""


class Demandes:
    def __init__(self, autorises, horloge=time.monotonic):
        self.autorises = autorises
        self.horloge = horloge
        self.en_cours = None

    def autoriser(self, auteur, action):
        if auteur not in self.autorises:
            LOG.warning("Action %s refusée pour le compte Discord %s", action, auteur)
            raise Refus("Votre compte n’est pas autorisé à effectuer cette opération.")

    def ouverte(self, demande):
        return demande is self.en_cours and not demande.confirmee and self.horloge() < demande.expiration

    def commencer(self, action, auteur):
        self.autoriser(auteur, action)
        autre = self.en_cours
        if autre and (autre.confirmee or not autre.expiration or self.ouverte(autre)):
            raise Refus("Une demande ou une opération est déjà en cours.")
        self.en_cours = Demande(action, auteur)
        return self.en_cours

    def ouvrir(self, demande):
        demande.expiration = self.horloge() + DUREE_CONFIRMATION

    def confirmer(self, demande, auteur):
        self.autoriser(auteur, demande.action)
        if auteur != demande.auteur:
            LOG.warning("Confirmation %s refusée pour le compte Discord %s", demande.identifiant, auteur)
            raise Refus("Seul le compte à l’origine de la commande peut confirmer.")
        if not self.ouverte(demande):
            raise Refus("Cette demande a expiré ou a déjà été confirmée.")
        demande.confirmee = True

    def terminer(self, demande):
        if self.en_cours is demande:
            self.en_cours = None


@dataclass
class Apercu:
    actuelle: str
    cible: str
    joueurs: int
    commits: list
    studio: bool = False
    historique: str = ""


class Gestion:
    def __init__(self, github, installation):
        self.github = github
        self.installation = installation
        self.journal = installation.donnees / "operation.json"

    def effacer_operation(self):
        self.journal.unlink(missing_ok=True)
        synchroniser(self.journal.parent)

    def verifier_configuration(self, ancienne, cible):
        systeme, studio = self.github.configuration(ancienne)
        systeme_cible, studio_cible = self.github.configuration(cible)
        modifies = [nom for nom in systeme if systeme[nom] != systeme_cible[nom]]
        if modifies:
            noms = ", ".join(modifies)
            avertissement = " Le studio de sons a également changé." if studio != studio_cible else ""
            raise Refus(f"Fichiers système modifiés ({noms}). Une intervention du propriétaire est nécessaire."
                        + avertissement)
        self.installation.verifier_configuration(systeme)
        return studio != studio_cible

    def apercu(self, demande):
        versions = self.installation.versions()
        actuelle = self.installation.verifier_active(versions)["commit"]
        if demande.action == "rollback":
            precedente = versions.get("precedente")
            if not precedente:
                raise Refus("Aucune version précédente enregistrée.")
            cible = precedente["commit"]
            commits, studio, historique = [], False, ""
        else:
            cible = self.github.main()
            if actuelle == cible:
                raise Refus(f"Le commit `{cible}` est déjà en ligne.")
            studio = self.verifier_configuration(actuelle, cible)
            commits, historique = self.github.commits(actuelle, cible)
        joueurs = sum(salon["joueurs"] for salon in self.installation.service.salons())
        demande.cible = cible
        return Apercu(actuelle, cible, joueurs, commits, studio, historique)

    async def construire(self, operation, modifier):
        commit = operation["cible"]
        if await asyncio.to_thread(self.github.main) != commit:
            return False
        if "construction" not in operation:
            await modifier("Lancement de la construction sur GitHub Actions.", URL_ACTIONS)
            try:
                operation["construction"] = await asyncio.to_thread(self.github.lancer, commit)
            except Refus:
                if await asyncio.to_thread(self.github.main) != commit:
                    return False
                raise
            operation["limite"] = time.time() + DUREE_CONSTRUCTION
            ecrire_json(self.journal, operation)
        identifiant = operation["construction"]
        lien = lien_construction(operation)
        phases = {"queued": "Construction en file d’attente.", "in_progress": "Construction en cours."}
        derniere = None
        erreurs = 0
        while time.time() < operation["limite"]:
            try:
                statut, conclusion = await asyncio.to_thread(self.github.construction, identifiant, commit)
                erreurs = 0
            except Refus as exc:
                if await asyncio.to_thread(self.github.main) != commit:
                    return False
                if not isinstance(exc, ErreurGitHub) or exc.code != 404 or erreurs == 3:
                    raise
                erreurs += 1
                await asyncio.sleep(5)
                continue
            if statut == "completed":
                if await asyncio.to_thread(self.github.main) != commit:
                    return False
                if conclusion != "success":
                    raise Refus(f"La construction a échoué. Conclusion GitHub : {conclusion}.")
                return True
            if statut != derniere:
                await modifier(phases.get(statut, "En attente de GitHub Actions."), lien)
                derniere = statut
            await asyncio.sleep(10)
        raise Refus("Le délai d’attente de la construction est dépassé.")

    async def executer(self, operation, modifier):
        """Renvoie None si une nouvelle confirmation est nécessaire."""
        auteur = str(operation["auteur"])
        identifiant = operation["identifiant"]
        if operation["action"] == "rollback":
            versions = self.installation.versions()
            if (versions.get("precedente") or {}).get("commit") != operation["cible"]:
                raise Refus("La version précédente a changé. Relancez la commande.")
            await modifier("Restauration des fichiers et contrôle du salon officiel.", None)
            return await asyncio.to_thread(self.installation.rollback, auteur, identifiant)
        if not await self.construire(operation, modifier):
            return None
        lien = lien_construction(operation)
        commit = operation["cible"]
        with tempfile.TemporaryDirectory(dir=self.installation.donnees, prefix="telechargement-") as dossier:
            archive = Path(dossier) / "jeu.zip"
            await modifier("Téléchargement de l’artefact.", lien)
            await asyncio.to_thread(self.github.telecharger, operation["construction"], commit, archive)
            await asyncio.to_thread(self.verifier_configuration,
                                    self.installation.versions()["courante"]["commit"], commit)
            if await asyncio.to_thread(self.github.main) != commit:
                return None
            await modifier("Vérification, sauvegarde, publication et contrôle du salon officiel.", lien)
            return await asyncio.to_thread(self.installation.installer, archive, commit, auteur, identifiant)

    def reprise(self):
        # Une installation locale interrompue est ramenée à la version précédente avant de reprendre Discord.
        resultat = self.installation.recuperer()
        if resultat:
            LOG.info("Reprise locale : %s", resultat)
        for dossier in self.installation.donnees.glob("telechargement-*"):
            if dossier.is_dir() and not dossier.is_symlink():
                shutil.rmtree(dossier, ignore_errors=True)
        return lire_json(self.journal)


def lien_construction(operation):
    if "construction" in operation:
        return f"{URL_DEPOT}/actions/runs/{operation['construction']}"
    return URL_ACTIONS if operation["action"] == "deploy" else None
