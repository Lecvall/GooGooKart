"""Annuaire et superviseur des processus Godot du Pi."""
from contextlib import closing, nullcontext
import sqlite3
from urllib.parse import parse_qs, urlsplit
import base64
import binascii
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
from http.cookies import SimpleCookie, CookieError
import ipaddress
try:
    from . import comptes
except ImportError:  # Exécution autonome sur le Pi.
    import comptes

RACINE = Path.cwd()
ETATS = Path(os.environ["RUNTIME_DIRECTORY"])
LIMITE = min(17, max(1, int(os.getenv("SALONS_MAX", "6"))))
DELAI = 120  # Deux minutes consécutives sans joueur humain.
CYLINDREES = (300, 500, 1000)
CYLINDREE_DEFAUT = 300
NIVEAUX = ("facile", "normal", "difficile")
BOT_MEDAILLES = ("", "or", "argent", "bronze", "diamant")
PISTES = {
    "voie_lardon": ("La Voie Lardon", "res://modes/course/voie_lardon/voie_lardon.tscn"),
    "blocus_2": ("Le Blocus 2", "res://modes/course/blocus_2/blocus_2.tscn"),
    "googoo": ("Circuit GooGoo", "res://modes/course/googoo/googoo.tscn"),
    "hmigo": ("Maison de Hmigo", "res://modes/course/hmigo/hmigo.tscn"),
    "alpinus": ("Club Alpinus", "res://modes/course/alpinus/alpinus.tscn"),
    "aleatoire": ("Le Grand Tirage", "res://modes/course/aleatoire/aleatoire.tscn"),
    "empire": ("Empire Balzamik", "res://modes/course/empire/empire.tscn"),
}
DEFIS_OR = comptes.DEFIS_OR_HISTORIQUES
CIRCUITS_DEFI = tuple(PISTES)
# Mêmes identifiants que combat.gd (IDS).
OBJETS = ("knacki", "eau", "popups", "bouclier", "mine", "fraises", "pommes", "crane", "lawin", "caca", "drone")
BOTS_OFFICIEL = max(0, min(7, int(os.getenv("SALONS_BOTS_OFFICIEL", "0"))))
URL = "wss://googookart.davidtom.ovh/ws"
salons = {}
creations = {}
verrou = threading.Lock()
BASE = Path.home() / ".local/share/googookart/speedrun.sqlite3"
# Trace d'une course Speedrun (voir trace_course.gd) : en-tête « GT », version,
# pas physiques par échantillon, puis 28 octets par échantillon, au plus 10 min à 20 Hz.
TRACE_ENTETE = b"GT\x01\x03"
TRACE_ECHANTILLON = 28
TRACE_MAX = 12000
# Seul le serveur Godot authentifié envoie une trace, bien plus grosse qu'un JSON public.
TAILLE_INTERNE = 640 * 1024
# Régénéré à chaque démarrage, transmis à tous les salons officiels, jamais aux clients.
JETON = secrets.token_hex(32)


def initialiser():
    BASE.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    os.chmod(BASE.parent, 0o700)
    fd = os.open(BASE, os.O_CREAT | os.O_RDWR, 0o600)
    os.close(fd)
    os.chmod(BASE, 0o600)
    with closing(sqlite3.connect(BASE)) as db:
        db.execute("PRAGMA journal_mode=WAL")
        db.execute("PRAGMA foreign_keys=ON")
        db.execute("BEGIN IMMEDIATE")
        comptes.initialiser(db)
        db.commit()


def etat_medailles(db, compte_id):
    battus = {m: set() for m in comptes.MEDAILLES}
    for piste, medaille in db.execute("SELECT piste,medaille FROM victoires_or WHERE compte_id=?", (compte_id,)):
        battus[medaille].add(piste)
    debloques = comptes.karts_debloques(db, compte_id)
    return {m: {"circuits": [p for p in CIRCUITS_DEFI if p in battus[m]],
                "total": len(CIRCUITS_DEFI), "debloque": m in debloques}
            for m in comptes.MEDAILLES}


