"""Tests sans réseau avec une installation, GitHub et Discord simulés."""
import asyncio
from contextlib import closing
import hashlib
import json
import logging
from pathlib import Path
import sqlite3
import stat
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import AsyncMock, MagicMock, patch
import zipfile

from artefact import EXCLUS, FICHIERS_REQUIS, MANIFESTE, Refus, verifier_cartes, verifier_trajectoires
from bot import GoogooBot, SERVEUR
from gestion import DUREE_CONFIRMATION, Demandes, Gestion
from installation import Installation, ServicePi, URL_OFFICIEL, ecrire_json


ANCIEN, NOUVEAU, SUIVANT = "a" * 40, "b" * 40, "c" * 40
BUILD_1, BUILD_2 = "a" * 20, "b" * 20
AUTORISE = 489384997581488128


def pack_trajectoires(build):
    return f"index-{hashlib.sha256(build.encode()).hexdigest()[:16]}.pck"


def contenu(build):
    fichiers = {nom: build.encode() for nom in FICHIERS_REQUIS}
    fichiers[f"web/index-{build[:16]}.js"] = b"moteur"
    fichiers["web/index.html"] = f'<script src="index-{build[:16]}.js"></script>'.encode()
    fichiers["web/index.html.br"] = build.encode()
    if build != BUILD_1:
        pack = pack_trajectoires(build)
        fichiers["web/index.html"] += f'<script>window.GGK_TRAJECTOIRES = {{"voie_lardon":"{pack}"}};</script>'.encode()
        fichiers[f"web/{pack}"] = build.encode()
        fichiers[f"web/{pack}.br"] = b"Brotli"
    return fichiers


def archiver(chemin, *, commit=NOUVEAU, build=BUILD_2, erreur=False, supplement=None):
    fichiers = contenu(build)
    manifeste = {"format": 1, "commit": commit, "build": build, "fichiers": {
        nom: hashlib.sha256(octets).hexdigest() for nom, octets in fichiers.items()
    }}
    if erreur:
        fichiers["goo.pck"] = b"contenu corrompu"
    with zipfile.ZipFile(chemin, "w") as archive:
        archive.writestr(MANIFESTE, json.dumps(manifeste))
        for nom, octets in fichiers.items():
            archive.writestr(nom, octets)
        if supplement:
            archive.writestr(*supplement)


class FauxService:
    def __init__(self, jeu):
        self.jeu = jeu
        self.actions = []
        self.echec = None
        self.actif = True

    def commande(self, commande):
        self.actions.append(commande)
        self.actif = commande == "restart"

    def build(self):
        if not self.actif:
            raise Refus("Salon arrêté.")
        return (self.jeu / "goo.pck").read_text()

    def salons(self):
        return [{"joueurs": 3}, {"joueurs": 2}]

    def attendre(self, build):
        if self.echec and build == BUILD_2:
            self.echec()
        if self.build() != build:
            raise Refus("Contrôle de santé en échec.")


class FauxGitHub:
    def __init__(self, jeu):
        fichiers = ("googookart.nginx", "googookart.service", "installer_pi.sh")
        self.systeme = dict.fromkeys(fichiers, hashlib.sha1(b"blob 3\0sys").hexdigest())
        for nom in fichiers:
            (jeu / nom).write_bytes(b"sys")
        self.tete = NOUVEAU
        self.modifie = False
        self.studio = False
        self.constructions = []

    def main(self):
        return self.tete

    def configuration(self, commit):
        systeme = self.systeme.copy()
        if self.modifie and commit != ANCIEN:
            systeme["googookart.nginx"] = "f" * 40
        return systeme, (str(self.studio and commit != ANCIEN),)

    def commits(self, ancien, nouveau):
        return [(nouveau, "Auteur Git", "auteur-git", "Nouveau circuit")], "ahead"

    def lancer(self, commit):
        self.constructions.append(commit)
        return 42

    def construction(self, identifiant, commit):
        if identifiant != 42 or commit not in self.constructions:
            raise AssertionError("Construction inattendue.")
        return "completed", "success"

    def telecharger(self, identifiant, commit, cible):
        archiver(cible, commit=commit)


