"""Annuaire et superviseur des processus Godot du Pi."""
from contextlib import closing
import sqlite3
from urllib.parse import parse_qs, urlsplit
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
CYLINDREES = (300, 500, 1000)
CYLINDREE_DEFAUT = 300
NIVEAUX = ("facile", "normal", "difficile")
PISTES = {
    "voie_lardon": ("La Voie Lardon", "res://modes/course/voie_lardon/voie_lardon.tscn"),
    "blocus_2": ("Le Blocus 2", "res://modes/course/blocus_2/blocus_2.tscn"),
    "googoo": ("Circuit GooGoo", "res://modes/course/googoo/googoo.tscn"),
    "hmigo": ("Maison de Hmigo", "res://modes/course/hmigo/hmigo.tscn"),
    "alpinus": ("Club Alpinus", "res://modes/course/alpinus/alpinus.tscn"),
}
# Mêmes identifiants que combat.gd (IDS).
OBJETS = ("knacki", "eau", "popups", "bouclier", "mine", "fraises", "pommes", "crane", "lawin", "caca", "drone")
BOTS_OFFICIEL = max(0, min(7, int(os.getenv("SALONS_BOTS_OFFICIEL", "0"))))
URL = "wss://googookart.davidtom.ovh/ws"
salons = {}
creations = {}
verrou = threading.Lock()
BASE = Path.home() / ".local/share/googookart/speedrun.sqlite3"
# Régénéré à chaque démarrage, uniquement transmis aux courses classées ou avec défi or.
JETON = secrets.token_hex(32)


def initialiser():
    BASE.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with closing(sqlite3.connect(BASE)) as db:
        db.execute("""CREATE TABLE IF NOT EXISTS records (
            piste TEXT, cc INTEGER, pseudo TEXT, pilote TEXT, temps INTEGER,
            meilleur INTEGER, passages TEXT, date TEXT,
            PRIMARY KEY (piste, cc, pseudo))""")
        db.execute("CREATE INDEX IF NOT EXISTS ordre ON records(piste, cc, temps, pseudo)")
        db.execute("""CREATE TABLE IF NOT EXISTS victoires_or (
            pseudo TEXT NOT NULL, piste TEXT NOT NULL, date TEXT NOT NULL,
            PRIMARY KEY (pseudo, piste))""")


def progression(pseudo, victoire=None):
    if not isinstance(pseudo, str) or not pseudo.strip() or len(pseudo) > 24 or not pseudo.isprintable():
        raise ValueError()
    with closing(sqlite3.connect(BASE)) as db, db:
        if victoire is not None:
            piste, cc = victoire["piste"], victoire["cylindree"]
            if piste not in PISTES or type(cc) is not int or cc != 1000:
                raise ValueError()
            db.execute("""INSERT INTO victoires_or VALUES (?,?,datetime('now'))
                ON CONFLICT(pseudo,piste) DO NOTHING""", (pseudo, piste))
        battus = {r[0] for r in db.execute("SELECT piste FROM victoires_or WHERE pseudo=?", (pseudo,))}
        return {"circuits": [p for p in PISTES if p in battus], "total": len(PISTES),
                "debloque": bool(PISTES) and PISTES.keys() <= battus}


def classement(piste, cc, pseudo, course=None):
    if piste not in PISTES or type(cc) is not int or cc not in CYLINDREES:
        raise ValueError()
    if not isinstance(pseudo, str) or len(pseudo) > 24 or not pseudo.isprintable():
        raise ValueError()
    with closing(sqlite3.connect(BASE)) as db, db:
        db.row_factory = sqlite3.Row
        reponse = {}
        if course is not None:
            passages, pilote = course["passages"], course["pilote"]
            if (not pseudo.strip() or not isinstance(pilote, str) or not re.fullmatch("[a-z_]{1,32}", pilote)
                    or not isinstance(passages, list) or not 1 <= len(passages) <= 99
                    or any(type(t) is not int or not 0 < t <= 2147483647 for t in passages)):
                raise ValueError()
            meilleur = min(b - a for a, b in zip([0] + passages, passages))
            if meilleur <= 0:
                raise ValueError()
            temps = passages[-1]
            changement = db.execute("""INSERT INTO records VALUES (?,?,?,?,?,?,?,datetime('now'))
                ON CONFLICT(piste,cc,pseudo) DO UPDATE SET pilote=excluded.pilote,
                temps=excluded.temps, meilleur=excluded.meilleur, passages=excluded.passages,
                date=excluded.date WHERE excluded.temps < records.temps""",
                (piste, cc, pseudo, pilote, temps, meilleur, json.dumps(passages)))
            reponse["record"] = bool(changement.rowcount)
            reponse["rang"] = db.execute("""SELECT count(*)+1 FROM records
                WHERE piste=? AND cc=? AND temps<? AND pseudo<>?""", (piste, cc, temps, pseudo)).fetchone()[0]
        else:
            db.execute("BEGIN")
        reponse["top"] = [dict(r) for r in db.execute("""SELECT pseudo,pilote,temps,meilleur,date,
            rank() OVER (ORDER BY temps) AS rang FROM records WHERE piste=? AND cc=?
            ORDER BY temps,pseudo LIMIT 10""", (piste, cc))]
        perso = db.execute("""SELECT pseudo,pilote,temps,meilleur,date,passages FROM records
            WHERE piste=? AND cc=? AND pseudo=?""", (piste, cc, pseudo)).fetchone()
        reponse["personnel"] = dict(perso) if perso else None
        if perso:
            reponse["personnel"]["passages"] = json.loads(perso["passages"])
        return reponse