def enregistrer_victoires(db, compte, piste, cc, medailles):
    if (piste not in PISTES or type(cc) is not int or cc != 1000
            or not isinstance(medailles, list) or not 1 <= len(medailles) <= len(comptes.MEDAILLES)
            or any(m not in comptes.MEDAILLES for m in medailles)):
        raise ValueError()
    compte_id = compte["id"]
    db.executemany("""INSERT INTO victoires_or(pseudo,piste,date,compte_id,medaille)
        VALUES (?,?,datetime('now'),?,?) ON CONFLICT DO NOTHING""",
        [(compte["pseudo"], piste, compte_id, m) for m in dict.fromkeys(medailles)])
    etat = etat_medailles(db, compte_id)
    nouveaux = []
    for m in dict.fromkeys(medailles):
        if not etat[m]["debloque"] and len(etat[m]["circuits"]) == len(CIRCUITS_DEFI):
            db.execute("INSERT INTO karts_medailles(compte_id,medaille) VALUES (?,?)", (compte_id, m))
            nouveaux.append(m)
    return {"nouveaux_deblocages": nouveaux, "total": len(CIRCUITS_DEFI)}


def progression(pseudo, *, compte_id=None, db=None):
    with (nullcontext(db) if db is not None else comptes.connexion(BASE)) as db:
        if compte_id is None:
            ligne = db.execute("SELECT id FROM comptes WHERE pseudo=?", (pseudo,)).fetchone()
            compte_id = ligne[0] if ligne else None
        return etat_medailles(db, compte_id)["or"]


def livree_autorisee(db, compte_id, livree):
    if livree in ("rouge", "bleu", "violet") or livree in comptes.karts_debloques(db, compte_id):
        return livree
    return "standard"


