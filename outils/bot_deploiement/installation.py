"""Publication auditée et retour arrière local sur le Pi."""
from contextlib import closing
from datetime import datetime, timezone
import fcntl
import hashlib
from http.client import HTTPConnection, HTTPException
import json
import logging
import os
from pathlib import Path
import shutil
import sqlite3
import subprocess
import tempfile
import time
from uuid import uuid4

from artefact import BUILD, COMMIT, EXCLUS, FICHIERS_JEU, FICHIERS_REQUIS, Refus, empreinte, extraire


LOG = logging.getLogger(__name__)
URL_OFFICIEL = "wss://googookart.davidtom.ovh/ws"
PREFIXE_TEMP = ".ggk-deploiement-"


def maintenant():
    return datetime.now(timezone.utc).isoformat()


def lire_json(chemin, defaut=None):
    try:
        return json.loads(chemin.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return defaut


def synchroniser(dossier):
    fd = os.open(dossier, os.O_RDONLY | os.O_DIRECTORY)
    try:
        os.fsync(fd)
    finally:
        os.close(fd)


def creer_dossier(dossier, mode=0o700):
    if dossier.is_symlink() or (dossier.exists() and not dossier.is_dir()):
        raise Refus("Répertoire local invalide. Une intervention du propriétaire est nécessaire.")
    if not dossier.exists():
        creer_dossier(dossier.parent, mode)
        dossier.mkdir(mode=mode)
        dossier.chmod(mode)
        synchroniser(dossier.parent)


def ecrire_atomiquement(chemin, ecrire, mode):
    with tempfile.NamedTemporaryFile(dir=chemin.parent, prefix=PREFIXE_TEMP, delete=False) as fichier:
        temp = Path(fichier.name)
        try:
            ecrire(fichier)
            fichier.flush()
            os.fchmod(fichier.fileno(), mode)
            os.fsync(fichier.fileno())
            os.replace(temp, chemin)
            synchroniser(chemin.parent)
        finally:
            temp.unlink(missing_ok=True)


def ecrire_json(chemin, document):
    octets = (json.dumps(document, indent=2, ensure_ascii=False) + "\n").encode()
    ecrire_atomiquement(chemin, lambda f: f.write(octets), 0o600)


def copier(source, cible, mode=0o600):
    creer_dossier(cible.parent, 0o755 if mode == 0o644 else 0o700)

    def ecrire(destination):
        with source.open("rb") as fichier:
            shutil.copyfileobj(fichier, destination)
    ecrire_atomiquement(cible, ecrire, mode)


class ServicePi:
    def salons(self):
        try:
            with closing(HTTPConnection("127.0.0.1", 9099, timeout=3)) as connexion:
                connexion.request("GET", "/api/salons")
                with connexion.getresponse() as reponse:
                    liste = json.loads(reponse.read(256 * 1024)) if reponse.status == 200 else None
            if (isinstance(liste, list) and all(
                    isinstance(s, dict) and type(s.get("joueurs")) is int and s["joueurs"] >= 0
                    and isinstance(s.get("etat"), str) for s in liste)):
                return liste
        except (OSError, ValueError, HTTPException):
            pass
        raise Refus("L’API locale des salons ne répond pas correctement.")

    def build(self):
        for salon in self.salons():
            if salon.get("adresse") == URL_OFFICIEL and salon["etat"] != "demarrage":
                build = salon.get("build")
                if isinstance(build, str) and BUILD.fullmatch(build):
                    return build
        raise Refus("Le salon officiel ne fournit pas encore de version réseau.")

    def commande(self, commande):
        try:
            subprocess.run(
                ["/usr/bin/systemctl", "--user", commande, "googookart.service"],
                check=True, timeout=45,
            )
        except (subprocess.SubprocessError, OSError) as exc:
            raise Refus(f"Échec de systemctl ({commande}) pour googookart.service.") from exc

    def attendre(self, build):
        fin = time.monotonic() + 40
        while time.monotonic() < fin:
            try:
                if self.build() == build:
                    return
            except Refus:
                pass
            time.sleep(1)
        raise Refus(f"Le salon officiel n’a pas annoncé la version réseau {build} après le redémarrage.")


def connexion_base(base):
    return sqlite3.connect(base.as_uri() + "?mode=ro", uri=True, timeout=5)


def schema(base):
    with closing(connexion_base(base)) as db:
        version = db.execute("PRAGMA user_version").fetchone()[0]
        lignes = db.execute(
            "SELECT type, name, tbl_name, sql FROM sqlite_schema "
            "WHERE name NOT LIKE 'sqlite_%' ORDER BY type, name"
        ).fetchall()
    return [version, [list(ligne) for ligne in lignes]]


def sauvegarder_base(base, destination):
    destination.touch(mode=0o600, exist_ok=False)
    with closing(connexion_base(base)) as source, closing(sqlite3.connect(destination)) as copie:
        source.backup(copie)
        if copie.execute("PRAGMA quick_check").fetchall() != [("ok",)]:
            raise Refus("La sauvegarde SQLite a échoué au contrôle d’intégrité.")
    with destination.open("rb") as fichier:
        os.fsync(fichier.fileno())
    synchroniser(destination.parent)


class Installation:
    def __init__(self, jeu, donnees, base, service=None):
        self.jeu, self.donnees, self.base = jeu, donnees, base
        self.service = service or ServicePi()
        self.etat = donnees / "versions.json"
        self.sauvegardes = donnees / "sauvegardes"

    def verrouiller(self):
        creer_dossier(self.donnees)
        fichier = (self.donnees / "verrou").open("a")
        try:
            fcntl.flock(fichier, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError as exc:
            fichier.close()
            raise Refus("Une instance du bot ou de l’installateur est déjà active.") from exc
        return fichier  # Le verrou OS dure aussi longtemps que le processus du bot.

    def versions(self):
        return lire_json(self.etat, {})

    def fichiers(self):
        for dossier in (self.jeu, self.jeu / "web"):
            if dossier.is_symlink() or not dossier.is_dir():
                raise Refus("L’arborescence du jeu sur le Pi est invalide.")
        yield from (self.jeu / nom for nom in sorted(FICHIERS_JEU) if (self.jeu / nom).exists()
                    or (self.jeu / nom).is_symlink())
        for racine, dirs, noms in os.walk(self.jeu / "web"):
            dirs[:] = sorted(nom for nom in dirs if nom not in EXCLUS)
            for nom in dirs:
                if (Path(racine) / nom).is_symlink():
                    raise Refus("Lien présent dans l’arborescence web du Pi.")
            for nom in sorted(noms):
                if nom not in EXCLUS and not nom.startswith(PREFIXE_TEMP):
                    yield Path(racine) / nom

    def empreintes(self, sauvegarde=None):
        resultat = {}
        for source in self.fichiers():
            if source.is_symlink() or not source.is_file():
                raise Refus("Fichier local absent, spécial ou lié dans le dossier du jeu.")
            nom = source.relative_to(self.jeu).as_posix()
            if sauvegarde is not None:
                cible = sauvegarde / nom
                copier(source, cible)
                resultat[nom] = empreinte(cible)
            else:
                resultat[nom] = empreinte(source)
        if not FICHIERS_REQUIS.issubset(resultat):
            raise Refus("Des fichiers du jeu manquent sur le Pi.")
        return resultat

    def initialiser(self, commit, build, auteur, date):
        if not COMMIT.fullmatch(commit) or not BUILD.fullmatch(build):
            raise Refus("Il faut un commit Git complet et une version réseau de 20 caractères hexadécimaux.")
        if self.versions().get("transaction"):
            raise Refus("La transaction précédente doit être résolue avant l’initialisation.")
        if self.service.build() != build:
            raise Refus("Le salon officiel annonce une autre version réseau.")
        ecrire_json(self.etat, {"courante": {
            "commit": commit, "build": build, "auteur": auteur, "date": date,
            "fichiers": self.empreintes(), "schema": schema(self.base),
        }})
        self.nettoyer()

    def verifier_active(self, versions):
        if versions.get("transaction"):
            raise Refus("Une restauration est en attente. Une intervention du propriétaire est nécessaire.")
        active = versions.get("courante")
        if not active:
            raise Refus("La version en ligne doit d’abord être déclarée par le propriétaire.")
        if self.service.build() != active["build"]:
            raise Refus("La version en ligne diffère de l’état du bot. Le propriétaire doit la déclarer de nouveau.")
        return active

    def verifier_configuration(self, config):
        for nom, somme in config.items():
            chemin = self.jeu / nom
            if chemin.is_symlink() or not chemin.is_file():
                raise Refus(f"{nom} manque sur le Pi. Une intervention du propriétaire est nécessaire.")
            contenu = chemin.read_bytes()
            blob = hashlib.sha1(f"blob {len(contenu)}\0".encode() + contenu).hexdigest()
            if blob != somme:
                raise Refus(f"{nom} diffère sur le Pi. Une intervention du propriétaire est nécessaire.")

    def publier(self, source, fichiers, *, fichiers_reprise=None):
        existants = set()
        for chemin in self.fichiers():
            relatif = chemin.relative_to(self.jeu).as_posix()
            if chemin.is_symlink() or not chemin.is_file():
                raise Refus("Fichier local spécial dans le dossier du jeu.")
            existants.add(relatif)
        if fichiers_reprise is not None and existants - fichiers.keys() - fichiers_reprise.keys():
            raise Refus("Un fichier extérieur à la transaction a été trouvé sur le Pi.")
        # Après une interruption, les dossiers des deux versions peuvent coexister.
        # Les noms gérés sont tous des fichiers. Les conflits fichier/répertoire bloquent la publication.
        for nom in fichiers:
            cible = self.jeu / nom
            if cible.exists() and not cible.is_file():
                raise Refus("Un fichier de la version entre en conflit avec un dossier local.")
            for parent in Path(nom).parents:
                chemin = self.jeu / parent
                if chemin.is_symlink() or (chemin.exists() and not chemin.is_dir()):
                    raise Refus("Un dossier de la version entre en conflit avec un fichier local.")
        page = ["web/index.html.br", "web/index.html"]
        for nom in sorted(set(fichiers) - set(page)) + [nom for nom in page if nom in fichiers]:
            cible = self.jeu / nom
            if nom not in existants or empreinte(cible) != fichiers[nom]:
                copier(source / nom, cible, mode=0o644)
        # Les anciens fichiers à empreinte disparaissent après les deux variantes de la page.
        inutiles = existants - fichiers.keys()
        if "web/index.html.br" in inutiles:
            ancien_brotli = self.jeu / "web/index.html.br"
            ancien_brotli.unlink()
            synchroniser(ancien_brotli.parent)
            inutiles.remove("web/index.html.br")
        for nom in sorted(inutiles):
            chemin = self.jeu / nom
            chemin.unlink()
            synchroniser(chemin.parent)
        for racine, dirs, noms in os.walk(self.jeu / "web"):
            dirs[:] = [nom for nom in dirs if nom not in EXCLUS]
            for nom in noms:
                if nom.startswith(PREFIXE_TEMP):
                    (Path(racine) / nom).unlink(missing_ok=True)
        # Python valide son cache à la seconde près et par taille. Un aller-retour
        # entre deux modules de même taille peut sinon recharger l’ancien bytecode.
        cache = self.jeu / "__pycache__"
        if cache.is_dir() and not cache.is_symlink():
            for nom in FICHIERS_JEU:
                if nom.endswith(".py"):
                    for fichier in cache.glob(f"{Path(nom).stem}.*.pyc"):
                        fichier.unlink(missing_ok=True)

    def installer(self, archive, commit, auteur, identifiant):
        with tempfile.TemporaryDirectory(dir=self.donnees, prefix="extraction-") as dossier:
            source = Path(dossier)
            manifeste = extraire(archive, source, commit)
            cible = {k: manifeste[k] for k in ("commit", "build", "fichiers")}
            return self.basculer(source, cible, auteur, identifiant)

    def rollback(self, auteur, identifiant):
        precedente = self.versions().get("precedente")
        if not precedente:
            raise Refus("Aucune version précédente enregistrée.")
        source = self.sauvegardes / precedente["dossier"] / "jeu"
        self.verifier_sauvegarde(source, precedente["fichiers"])
        return self.basculer(source, precedente, auteur, identifiant)

    @staticmethod
    def verifier_sauvegarde(source, fichiers):
        for nom, somme in fichiers.items():
            chemin = source / nom
            if chemin.is_symlink() or not chemin.is_file() or empreinte(chemin) != somme:
                raise Refus("La sauvegarde des fichiers de la version précédente est invalide.")

    def basculer(self, source, cible, auteur, identifiant):
        versions = self.versions()
        active = self.verifier_active(versions)
        if cible.get("schema") is not None and schema(self.base) != cible["schema"]:
            raise Refus("Le schéma SQLite a changé depuis cette version. Le propriétaire doit intervenir.")
        sauvegarde = self.sauvegardes / uuid4().hex
        creer_dossier(sauvegarde)
        try:
            if self.empreintes(sauvegarde / "jeu") != active["fichiers"]:
                raise Refus("Les fichiers ont changé hors du bot. Le propriétaire doit déclarer la version en ligne.")
            ancienne = active | {"dossier": sauvegarde.name, "schema": schema(self.base)}
            transaction = {"identifiant": identifiant, "ancienne": ancienne, "cible": cible}
            cible = {k: cible[k] for k in ("commit", "build", "fichiers")}
            ecrire_json(self.etat, versions | {"transaction": transaction})
            self.service.commande("stop")
            ancienne["schema"] = schema(self.base)
            sauvegarder_base(self.base, sauvegarde / "speedrun.sqlite3")
            if transaction["cible"].get("schema", ancienne["schema"]) != ancienne["schema"]:
                raise Refus("Le schéma SQLite a changé pendant la préparation.")
            # Cette étape précède toute mutation des fichiers et permet une reprise après coupure.
            transaction["publication"] = True
            ecrire_json(self.etat, versions | {"transaction": transaction})
            self.publier(source, cible["fichiers"])
            self.service.commande("restart")
            self.service.attendre(cible["build"])
            cible.update(auteur=auteur, date=maintenant(), schema=schema(self.base))
            message = f"Version `{cible['commit']}` en ligne (réseau `{cible['build']}`)."
            if cible["schema"] != ancienne["schema"]:
                message += " Le schéma SQLite a changé. Un retour arrière peut nécessiter le propriétaire."
            ecrire_json(self.etat, {"courante": cible, "precedente": ancienne,
                                  "resultat": {"identifiant": identifiant, "message": message}})
        except BaseException as exc:
            enregistre = self.versions()
            if not enregistre.get("transaction"):
                if (enregistre.get("precedente") or {}).get("dossier") != sauvegarde.name:
                    shutil.rmtree(sauvegarde, ignore_errors=True)
                raise
            if not isinstance(exc, Exception):
                raise  # La reprise journalisée traite aussi une coupure pendant l’opération.
            raison = str(exc) if isinstance(exc, Refus) else "Erreur locale pendant l’installation."
            LOG.exception("Installation interrompue (opération %s)", identifiant)
            return self.recuperer(raison)
        self.nettoyer()
        return message

    def recuperer(self, raison="Le bot a redémarré pendant l’installation."):
        versions = self.versions()
        transaction = versions.get("transaction")
        if not transaction:
            self.nettoyer()
            return None
        ancienne = transaction["ancienne"]
        sauvegarde = self.sauvegardes / ancienne["dossier"]
        try:
            self.service.commande("stop")
            if transaction.get("publication"):
                self.verifier_sauvegarde(sauvegarde / "jeu", ancienne["fichiers"])
                self.publier(sauvegarde / "jeu", ancienne["fichiers"],
                             fichiers_reprise=transaction["cible"]["fichiers"])
                if schema(self.base) != ancienne["schema"]:
                    raise Refus("Les fichiers précédents sont rétablis. Le schéma SQLite a changé et le service "
                                "reste arrêté. Le propriétaire doit examiner la base et sa sauvegarde.")
            self.service.commande("restart")
            self.service.attendre(ancienne["build"])
        except Exception as exc:
            LOG.exception("Restauration à terminer par le propriétaire. Sauvegarde %s", sauvegarde)
            detail = str(exc) if isinstance(exc, Refus) else "Erreur locale pendant la restauration."
            message = f"{raison} {detail} Une intervention du propriétaire est nécessaire."
            ecrire_json(self.etat, versions | {"resultat": {
                "identifiant": transaction["identifiant"], "message": message,
            }})
            return message
        message = f"{raison} Version précédente `{ancienne['commit']}` rétablie. Base SQLite conservée."
        ecrire_json(self.donnees / "derniere_tentative.json", {"dossier": sauvegarde.name})
        del versions["transaction"]
        versions["resultat"] = {"identifiant": transaction["identifiant"], "message": message}
        ecrire_json(self.etat, versions)
        self.nettoyer()
        return message

    def nettoyer(self):
        versions = self.versions()
        if versions.get("transaction"):
            return
        precedente = versions.get("precedente", {})
        tentative = lire_json(self.donnees / "derniere_tentative.json", {})
        gardes = {precedente.get("dossier"), tentative.get("dossier")}
        for dossier in (*self.sauvegardes.glob("*"), *self.donnees.glob("extraction-*")):
            if dossier.name not in gardes and dossier.is_dir() and not dossier.is_symlink():
                shutil.rmtree(dossier, ignore_errors=True)