def lancer(port, nom, maximum, secret, terrain, nom_terrain, bots, niveau, pilotes_uniques=False, objets=OBJETS,
           *, mode="Bataille", cylindree=CYLINDREE_DEFAUT, bot_or=False, speedrun=False, rattrapage=True):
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
            env["GOOGOO_SPEEDRUN"] = JETON
            options_terrain.append("--bot-or")
            bots = max(1, bots)
        identifiant = {"piste_id": terrain, "cylindree": cylindree, "bot_or": bot_or}
        identifiant["rattrapage"] = rattrapage and not speedrun
        objets = ["turbo", "triple_turbo", "aspiration"] if identifiant["rattrapage"] else []
        if not rattrapage and not speedrun:
            options_terrain.append("--sans-rattrapage")
        if speedrun:
            identifiant["speedrun"] = True
            env["GOOGOO_SPEEDRUN"] = JETON
            options_terrain += ["--speedrun", "--joueurs-min", "1"]
            if maximum == 1:
                options_terrain += ["--balade", "0"]
    else:
        options_terrain = ["--arene", terrain]
        identifiant = {"arene_id": terrain}
    processus = subprocess.Popen([RACINE / "godot", "--headless", "--audio-driver", "Dummy",
        "--main-pack", RACINE / "goo.pck", "--", "--serveur", "--statut", statut,
        "--joueurs-max", str(maximum), *options_terrain, "--bots", str(bots), "--bots-niveau", niveau,
        *(["--objets", ",".join(objets)] if mode == "Bataille" else []), *(["--pilotes-uniques"] if pilotes_uniques else [])], env=env)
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
        if self.path.split("?")[0] in ("/api/classement", "/api/or"):
            try:
                q = parse_qs(urlsplit(self.path).query)
                if urlsplit(self.path).path == "/api/or":
                    resultat = progression(q["pseudo"][0])
                else:
                    resultat = classement(q["piste"][0], int(q["cylindree"][0]), q.get("pseudo", [""])[0])
            except (KeyError, ValueError):
                return self.repondre(400, {})
            except sqlite3.Error:
                return self.repondre(503, {})
            return self.repondre(200, resultat)
        if self.path.split("?")[0] != "/api/salons":
            return self.repondre(404, {})
        with verrou:
            liste = [s["entree"] | etat(s) for s in salons.values()]
        self.repondre(200, liste)

    def do_POST(self):
        interne = self.path == "/interne/speedrun"
        if interne and not secrets.compare_digest(self.headers.get("Authorization", "").encode(),
                                                  ("Bearer " + JETON).encode()):
            return self.repondre(403, {})
        if not interne and self.path != "/api/salons":
            return self.repondre(404, {})
        if self.headers.get_content_type() != "application/json":
            return self.repondre(415, {"erreur": "JSON requis."})
        try:
            taille = int(self.headers.get("Content-Length", 0))
            if not 0 < taille <= 2048:
                raise ValueError()
            d = json.loads(self.rfile.read(taille))
            if interne:
                try:
                    if d.get("victoire_or") is True:
                        resultat = progression(d["pseudo"], d)
                    else:
                        resultat = classement(d["piste"], d["cylindree"], d["pseudo"], d)
                except sqlite3.Error:
                    return self.repondre(503, {})
                return self.repondre(200, resultat)
            rattrapage = d.get("rattrapage", True)
            if type(rattrapage) is not bool:
                raise ValueError()
            speedrun = d.get("speedrun", False)
            if type(speedrun) is not bool or (speedrun and d["mode"] != "Course"):
                raise ValueError()
            nom, maximum, secret = d["nom"].strip(), d["max"], d.get("mot_de_passe", "")
            bots, niveau = d.get("bots", 0), d.get("bots_niveau", "normal")
            pilotes_uniques = d.get("pilotes_uniques", False)
            objets = d.get("objets", list(OBJETS))
            mode = d["mode"]
            bot_or = d.get("bot_or", False)
            cylindree = d.get("cylindree", CYLINDREE_DEFAUT)
            terrain = d["piste"] if mode == "Course" else d["arene"]
            if not re.fullmatch(r"[\w ’'.-]{1,28}", nom):
                return self.repondre(400, {"erreur": "Nom invalide (1 à 28 caractères simples)."})
            if (type(maximum) is not int or not (1 if speedrun and secret else 2) <= maximum <= 8 or mode not in ("Bataille", "Course")
                    or type(bots) is not int or not 0 <= bots <= 7 or niveau not in NIVEAUX
                    or (maximum == 1 and (bots or bot_or))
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
                            [o for o in OBJETS if o in objets], mode=mode, cylindree=cylindree,
                            bot_or=bot_or, speedrun=speedrun, rattrapage=rattrapage)
            creations.setdefault(ip, []).append(maintenant)
        self.repondre(201, entree)


if __name__ == "__main__":
    initialiser()
    lancer_officiel()
    threading.Thread(target=surveiller, daemon=True).start()
    ThreadingHTTPServer(("127.0.0.1", 9099), API).serve_forever()