class FauxPi(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.racine = Path(self.temp.name)
        self.jeu = self.racine / "jeu"
        self.donnees = self.racine / "bot"
        self.base = self.racine / "speedrun.sqlite3"
        self.archive = self.racine / "artefact.zip"
        (self.jeu / "web").mkdir(parents=True)
        for nom, octets in contenu(BUILD_1).items():
            (self.jeu / nom).write_bytes(octets)
        (self.jeu / "web/bot-or").mkdir()
        (self.jeu / "web/bot-or/trace.json").write_text("à garder")
        for nom in EXCLUS - {"bot-or"}:
            (self.jeu / "web" / nom).write_text("à garder")
        self.db = sqlite3.connect(self.base)
        self.addCleanup(self.db.close)
        self.db.execute("PRAGMA journal_mode=WAL")
        self.db.execute("CREATE TABLE chronos (temps INTEGER)")
        self.db.execute("INSERT INTO chronos VALUES (30)")
        self.db.commit()
        self.service = FauxService(self.jeu)
        self.installation = Installation(self.jeu, self.donnees, self.base, self.service)
        self.verrou = self.installation.verrouiller()
        self.addCleanup(self.verrou.close)
        self.installation.initialiser(ANCIEN, BUILD_1, "Propriétaire", "2026-12-17T00:00:00+00:00")
        self.github = FauxGitHub(self.jeu)
        self.gestion = Gestion(self.github, self.installation)
        self.demandes = Demandes({AUTORISE})
        archiver(self.archive)

    def verifier_version(self, commit, build):
        self.assertEqual(self.installation.versions()["courante"]["commit"], commit)
        self.assertEqual(self.installation.empreintes(), self.installation.versions()["courante"]["fichiers"])
        self.assertEqual(self.service.build(), build)
        for nom in EXCLUS - {"bot-or"}:
            self.assertEqual((self.jeu / "web" / nom).read_text(), "à garder")
        self.assertEqual((self.jeu / "web/bot-or/trace.json").read_text(), "à garder")

    async def preparer_operation(self):
        demande = self.demandes.commencer("deploy", AUTORISE)
        apercu = self.gestion.apercu(demande)
        self.assertEqual(apercu.joueurs, 5)
        self.assertEqual(apercu.commits[0][1], "Auteur Git")
        self.demandes.ouvrir(demande)
        self.demandes.confirmer(demande, AUTORISE)
        return {"action": "deploy", "identifiant": demande.identifiant, "auteur": AUTORISE, "cible": apercu.cible}

    async def test_deploiement_et_retour_arriere_manuel(self):
        operation = await self.preparer_operation()
        messages = []

        async def message(texte, lien):
            messages.append((texte, lien))

        resultat = await self.gestion.executer(operation, message)
        self.assertIn(NOUVEAU, resultat)
        self.assertTrue(any(lien and lien.endswith("/actions/runs/42") for _, lien in messages))
        self.verifier_version(NOUVEAU, BUILD_2)
        version = self.installation.versions()["precedente"]
        copie = self.donnees / "sauvegardes" / version["dossier"] / "speedrun.sqlite3"
        with closing(sqlite3.connect(copie)) as db:
            self.assertEqual(db.execute("SELECT temps FROM chronos").fetchall(), [(30,)])
        self.db.execute("INSERT INTO chronos VALUES (29)")
        self.db.commit()
        self.demandes.terminer(self.demandes.en_cours)
        demande = self.demandes.commencer("rollback", AUTORISE)
        self.assertEqual(self.gestion.apercu(demande).cible, ANCIEN)
        self.demandes.ouvrir(demande)
        self.demandes.confirmer(demande, AUTORISE)
        retour = {"action": "rollback", "identifiant": demande.identifiant, "auteur": AUTORISE, "cible": ANCIEN}
        self.assertIn(ANCIEN, await self.gestion.executer(retour, message))
        self.verifier_version(ANCIEN, BUILD_1)
        self.assertFalse((self.jeu / "web" / pack_trajectoires(BUILD_2)).exists())
        self.assertFalse((self.jeu / "web" / (pack_trajectoires(BUILD_2) + ".br")).exists())
        self.assertEqual(self.db.execute("SELECT temps FROM chronos").fetchall(), [(30,), (29,)])

    async def test_main_change_redemande(self):
        operation = await self.preparer_operation()
        self.github.tete = SUIVANT

        async def message(texte, lien):
            self.fail("Aucune construction ne doit commencer.")

        self.assertIsNone(await self.gestion.executer(operation, message))
        self.assertEqual(self.github.constructions, [])
        self.demandes.terminer(self.demandes.en_cours)
        demande = self.demandes.commencer("deploy", AUTORISE)
        self.assertEqual(self.gestion.apercu(demande).cible, SUIVANT)
        self.assertFalse(demande.confirmee)

    async def test_main_change_pendant_la_construction(self):
        operation = await self.preparer_operation()

        async def message(texte, lien):
            self.github.tete = SUIVANT

        self.assertIsNone(await self.gestion.executer(operation, message))
        self.assertEqual(self.github.constructions, [NOUVEAU])
        self.assertEqual(self.service.actions, [])

    def test_refus_si_fichier_systeme_modifie(self):
        demande = self.demandes.commencer("deploy", AUTORISE)
        self.github.modifie = True
        self.github.studio = True
        with self.assertRaisesRegex(Refus, "googookart.nginx.*propriétaire.*studio de sons"):
            self.gestion.apercu(demande)
        self.assertEqual(self.github.constructions, [])

    def test_signale_studio_hors_perimetre(self):
        demande = self.demandes.commencer("deploy", AUTORISE)
        self.github.studio = True
        self.assertTrue(self.gestion.apercu(demande).studio)

    def test_empreinte_fausse(self):
        archiver(self.archive, erreur=True)
        with self.assertRaisesRegex(Refus, "SHA-256"):
            self.installation.installer(self.archive, NOUVEAU, str(AUTORISE), "empreinte")
        self.verifier_version(ANCIEN, BUILD_1)
        self.assertEqual(self.service.actions, [])

    def test_trajectoires_referencees(self):
        donnees = contenu(BUILD_2)
        sommes = {nom: hashlib.sha256(octets).hexdigest() for nom, octets in donnees.items()}
        page = donnees["web/index.html"].decode()
        verifier_trajectoires(page, sommes)
        pack = f"web/{pack_trajectoires(BUILD_2)}"
        for absent in (pack, pack + ".br"):
            with self.subTest(absent=absent), self.assertRaises(Refus):
                verifier_trajectoires(page, {nom: somme for nom, somme in sommes.items() if nom != absent})
        with self.assertRaises(Refus):
            verifier_trajectoires(page, sommes | {pack: "0" * 64})

    def test_taille_carte_referencee(self):
        octets = b"Carte du Palais"
        somme = hashlib.sha256(octets).hexdigest()
        nom = f"index-{somme[:16]}.pck"
        (self.jeu / "web" / nom).write_bytes(octets)
        sommes = {"web/" + nom: somme, "web/" + nom + ".br": "0" * 64}
        fiches = {"res://arenes/palais/palais.tscn": {"nom": nom, "taille": len(octets)}}
        verifier_cartes(f"window.GGK_CARTES = {json.dumps(fiches)};", sommes, self.jeu / "web")
        fiches["res://arenes/palais/palais.tscn"]["taille"] += 1
        with self.assertRaises(Refus):
            verifier_cartes(f"window.GGK_CARTES = {json.dumps(fiches)};", sommes, self.jeu / "web")

    def test_commit_archive_inattendu(self):
        with self.assertRaisesRegex(Refus, "commit"):
            self.installation.installer(self.archive, SUIVANT, str(AUTORISE), "autre")
        self.assertEqual(self.service.actions, [])

    def test_archive_piegee(self):
        lien = zipfile.ZipInfo("web/lien")
        lien.create_system = 3
        lien.external_attr = (stat.S_IFLNK | 0o777) << 16
        for supplement in (("../../intrusion", b""), ("/intrusion", b""), (lien, b"../../intrusion"),
                           ("web/statut.json", b""), ("installer_pi.sh", b"")):
            with self.subTest(supplement=supplement):
                archiver(self.archive, supplement=supplement)
                with self.assertRaises(Refus):
                    self.installation.installer(self.archive, NOUVEAU, str(AUTORISE), "zip")
        self.assertFalse((self.racine / "intrusion").exists())
        self.verifier_version(ANCIEN, BUILD_1)
        self.assertEqual(self.service.actions, [])

    def test_arret_sante_retablit_ancienne_version(self):
        def echouer():
            raise Refus("Contrôle de santé en échec.")

        self.service.echec = echouer
        with self.assertLogs("installation", level=logging.ERROR):
            resultat = self.installation.installer(self.archive, NOUVEAU, str(AUTORISE), "sante")
        self.assertIn("Contrôle de santé en échec", resultat)
        self.assertIn("Version précédente", resultat)
        self.verifier_version(ANCIEN, BUILD_1)
        self.assertEqual(self.service.actions, ["stop", "restart", "stop", "restart"])
        self.assertFalse(self.installation.versions().get("transaction"))

    def test_reprise_apres_redemarrage(self):
        def interrompre():
            raise SystemExit(1)

        self.service.echec = interrompre
        operation = {"action": "deploy", "identifiant": "interruption", "construction": 42}
        ecrire_json(self.gestion.journal, operation)
        with self.assertRaises(SystemExit):
            self.installation.installer(self.archive, NOUVEAU, str(AUTORISE), operation["identifiant"])
        self.assertEqual(self.service.build(), BUILD_2)
        reprise = Installation(self.jeu, self.donnees, self.base, self.service)
        self.assertEqual(Gestion(self.github, reprise).reprise(), operation)
        self.verifier_version(ANCIEN, BUILD_1)
        self.assertIn("a redémarré", reprise.versions()["resultat"]["message"])
        self.assertFalse(reprise.versions().get("transaction"))

    def test_rollback_sqlite_incompatible(self):
        self.installation.installer(self.archive, NOUVEAU, str(AUTORISE), "migration")
        self.db.execute("CREATE TABLE circuits (nom TEXT)")
        self.db.commit()
        with self.assertRaisesRegex(Refus, "schéma SQLite"):
            self.installation.rollback(str(AUTORISE), "rollback")
        self.verifier_version(NOUVEAU, BUILD_2)

    def test_echec_migration_garde_base_et_retablit_les_fichiers(self):
        def migrer():
            self.db.execute("CREATE TABLE circuits (nom TEXT)")
            self.db.commit()
            raise Refus("Service incompatible.")

        self.service.echec = migrer
        with self.assertLogs("installation", level=logging.ERROR):
            message = self.installation.installer(self.archive, NOUVEAU, str(AUTORISE), "migration")
        self.assertIn("schéma SQLite a changé", message)
        self.assertFalse(self.service.actif)
        self.assertEqual((self.jeu / "goo.pck").read_text(), BUILD_1)
        self.assertEqual(self.db.execute("SELECT nom FROM circuits").fetchall(), [])
        self.assertTrue(self.installation.versions()["transaction"]["publication"])

    def test_fichiers_web_avant_page(self):
        from installation import copier
        copies = []

        def observer(source, destination, mode=0o600):
            if destination.is_relative_to(self.jeu / "web"):
                copies.append(destination.name)
                self.assertTrue((self.jeu / f"web/index-{BUILD_1[:16]}.js").exists())
            copier(source, destination, mode)

        with patch("installation.copier", side_effect=observer):
            self.installation.installer(self.archive, NOUVEAU, str(AUTORISE), "web")
        self.assertLess(copies.index(f"index-{BUILD_2[:16]}.js"), copies.index("index.html.br"))
        for nom in [pack_trajectoires(BUILD_2), pack_trajectoires(BUILD_2) + ".br"]:
            self.assertLess(copies.index(nom), copies.index("index.html.br"))
        self.assertEqual(copies[-1], "index.html")

    def test_fichiers_modifies_hors_bot(self):
        (self.jeu / "lobby.py").write_text("déploiement manuel")
        with self.assertRaisesRegex(Refus, "hors du bot"):
            self.installation.installer(self.archive, NOUVEAU, str(AUTORISE), "manuel")
        self.assertEqual(self.service.actions, [])

    def test_verrou_interprocessus(self):
        with self.assertRaisesRegex(Refus, "autre|déjà"):
            self.installation.verrouiller()

    async def test_resultat_reprise_sur_le_meme_message_discord(self):
        operation = await self.preparer_operation()
        operation.update(salon=246, message=135)
        ecrire_json(self.gestion.journal, operation)
        self.installation.installer(self.archive, NOUVEAU, str(AUTORISE), operation["identifiant"])
        message = SimpleNamespace(edit=AsyncMock(), id=135)
        salon = SimpleNamespace(guild=SERVEUR, fetch_message=AsyncMock(return_value=message))
        bot = GoogooBot(self.gestion, SimpleNamespace(autorises={AUTORISE}), self.gestion.reprise())
        with patch.object(bot, "fetch_channel", AsyncMock(return_value=salon)) as fetch:
            await bot.on_ready()
        fetch.assert_awaited_once_with(246)
        salon.fetch_message.assert_awaited_once_with(135)
        message.edit.assert_awaited_once()
        self.assertIn("Le bot a redémarré.", message.edit.call_args.kwargs["content"])
        self.assertIn(NOUVEAU, message.edit.call_args.kwargs["content"])
        self.assertFalse(self.gestion.journal.exists())
        self.assertEqual(bot.intents.value, 0)
        self.assertEqual({cmd.name for cmd in bot.tree.get_commands(guild=SERVEUR)}, {"version", "deploy", "rollback"})
        self.assertEqual(bot.tree.get_commands(), [])


class Confirmations(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.temps = 60
        self.demandes = Demandes({AUTORISE, 123}, horloge=lambda: self.temps)

    def test_utilisateur_refuse_et_journalise(self):
        with self.assertLogs("gestion", level=logging.WARNING) as journal:
            with self.assertRaisesRegex(Refus, "pas autorisé"):
                self.demandes.commencer("deploy", 456)
        self.assertIn("456", journal.output[0])

    def test_confirmation_par_une_autre_personne(self):
        demande = self.demandes.commencer("deploy", AUTORISE)
        self.demandes.ouvrir(demande)
        with self.assertLogs("gestion", level=logging.WARNING):
            with self.assertRaisesRegex(Refus, "à l’origine"):
                self.demandes.confirmer(demande, 123)
        self.assertFalse(demande.confirmee)
        self.demandes.confirmer(demande, AUTORISE)
        with self.assertRaisesRegex(Refus, "déjà"):
            self.demandes.confirmer(demande, AUTORISE)

    def test_expiration(self):
        demande = self.demandes.commencer("deploy", AUTORISE)
        self.demandes.ouvrir(demande)
        self.temps += DUREE_CONFIRMATION
        with self.assertRaisesRegex(Refus, "expiré"):
            self.demandes.confirmer(demande, AUTORISE)
        self.assertIsNot(self.demandes.commencer("deploy", AUTORISE), demande)

    async def test_deux_demandes_simultanees(self):
        async def demander(action, auteur):
            return self.demandes.commencer(action, auteur)

        resultats = await asyncio.gather(demander("deploy", AUTORISE), demander("rollback", 123),
                                         return_exceptions=True)
        self.assertEqual(sum(isinstance(r, Refus) for r in resultats), 1)
        self.assertEqual(self.demandes.en_cours, resultats[0])


class ControleSante(unittest.TestCase):
    def test_api_locale_salon_officiel(self):
        reponse = MagicMock(status=200)
        reponse.__enter__.return_value = reponse
        reponse.read.return_value = json.dumps([
            {"adresse": URL_OFFICIEL + "/9101", "joueurs": 4, "etat": "attente", "build": BUILD_1},
            {"adresse": URL_OFFICIEL, "joueurs": 2, "etat": "attente", "build": BUILD_2},
        ]).encode()
        with patch("installation.HTTPConnection") as http:
            http.return_value.getresponse.return_value = reponse
            self.assertEqual(ServicePi().build(), BUILD_2)
            http.assert_called_once_with("127.0.0.1", 9099, timeout=3)
            http.return_value.request.assert_called_once_with("GET", "/api/salons")

    def test_salon_officiel_en_demarrage(self):
        service = ServicePi()
        with patch.object(service, "salons", return_value=[
            {"adresse": URL_OFFICIEL, "joueurs": 0, "etat": "demarrage", "build": BUILD_2},
        ]):
            with self.assertRaisesRegex(Refus, "pas encore"):
                service.build()
