"""Accès GitHub limité à GooGooKart, avec jeton d’installation renouvelé."""
import base64
from datetime import datetime
import hashlib
from http.client import HTTPException
import json
from pathlib import Path
import subprocess
import time
from urllib.error import HTTPError
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, ProxyHandler, Request, build_opener

from artefact import COMMIT, SHA256, TAILLE_MAX, Refus


DEPOT = "Lecvall/GooGooKart"
URL_DEPOT = f"https://github.com/{DEPOT}"
WORKFLOW = "construire.yml"
URL_ACTIONS = f"{URL_DEPOT}/actions/workflows/{WORKFLOW}"
API = "https://api.github.com"
SYSTEME = ("googookart.nginx", "googookart.service", "installer_pi.sh")
POLICES = "goo-goo-kart/ui/polices"


class SansRedirection(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


HTTP = build_opener(ProxyHandler({}), SansRedirection())


class ErreurGitHub(Refus):
    def __init__(self, code):
        self.code = code
        super().__init__(f"GitHub a répondu avec le code HTTP {code}.")


def b64url(octets):
    return base64.urlsafe_b64encode(octets).rstrip(b"=")


def requete(chemin, jeton, donnees=None):
    headers = {
        "Accept": "application/vnd.github+json",
        "Authorization": "Bearer " + jeton,
        "X-GitHub-Api-Version": "2026-03-10",
        "User-Agent": "GoogooBot",
    }
    corps = None
    if donnees is not None:
        corps = json.dumps(donnees).encode()
        headers["Content-Type"] = "application/json"
    return Request(API + chemin, data=corps, headers=headers)


def json_github(chemin, jeton, donnees=None):
    try:
        with HTTP.open(requete(chemin, jeton, donnees), timeout=20) as reponse:
            return json.load(reponse)
    except HTTPError as exc:
        exc.close()
        raise ErreurGitHub(exc.code) from None
    except (OSError, ValueError, HTTPException):
        raise Refus("La réponse de GitHub est indisponible ou illisible.") from None


class JetonInstallation:
    def __init__(self, client_id, installation, cle: Path):
        self.client_id, self.installation, self.cle = client_id, installation, cle
        self.jeton = ""
        self.expiration = 0

    def __call__(self):
        instant = int(time.time())
        if instant < self.expiration - 90:
            return self.jeton
        revendications = {"iat": instant - 60, "exp": instant + 480, "iss": self.client_id}
        message = b".".join((b64url(b'{"alg":"RS256","typ":"JWT"}'), b64url(json.dumps(revendications).encode())))
        try:
            signature = subprocess.run(
                ["/usr/bin/openssl", "dgst", "-sha256", "-sign", str(self.cle)], input=message,
                stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=True, timeout=5,
            ).stdout
        except (OSError, subprocess.SubprocessError):
            raise Refus("Impossible de signer avec la clé privée de l’application GitHub.") from None
        jwt = (message + b"." + b64url(signature)).decode("ascii")
        reponse = json_github(f"/app/installations/{self.installation}/access_tokens", jwt, {
            "repositories": ["GooGooKart"], "permissions": {"actions": "write", "contents": "read"},
        })
        self.jeton = reponse["token"]
        self.expiration = datetime.fromisoformat(reponse["expires_at"]).timestamp()
        return self.jeton


class GitHub:
    def __init__(self, obtenir_jeton):
        self.obtenir_jeton = obtenir_jeton

    def lire(self, chemin, donnees=None):
        return json_github(f"/repos/{DEPOT}{chemin}", self.obtenir_jeton(), donnees)

    def main(self):
        commit = self.lire("/git/ref/heads/main")["object"]["sha"]
        if not COMMIT.fullmatch(commit):
            raise Refus("GitHub a renvoyé un identifiant de commit invalide.")
        return commit

    def commits(self, ancien, nouveau):
        page, commits = 1, []
        while True:
            reponse = self.lire(f"/compare/{ancien}...{nouveau}?per_page=100&page={page}")
            for entree in reponse["commits"]:
                commit = entree["commit"]
                auteur = (commit.get("author") or {}).get("name") or "Auteur inconnu"
                identifiant = (entree.get("author") or {}).get("login")
                commits.append((entree["sha"], auteur, identifiant, commit["message"].split("\n", 1)[0]))
            if len(commits) >= reponse["total_commits"]:
                return commits, reponse["status"]
            if not reponse["commits"]:
                raise Refus("GitHub n’a pas fourni l’intégralité de la comparaison.")
            page += 1

    def configuration(self, commit):
        salons = {item["name"]: item for item in self.lire(f"/contents/salons?ref={commit}")}
        outils = {item["name"]: item for item in self.lire(f"/contents/outils?ref={commit}")}
        polices = {item["name"]: item for item in self.lire(f"/contents/{POLICES}?ref={commit}")}
        police = polices.get("Nunito-Italic.ttf", {})
        systeme = {}
        for nom in SYSTEME:
            entree = salons.get(nom, {})
            if entree.get("type") != "file" or not COMMIT.fullmatch(entree.get("sha", "")):
                raise Refus(f"{nom} est absent ou invalide au commit demandé. Le propriétaire doit intervenir.")
            systeme[nom] = entree["sha"]
        return systeme, ((outils.get("studio-sons") or {}).get("sha"), police.get("sha"))

    def lancer(self, commit):
        reponse = self.lire(f"/actions/workflows/{WORKFLOW}/dispatches", {
            "ref": "main", "inputs": {"commit": commit}, "return_run_details": True,
        })
        identifiant = reponse.get("workflow_run_id")
        if type(identifiant) is not int or identifiant < 1:
            raise Refus("GitHub n’a pas retourné l’identifiant de la construction.")
        return identifiant

    def construction(self, identifiant, commit):
        run = self.lire(f"/actions/runs/{identifiant}")
        if (run["id"] != identifiant or run["head_sha"] != commit or run["head_branch"] != "main"
                or run["event"] != "workflow_dispatch"
                or run["path"].split("@", 1)[0] != f".github/workflows/{WORKFLOW}"):
            raise Refus("La construction GitHub ne correspond pas au commit confirmé.")
        return run["status"], run["conclusion"]

    def telecharger(self, identifiant, commit, cible):
        reponse = self.lire(f"/actions/runs/{identifiant}/artifacts?name=googookart-{commit}")
        artefacts = reponse["artifacts"]
        if (len(artefacts) != 1 or artefacts[0]["name"] != f"googookart-{commit}"
                or artefacts[0]["expired"]):
            raise Refus("L’artefact attendu est absent, ambigu ou expiré.")
        artefact = artefacts[0]
        if artefact["size_in_bytes"] > TAILLE_MAX or type(artefact["id"]) is not int:
            raise Refus("L’artefact GitHub est trop volumineux ou invalide.")
        try:
            with HTTP.open(requete(f"/repos/{DEPOT}/actions/artifacts/{artefact['id']}/zip",
                                   self.obtenir_jeton()), timeout=20):
                raise Refus("GitHub n’a pas fourni d’URL de téléchargement.")
        except HTTPError as exc:
            with exc:
                if exc.code != 302 or not exc.headers.get("Location"):
                    raise Refus(f"Téléchargement de l’artefact refusé par GitHub (HTTP {exc.code}).") from None
                url = exc.headers["Location"]
        destination = urlsplit(url)
        if (destination.scheme != "https" or not destination.hostname or destination.port not in (443, None)
                or destination.username is not None
                or not destination.hostname.endswith((".blob.core.windows.net", ".githubusercontent.com"))):
            raise Refus("L’URL de téléchargement GitHub est inattendue.")
        somme = hashlib.sha256()
        total = 0
        try:
            # La requête signée par GitHub ne reçoit aucun en-tête d’authentification.
            with HTTP.open(Request(url, headers={"User-Agent": "GoogooBot"}), timeout=45) as source:
                with cible.open("xb") as fichier:
                    for bloc in iter(lambda: source.read(1024 * 1024), b""):
                        total += len(bloc)
                        if total > TAILLE_MAX:
                            raise Refus("Le fichier téléchargé dépasse la taille maximale.")
                        somme.update(bloc)
                        fichier.write(bloc)
        except (OSError, HTTPException):
            raise Refus("Le téléchargement de l’artefact a été interrompu.") from None
        digest = artefact.get("digest")
        if digest and (not SHA256.fullmatch(digest.removeprefix("sha256:")) or digest != "sha256:" + somme.hexdigest()):
            raise Refus("L’empreinte de l’archive diffère de celle publiée par GitHub.")