def decoder_trace(valeur):
    """Trace base64 valide, ou None : une trace refusée ne coûte jamais le record."""
    if not isinstance(valeur, str) or len(valeur) > 4 * (len(TRACE_ENTETE) + TRACE_ECHANTILLON * TRACE_MAX + 2) // 3:
        return None
    try:
        octets = base64.b64decode(valeur, validate=True)
    except (binascii.Error, ValueError):
        return None
    taille = len(octets) - len(TRACE_ENTETE)
    if (not octets.startswith(TRACE_ENTETE) or taille <= 0 or taille % TRACE_ECHANTILLON
            or taille // TRACE_ECHANTILLON > TRACE_MAX):
        return None
    return octets


def trace(piste, cc, pseudo, *, historique=None, db=None):
    """Course enregistrée d'un record public, ou None sans trace."""
    if piste not in PISTES or type(cc) is not int or cc not in CYLINDREES:
        raise ValueError()
    if not isinstance(pseudo, str) or not pseudo.strip() or len(pseudo) > 24 or not pseudo.isprintable():
        raise ValueError()
    with (nullcontext(db) if db is not None else comptes.connexion(BASE)) as db:
        if historique not in (None, "0", "1"):
            raise ValueError()
        lignes = db.execute("""SELECT r.pseudo,r.pilote,r.temps,r.meilleur,r.passages,t.trace,t.livree,t.couleur,r.compte_id
            FROM records r LEFT JOIN traces t ON t.record_id=r.id
            WHERE r.piste=? AND r.cc=? AND r.pseudo=?
            AND (? IS NULL OR (r.compte_id IS NULL)=?)""",
            (piste, cc, pseudo, historique, historique == "1")).fetchall()
        if len(lignes) > 1:
            raise comptes.Refus(409, "Plusieurs records pour ce pseudo. Précisez historique=0 ou 1.")
        if not lignes or lignes[0][5] is None:
            return None
        ligne = lignes[0]
        livree = livree_autorisee(db, ligne[8], ligne[6])
        couleur = ligne[7] if livree == ligne[6] else ""
        return {"pseudo": ligne[0], "pilote": ligne[1], "temps": ligne[2], "meilleur": ligne[3],
                "passages": json.loads(ligne[4]), "piste": piste, "cylindree": cc,
                "trace": base64.b64encode(ligne[5]).decode(), "livree": livree, "couleur": couleur}


def classement(piste, cc, pseudo, course=None, *, compte_id=None, db=None):
    if piste not in PISTES or type(cc) is not int or cc not in CYLINDREES:
        raise ValueError()
    if not isinstance(pseudo, str) or len(pseudo) > 24 or not pseudo.isprintable():
        raise ValueError()
    with (nullcontext(db) if db is not None else comptes.connexion(BASE, ecriture=course is not None)) as db:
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
            conflit = ("(compte_id,piste,cc) WHERE compte_id IS NOT NULL" if compte_id is not None
                       else "(pseudo,piste,cc) WHERE compte_id IS NULL")
            changement = db.execute(f"""INSERT INTO records(piste,cc,pseudo,pilote,temps,meilleur,passages,date,compte_id)
                VALUES (?,?,?,?,?,?,?,datetime('now'),?)
                ON CONFLICT {conflit} DO UPDATE SET pilote=excluded.pilote,
                temps=excluded.temps, meilleur=excluded.meilleur, passages=excluded.passages,
                date=excluded.date WHERE excluded.temps < records.temps""",
                (piste, cc, pseudo, pilote, temps, meilleur, json.dumps(passages), compte_id))
            reponse["record"] = bool(changement.rowcount)

        # Seuls les jeux de données locaux écrivent encore des records sans compte.
        condition, identite = (("compte_id=?", compte_id) if compte_id is not None
                               else ("compte_id IS NULL AND pseudo=?", pseudo))
        perso = db.execute(f"""SELECT id,pseudo,pilote,temps,meilleur,date,passages FROM records
            WHERE piste=? AND cc=? AND {condition}""", (piste, cc, identite)).fetchone()
        if course is not None:
            if reponse["record"]:
                # L'ancienne trace ne correspond plus au nouveau temps.
                octets = decoder_trace(course.get("trace"))
                if octets is None:
                    db.execute("DELETE FROM traces WHERE record_id=?", (perso["id"],))
                else:
                    demandee = course.get("livree", "standard")
                    livree = livree_autorisee(db, compte_id, demandee)
                    couleur = course.get("couleur")
                    if livree != demandee or not isinstance(couleur, str) or not re.fullmatch("[0-9a-f]{6}", couleur):
                        couleur = ""
                    db.execute("""INSERT INTO traces(record_id,trace,livree,couleur) VALUES (?,?,?,?)
                        ON CONFLICT(record_id) DO UPDATE SET trace=excluded.trace,
                        livree=excluded.livree,couleur=excluded.couleur""", (perso["id"], octets, livree, couleur))
            reponse["rang"] = db.execute("""SELECT count(*)+1 FROM records
                WHERE piste=? AND cc=? AND temps<? AND id<>?""", (piste, cc, temps, perso["id"])).fetchone()[0]
        reponse["top"] = [dict(r) for r in db.execute("""SELECT pseudo,pilote,temps,meilleur,date,
            compte_id IS NULL AS historique, rank() OVER (ORDER BY temps) AS rang,
            EXISTS(SELECT 1 FROM traces t WHERE t.record_id=records.id) AS revue
            FROM records WHERE piste=? AND cc=? ORDER BY temps,pseudo,historique LIMIT 10""", (piste, cc))]
        for ligne in reponse["top"]:
            ligne["revue"] = bool(ligne["revue"])
            ligne["historique"] = bool(ligne["historique"])
        reponse["personnel"] = dict(perso) if perso and compte_id is not None else None
        if reponse["personnel"]:
            del reponse["personnel"]["id"]
            reponse["personnel"]["passages"] = json.loads(perso["passages"])
        return reponse


def lancer(port, nom, maximum, secret, terrain, nom_terrain, bots, niveau, pilotes_uniques=False, objets=OBJETS,
           *, mode="Bataille", cylindree=CYLINDREE_DEFAUT, bot_or=False, bot_medaille=None, fantomes=False, speedrun=False, rattrapage=True):
    # La sélection explicite remplace le booléen des anciens clients.
    if bot_medaille is None:
        bot_medaille = "or" if bot_or else ""
    if not isinstance(bot_medaille, str) or bot_medaille not in BOT_MEDAILLES or (bot_medaille and mode != "Course"):
        raise ValueError("Fantôme invalide")
    fantomes = mode == "Course" and (speedrun or fantomes or bool(bot_medaille))
    bot_or = fantomes
    bot_medaille = "or" if fantomes else ""
    officiel = port == 9080
    statut = RACINE / "web/statut.json" if officiel else ETATS / str(port)
    statut.unlink(missing_ok=True)
    # Hérite notamment de GOOGOOKART_ADMIN, secret réservé aux processus serveur.
    # Ne jamais ajouter ce secret aux entrées publiques de l'annuaire.
    env = dict(os.environ, GOOGOO_PORT=str(port), GOOGOO_NOM=nom, GOOGOO_SPEEDRUN=JETON)
    if secret:
        sel = secrets.token_hex(16)
        env.update(GOOGOO_SEL=sel, GOOGOO_EMPREINTE=hashlib.sha256((sel + secret).encode()).hexdigest())
    if mode == "Course":
        options_terrain = ["--mode", "course", "--piste", PISTES[terrain][1],
                           "--cylindree", str(cylindree), "--attendre-humain"]
        if fantomes:
            env["GOOGOO_SPEEDRUN"] = JETON
            options_terrain.append("--fantomes")
        identifiant = {"piste_id": terrain, "cylindree": cylindree}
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
                  pilotes_uniques=pilotes_uniques, objets=list(objets), bot_or=bot_or,
                  bot_medaille=bot_medaille, fantomes=fantomes, **identifiant)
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
    def setup(self):
        super().setup()
        self.connection.settimeout(10)

    def repondre(self, code, valeur, *, cookie=None):
        corps = json.dumps(valeur, ensure_ascii=False).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        if cookie is not None:
            self.send_header("Set-Cookie", cookie)
        self.send_header("Content-Length", str(len(corps)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(corps)

    def send_error(self, code, message=None, explain=None):
        self.repondre(code, {"erreur": "Requête HTTP refusée."})

    def log_message(self, *args):
        pass

    def methode_refusee(self):
        self.repondre(405, {"erreur": "Méthode HTTP non autorisée."})

    do_PUT = do_PATCH = do_DELETE = do_OPTIONS = do_HEAD = methode_refusee

    def adresse(self):
        # 9099 n'écoute qu'en loopback ; seul nginx fournit cet en-tête.
        valeur = self.headers.get("X-Adresse-Joueur", self.client_address[0])
        try:
            return str(ipaddress.ip_address(valeur))
        except ValueError:
            return self.client_address[0]

    def bearer(self):
        valeur = self.headers.get("Authorization", "")
        if not valeur and self.headers.get("X-GGK-Web") == "1":
            self.verifier_web()
            try:
                cookies = SimpleCookie(self.headers.get("Cookie", ""))
                valeur = "Bearer " + cookies["__Host-ggk"].value
            except (CookieError, KeyError):
                pass
        if not valeur.startswith("Bearer ") or len(valeur) > 160:
            raise comptes.Refus(401, "Session absente, expirée ou révoquée.")
        return valeur[7:]

    def verifier_web(self):
        origine = self.headers.get("Origin", "")
        site = self.headers.get("Sec-Fetch-Site", "")
        if ((self.command == "POST" and origine != "https://googookart.davidtom.ovh")
                or (origine and origine != "https://googookart.davidtom.ovh")
                or site not in ("", "same-origin", "none")):
            raise comptes.Refus(403, "Origine web refusée.")

    @staticmethod
    def cookie(jeton="", expiration=0):
        age = max(0, expiration - int(time.time())) if jeton else 0
        return f"__Host-ggk={jeton}; Secure; HttpOnly; SameSite=Strict; Path=/; Max-Age={age}"

    def lire_json(self, limite=8192):
        if self.headers.get_content_type() != "application/json":
            raise comptes.Refus(415, "JSON requis.")
        if self.headers.get("Transfer-Encoding") or len(self.headers.get_all("Content-Length", [])) != 1:
            raise comptes.Refus(400, "Longueur de requête invalide.")
        try:
            taille = int(self.headers["Content-Length"])
            if not 0 < taille <= limite:
                raise comptes.Refus(413, "Requête trop volumineuse.")
            corps = self.rfile.read(taille)
            if len(corps) != taille:
                raise ValueError()
            d = json.loads(corps)
            if not isinstance(d, dict):
                raise ValueError()
            return d
        except (ValueError, UnicodeError):
            raise comptes.Refus(400, "Objet JSON invalide.") from None

    def do_GET(self):
        try:
            chemin = urlsplit(self.path).path
            if chemin in ("/api/compte/moi", "/api/or", "/api/classement"):
                q = parse_qs(urlsplit(self.path).query)
                with comptes.connexion(BASE) as db:
                    compte = None
                    if chemin != "/api/classement" or self.headers.get("Authorization") or self.headers.get("X-GGK-Web") == "1":
                        compte = comptes.compte_session(db, self.bearer())
                    if chemin == "/api/compte/moi":
                        resultat = {"pseudo": compte["pseudo"], "expiration": compte["expiration"]}
                    elif chemin == "/api/or":
                        medailles = etat_medailles(db, compte["id"])
                        resultat = medailles["or"]
                        if q.get("medailles") == ["1"]:
                            resultat = dict(resultat, medailles=medailles)
                    else:
                        resultat = classement(q["piste"][0], int(q["cylindree"][0]),
                            compte["pseudo"] if compte else "", compte_id=compte["id"] if compte else None, db=db)
                return self.repondre(200, resultat)
            if chemin == "/api/trace":
                q = parse_qs(urlsplit(self.path).query)
                resultat = trace(q["piste"][0], int(q["cylindree"][0]), q["pseudo"][0],
                                 historique=q.get("historique", [None])[0])
                if resultat is None:
                    return self.repondre(404, {"erreur": "Aucune course enregistrée pour ce record."})
                return self.repondre(200, resultat)
            if chemin != "/api/salons":
                return self.repondre(404, {"erreur": "Route inconnue."})
            with verrou:
                liste = [s["entree"] | etat(s) for s in salons.values()]
            self.repondre(200, liste)
        except comptes.Refus as exc:
            self.repondre(exc.statut, {"erreur": str(exc)})
        except (KeyError, ValueError, TypeError):
            self.repondre(400, {"erreur": "Paramètres invalides."})
        except sqlite3.Error:
            self.repondre(503, {"erreur": "Service temporairement indisponible."})

    def do_POST(self):
        try:
            return self.post()
        except comptes.Refus as exc:
            self.repondre(exc.statut, {"erreur": str(exc)})
        except (ValueError, KeyError, TypeError, AttributeError):
            self.repondre(400, {"erreur": "Paramètres invalides."})
        except (sqlite3.Error, MemoryError):
            self.repondre(503, {"erreur": "Service temporairement indisponible."})

    def post(self):
        chemin = urlsplit(self.path).path
        interne = chemin in ("/interne/identite", "/interne/reference", "/interne/speedrun")
        if interne:
            if not secrets.compare_digest(self.headers.get("Authorization", "").encode(),
                                          ("Bearer " + JETON).encode()):
                raise comptes.Refus(403, "Accès interne refusé.")
        publics = ("/api/compte/inscription", "/api/compte/connexion", "/api/compte/deconnexion", "/api/compte/ticket")
        if not interne and chemin not in publics and chemin != "/api/salons":
            raise comptes.Refus(404, "Route inconnue.")
        d = self.lire_json(TAILLE_INTERNE if chemin == "/interne/speedrun" else 8192)
        if chemin in publics[:2]:
            if set(d) != {"pseudo", "mot_de_passe"}:
                raise comptes.Refus(400, "Pseudo et mot de passe requis.")
            web = self.headers.get("X-GGK-Web") == "1"
            if web:
                self.verifier_web()
            resultat = comptes.authentifier(BASE, d, self.adresse(), chemin == publics[0])
            cookie = self.cookie(resultat.pop("jeton"), resultat["expiration"]) if web else None
            return self.repondre(200, resultat, cookie=cookie)
        if chemin in publics[2:]:
            if d:
                raise comptes.Refus(400, "Objet JSON vide requis.")
            with comptes.connexion(BASE, ecriture=True) as db:
                compte = comptes.compte_session(db, self.bearer())
                if chemin == "/api/compte/deconnexion":
                    db.execute("DELETE FROM sessions WHERE empreinte=?", (compte["session"],))
                    resultat = {}
                else:
                    resultat = comptes.creer_ticket(db, compte)
            cookie = self.cookie() if chemin == "/api/compte/deconnexion" and self.headers.get("X-GGK-Web") == "1" else None
            return self.repondre(200, resultat, cookie=cookie)
        if interne:
            # Authentification et écriture dans la même transaction : la déconnexion
            # ne peut pas se glisser entre la vérification et l'enregistrement.
            with comptes.connexion(BASE, ecriture=True) as db:
                if chemin == "/interne/identite":
                    compte, preuve = comptes.echanger_ticket(db, d["ticket"])
                    debloques = comptes.karts_debloques(db, compte["id"])
                    resultat = {"pseudo": compte["pseudo"], "preuve": preuve, "medailles": debloques,
                        "debloque": "or" in debloques}
                else:
                    compte = comptes.compte_session(db, d.get("preuve"), preuve=True)
                    if chemin == "/interne/speedrun" and (d.get("victoire_or") is True or "victoires" in d):
                        medailles = ["or"] if d.get("victoire_or") is True else d["victoires"]
                        resultat = enregistrer_victoires(db, compte, d["piste"], d["cylindree"], medailles)
                        if d.get("victoire_or") is True:
                            nouveaux = resultat["nouveaux_deblocages"]
                            resultat = etat_medailles(db, compte["id"])["or"]
                            resultat["nouveau_deblocage"] = "or" in nouveaux
                    else:
                        resultat = classement(d["piste"], d["cylindree"], compte["pseudo"],
                            d if chemin == "/interne/speedrun" else None, compte_id=compte["id"], db=db)
            return self.repondre(200, resultat)
        try:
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
            bot_medaille = d.get("bot_medaille", "or" if bot_or else "")
            fantomes = d.get("fantomes", False)
            cylindree = d.get("cylindree", CYLINDREE_DEFAUT)
            terrain = d["piste"] if mode == "Course" else d["arene"]
            if not re.fullmatch(r"[\w ’'.-]{1,28}", nom):
                return self.repondre(400, {"erreur": "Nom invalide (1 à 28 caractères simples)."})
            if (type(maximum) is not int or not (1 if speedrun and secret else 2) <= maximum <= 8 or mode not in ("Bataille", "Course")
                    or type(bots) is not int or not 0 <= bots <= 7 or niveau not in NIVEAUX
                    or (maximum == 1 and bots)
                    or type(bot_or) is not bool
                    or not isinstance(bot_medaille, str) or bot_medaille not in BOT_MEDAILLES
                    or (bot_medaille and mode != "Course")
                    or type(fantomes) is not bool or (fantomes and mode != "Course")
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
            if "fantomes" in d:
                bot_medaille = ""  # Le choix global explicite remplace les anciens sélecteurs.
        else:
            # Le processus officiel publie la liste blanche des scènes présentes dans le pack.
            try:
                arenes = json.loads((RACINE / "web/statut.json").read_text())["arenes_disponibles"]
            except (OSError, KeyError, ValueError):
                return self.repondre(503, {"erreur": "Catalogue des arènes en préparation."})
            if terrain == "essai" or terrain not in arenes:
                return self.repondre(400, {"erreur": "Arène inconnue ou à venir."})
            nom_terrain = arenes[terrain]
        ip = self.adresse()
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
                            bot_medaille=bot_medaille, fantomes=fantomes, speedrun=speedrun, rattrapage=rattrapage)
            creations.setdefault(ip, []).append(maintenant)
        self.repondre(201, entree)


class ServeurHTTP(ThreadingHTTPServer):
    """Borne aussi les threads et les lectures lentes avant toute authentification."""
    daemon_threads = True
    request_queue_size = 32

    def __init__(self, *args, **kwargs):
        self.places = threading.BoundedSemaphore(32)
        super().__init__(*args, **kwargs)

    def process_request(self, request, client_address):
        if not self.places.acquire(blocking=False):
            corps = json.dumps({"erreur": "Service occupé. Réessayez dans quelques instants."}).encode()
            try:
                request.settimeout(.1)
                request.sendall(b"HTTP/1.1 503 Service Unavailable\r\nContent-Type: application/json\r\n"
                    b"Connection: close\r\nCache-Control: no-store\r\nContent-Length: "
                    + str(len(corps)).encode() + b"\r\n\r\n" + corps)
            except OSError:
                pass
            self.shutdown_request(request)
            return
        try:
            super().process_request(request, client_address)
        except BaseException:
            self.places.release()
            raise

    def process_request_thread(self, request, client_address):
        try:
            super().process_request_thread(request, client_address)
        finally:
            self.places.release()


if __name__ == "__main__":
    initialiser()
    lancer_officiel()
    threading.Thread(target=surveiller, daemon=True).start()
    ServeurHTTP(("127.0.0.1", 9099), API).serve_forever()
