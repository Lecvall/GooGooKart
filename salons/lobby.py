"""Annuaire et superviseur des processus Godot du Pi."""
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

RACINE = Path.cwd()
ETATS = Path(os.environ["RUNTIME_DIRECTORY"])
LIMITE = min(17, max(1, int(os.getenv("SALONS_MAX", "6"))))
DELAI = int(os.getenv("SALONS_DELAI", "300"))
ARENE = "Arène d’essai"
URL = "wss://googookart.davidtom.ovh/ws"
salons = {}
creations = {}
verrou = threading.Lock()


def lancer(port, nom, maximum, secret):
    officiel = port == 9080
    statut = RACINE / "web/statut.json" if officiel else ETATS / str(port)
    statut.unlink(missing_ok=True)
    env = dict(os.environ, GOOGOO_PORT=str(port), GOOGOO_NOM=nom)
    if secret:
        sel = secrets.token_hex(16)
        env.update(GOOGOO_SEL=sel, GOOGOO_EMPREINTE=hashlib.sha256((sel + secret).encode()).hexdigest())
    processus = subprocess.Popen([RACINE / "godot", "--headless", "--audio-driver", "Dummy",
        "--main-pack", RACINE / "goo.pck", "--", "--serveur", "--statut", statut,
        "--joueurs-max", str(maximum)], env=env)
    entree = dict(nom=nom, adresse=URL if officiel else f"{URL}/{port}", mode="Bataille",
                  arene=ARENE, max=maximum, mot_de_passe=bool(secret), bots=0)
    salons[port] = dict(entree=entree, statut=statut, processus=processus, vide=time.monotonic())
    return entree


def etat(salon):
    try:
        valeurs = json.loads(salon["statut"].read_text())
        if time.time() - valeurs["horodatage"] < 15:
            return dict(joueurs=valeurs["joueurs"], etat=valeurs["etat"])
    except (OSError, ValueError, KeyError):
        pass
    return dict(joueurs=0, etat="demarrage")


def surveiller():
    while True:
        with verrou:
            for port, salon in list(salons.items()):
                processus = salon["processus"]
                if processus.poll() is not None:
                    del salons[port]
                    if port == 9080:
                        lancer(9080, "GooGooKart officiel", 8, "")
                elif etat(salon)["joueurs"]:
                    salon["vide"] = time.monotonic()
                elif port != 9080 and time.monotonic() - salon["vide"] > DELAI:
                    processus.terminate()
        time.sleep(1)


class API(BaseHTTPRequestHandler):
    def repondre(self, code, valeur):
        corps = json.dumps(valeur, ensure_ascii=False).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(corps)))
        self.end_headers()
        self.wfile.write(corps)

    def log_message(self, *args):
        pass

    def do_GET(self):
        if self.path.split("?")[0] != "/api/salons":
            return self.repondre(404, {})
        with verrou:
            liste = [s["entree"] | etat(s) for s in salons.values()]
        self.repondre(200, liste)

    def do_POST(self):
        if self.path != "/api/salons":
            return self.repondre(404, {})
        if self.headers.get_content_type() != "application/json":
            return self.repondre(415, {"erreur": "JSON requis."})
        try:
            taille = int(self.headers.get("Content-Length", 0))
            if not 0 < taille <= 2048:
                raise ValueError()
            d = json.loads(self.rfile.read(taille))
            nom, maximum, secret = d["nom"].strip(), d["max"], d.get("mot_de_passe", "")
            if not re.fullmatch(r"[\w ’'.-]{1,28}", nom):
                return self.repondre(400, {"erreur": "Nom invalide (1 à 28 caractères simples)."})
            if (type(maximum) is not int or not 2 <= maximum <= 8 or d["mode"] != "Bataille"
                    or d["arene"] != ARENE or not isinstance(secret, str) or len(secret) > 128):
                raise ValueError()
        except (ValueError, KeyError, TypeError, AttributeError):
            return self.repondre(400, {"erreur": "Paramètres de salon invalides."})
        ip = self.headers.get("X-Adresse-Joueur", self.client_address[0])
        with verrou:
            maintenant = time.monotonic()
            for adresse in list(creations):
                creations[adresse] = [t for t in creations[adresse] if maintenant - t < 60]
                if not creations[adresse]:
                    del creations[adresse]
            if len(creations.get(ip, [])) >= 5:
                return self.repondre(429, {"erreur": "Patientez une minute avant de recréer un salon."})
            if len(salons) >= LIMITE:
                return self.repondre(409, {"erreur": "Limite de salons atteinte."})
            port = next(p for p in range(9101, 9117) if p not in salons)
            entree = lancer(port, nom, maximum, secret)
            creations.setdefault(ip, []).append(maintenant)
        self.repondre(201, entree)


if __name__ == "__main__":
    lancer(9080, "GooGooKart officiel", 8, "")
    threading.Thread(target=surveiller, daemon=True).start()
    ThreadingHTTPServer(("127.0.0.1", 9099), API).serve_forever()
