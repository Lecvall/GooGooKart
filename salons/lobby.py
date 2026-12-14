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
DELAI = 120  # Deux minutes consécutives sans joueur humain.
CYLINDREES = (50, 100, 150, 200, 500, 1000)
NIVEAUX = ("facile", "normal", "difficile")
PISTES = {
    "voie_lardon": ("La Voie Lardon", "res://modes/course/voie_lardon/voie_lardon.tscn"),
    "blocus_2": ("Le Blocus 2", "res://modes/course/blocus_2/blocus_2.tscn"),
    "googoo": ("Circuit GooGoo", "res://modes/course/googoo/googoo.tscn"),
    "hmigo": ("Maison de Hmigo", "res://modes/course/hmigo/hmigo.tscn"),
}
# Mêmes identifiants que combat.gd (IDS).
OBJETS = ("knacki", "eau", "popups", "bouclier", "mine", "fraises", "pommes", "crane", "lawin", "caca", "drone")
BOTS_OFFICIEL = max(0, min(7, int(os.getenv("SALONS_BOTS_OFFICIEL", "0"))))
URL = "wss://googookart.davidtom.ovh/ws"
salons = {}
creations = {}
verrou = threading.Lock()


def lancer(port, nom, maximum, secret, terrain, nom_terrain, bots, niveau, pilotes_uniques=False, objets=OBJETS,
           *, mode="Bataille", cylindree=150, bot_or=False):
    officiel = port == 9080
    statut = RACINE / "web/statut.json" if officiel else ETATS / str(port)
    statut.unlink(missing_ok=True)
    # Hérite notamment de GOOGOOKART_ADMIN, secret réservé aux processus serveur.
    # Ne jamais ajouter ce secret aux entrées publiques de l'annuaire.
    env = dict(os.environ, GOOGOO_PORT=str(port), GOOGOO_NOM=nom)
    if secret:
        sel = secrets.token_hex(16)
        env.update(GOOGOO_SEL=sel, GOOGOO_EMPREINTE=hashlib.sha256((sel + secret).encode()).hexdigest())
    if mode == "Course":
        options_terrain = ["--mode", "course", "--piste", PISTES[terrain][1],
                           "--cylindree", str(cylindree), "--attendre-humain"]
        if bot_or:
            options_terrain.append("--bot-or")
            bots = max(1, bots)
        identifiant = {"piste_id": terrain, "cylindree": cylindree, "bot_or": bot_or}
    else:
        options_terrain = ["--arene", terrain]
        identifiant = {"arene_id": terrain}
    processus = subprocess.Popen([RACINE / "godot", "--headless", "--audio-driver", "Dummy",
        "--main-pack", RACINE / "goo.pck", "--", "--serveur", "--statut", statut,
        "--joueurs-max", str(maximum), *options_terrain, "--bots", str(bots), "--bots-niveau", niveau,
        "--objets", ",".join(objets), *(["--pilotes-uniques"] if pilotes_uniques else [])], env=env)
    entree = dict(nom=nom, adresse=URL if officiel else f"{URL}/{port}", mode=mode,
                  arene=nom_terrain, max=maximum, mot_de_passe=bool(secret), bots=bots, bots_niveau=niveau,
                  pilotes_uniques=pilotes_uniques, objets=list(objets), **identifiant)
    salons[port] = dict(entree=entree, statut=statut, processus=processus, vide=time.monotonic())
    return entree


def lancer_officiel():
    lancer(9080, "GooGooKart officiel", 8, "", "palais", "Palais d'injustice", BOTS_OFFICIEL, "normal")


def etat(salon):
    try:
        valeurs = json.loads(salon["statut"].read_text())
        if time.time() - valeurs["horodatage"] < 15:
            courant = dict(joueurs=valeurs["joueurs"], etat=valeurs["etat"], bots_presents=valeurs.get("bots", 0),
                           pilotes_pris=valeurs.get("pilotes_pris", []), build=valeurs.get("build", ""))
            if salon["entree"]["mode"] == "Bataille":
                courant["arene"] = valeurs["arene"]
            return courant
    except (OSError, ValueError, KeyError):
        pass
    return dict(joueurs=0, etat="demarrage", bots_presents=0)


def surveiller_salons():
    """Effectue une passe ; appelé sous verrou pour protéger les ports réservés."""
    maintenant = time.monotonic()
    for port, salon in list(salons.items()):
        processus = salon["processus"]
        if processus.poll() is not None:
            del salons[port]
            if port == 9080:
                lancer_officiel()
        elif etat(salon)["joueurs"]:
            salon["vide"] = None
        elif port != 9080:
            if salon["vide"] is None:
                salon["vide"] = maintenant
            if maintenant - salon["vide"] >= DELAI:
                processus.terminate()
                try:
                    processus.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    processus.kill()
                    processus.wait()
                # Le processus est récolté avant de rendre son port disponible.
                salon["statut"].unlink(missing_ok=True)
                del salons[port]


def surveiller():
    while True:
        with verrou:
            surveiller_salons()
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
            bots, niveau = d.get("bots", 0), d.get("bots_niveau", "normal")
            pilotes_uniques = d.get("pilotes_uniques", False)
            objets = d.get("objets", list(OBJETS))
            mode = d["mode"]
            bot_or = d.get("bot_or", False)
            cylindree = d.get("cylindree", 150)
            terrain = d["piste"] if mode == "Course" else d["arene"]
            if not re.fullmatch(r"[\w ’'.-]{1,28}", nom):
                return self.repondre(400, {"erreur": "Nom invalide (1 à 28 caractères simples)."})
            if (type(maximum) is not int or not 2 <= maximum <= 8 or mode not in ("Bataille", "Course")
                    or type(bots) is not int or not 0 <= bots <= 7 or niveau not in NIVEAUX
                    or type(bot_or) is not bool or (bot_or and mode != "Course")
                    or type(pilotes_uniques) is not bool
                    or type(objets) is not list or not objets or not set(objets) <= set(OBJETS)
                    or not isinstance(terrain, str) or not isinstance(secret, str) or len(secret) > 128):
                raise ValueError()
        except (ValueError, KeyError, TypeError, AttributeError):
            return self.repondre(400, {"erreur": "Paramètres de salon invalides."})
        if mode == "Course":
            if type(cylindree) is not int or cylindree not in CYLINDREES:
                return self.repondre(400, {"erreur": "Cylindrée inconnue."})
            if terrain not in PISTES:
                return self.repondre(400, {"erreur": "Piste inconnue ou à venir."})
            nom_terrain, _ = PISTES[terrain]
        else:
            # Le processus officiel publie la liste blanche des scènes présentes dans le pack.
            try:
                arenes = json.loads((RACINE / "web/statut.json").read_text())["arenes_disponibles"]
            except (OSError, KeyError, ValueError):
                return self.repondre(503, {"erreur": "Catalogue des arènes en préparation."})
            if terrain == "essai" or terrain not in arenes:
                return self.repondre(400, {"erreur": "Arène inconnue ou à venir."})
            nom_terrain = arenes[terrain]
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
            entree = lancer(port, nom, maximum, secret, terrain, nom_terrain, bots, niveau, pilotes_uniques,
                            [o for o in OBJETS if o in objets], mode=mode, cylindree=cylindree, bot_or=bot_or)
            creations.setdefault(ip, []).append(maintenant)
        self.repondre(201, entree)


if __name__ == "__main__":
    lancer_officiel()
    threading.Thread(target=surveiller, daemon=True).start()
    ThreadingHTTPServer(("127.0.0.1", 9099), API).serve_forever()
