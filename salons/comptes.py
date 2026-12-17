"""Comptes locaux sans courriel ; aucun secret brut n'est conservé en SQLite."""
from contextlib import contextmanager
import calendar
from datetime import datetime, timezone
import hashlib
import hmac
import os
import re
import secrets
import sqlite3
import threading
import time
import unicodedata

TICKET_DUREE = 60
DEFIS_OR_HISTORIQUES = ("voie_lardon", "blocus_2", "googoo", "hmigo", "alpinus")
MEDAILLES = ("bronze", "argent", "or", "diamant")
SCRYPT_N, SCRYPT_R, SCRYPT_P = 32768, 8, 1
# Un seul calcul à la fois : environ 32 Mio, même sous plusieurs requêtes HTTP.
calcul = threading.BoundedSemaphore(1)
limiteur_verrou = threading.Lock()
tentatives = {}
JETON_RE = re.compile(r"[A-Za-z0-9_-]{43}\Z")


class Refus(Exception):
    def __init__(self, statut, message):
        super().__init__(message)
        self.statut = statut


@contextmanager
def connexion(base, *, ecriture=False):
    db = sqlite3.connect(base, timeout=5)
    db.row_factory = sqlite3.Row
    db.execute("PRAGMA foreign_keys=ON")
    try:
        db.execute("BEGIN IMMEDIATE" if ecriture else "BEGIN")
        yield db
        db.commit()
    except BaseException:
        db.rollback()
        raise
    finally:
        db.close()


def cle(pseudo):
    return unicodedata.normalize("NFC", pseudo.strip()).casefold()


def identifiants(d):
    pseudo, mot = d.get("pseudo"), d.get("mot_de_passe")
    if not isinstance(pseudo, str) or not 3 <= len(pseudo.strip()) <= 24 or not pseudo.strip().isprintable():
        raise Refus(400, "Pseudo invalide : 3 à 24 caractères imprimables après retrait des espaces.")
    if not isinstance(mot, str) or not 12 <= len(mot) <= 128:
        raise Refus(400, "Le mot de passe doit contenir 12 à 128 caractères.")
    try:
        mot.encode("utf-8")
    except UnicodeError:
        raise Refus(400, "Mot de passe invalide.") from None
    return pseudo.strip(), mot


def limiter(ip, pseudo):
    """Bornes globales, par adresse et identité, avec stockage mémoire borné."""
    maintenant = time.monotonic()
    with limiteur_verrou:
        for k in list(tentatives):
            tentatives[k] = [t for t in tentatives[k] if maintenant - t < 60]
            if not tentatives[k]:
                del tentatives[k]
        cles = (("global", "", 30), ("ip", ip, 10), ("pseudo", cle(pseudo), 5))
        if len(tentatives) >= 4096 or any(len(tentatives.get((genre, valeur), [])) >= limite
                                        for genre, valeur, limite in cles):
            raise Refus(429, "Trop de tentatives. Patientez une minute.")
        for genre, valeur, _ in cles:
            tentatives.setdefault((genre, valeur), []).append(maintenant)


def deriver(mot, sel):
    if not calcul.acquire(blocking=False):
        raise Refus(429, "Authentification occupée. Réessayez dans quelques instants.")
    try:
        return hashlib.scrypt(mot.encode("utf-8"), salt=sel, n=SCRYPT_N, r=SCRYPT_R,
                              p=SCRYPT_P, dklen=32, maxmem=64 * 1024 * 1024)
    finally:
        calcul.release()


def empreinte(jeton):
    if not isinstance(jeton, str) or not JETON_RE.fullmatch(jeton):
        raise Refus(401, "Session absente, expirée ou révoquée.")
    return hashlib.sha256(jeton.encode("ascii")).digest()


def aleatoire():
    brut = secrets.token_urlsafe(32)
    return brut, empreinte(brut)


def expiration_session(maintenant=None):
    """Trois mois calendaires en UTC, en ajustant au dernier jour du mois cible."""
    depart = datetime.fromtimestamp(time.time() if maintenant is None else maintenant, timezone.utc)
    mois = depart.month - 1 + 3
    annee, mois = depart.year + mois // 12, mois % 12 + 1
    jour = min(depart.day, calendar.monthrange(annee, mois)[1])
    return int(depart.replace(year=annee, month=mois, day=jour).timestamp())


def migrer_resultats(db):
    """Sous BEGIN IMMEDIATE. L'ancien pseudo identifiait aussi la trace."""
    anciennes = {}
    for table, marqueur in (("records", "id"), ("traces", "record_id"), ("victoires_or", "id")):
        colonnes = {r[1] for r in db.execute(f"PRAGMA table_info({table})")}
        if colonnes and marqueur not in colonnes:
            db.execute(f"ALTER TABLE {table} RENAME TO {table}_avant")
            anciennes[table] = colonnes

    db.execute("""CREATE TABLE IF NOT EXISTS records (
        id INTEGER PRIMARY KEY, piste TEXT NOT NULL, cc INTEGER NOT NULL, pseudo TEXT NOT NULL,
        pilote TEXT, temps INTEGER, meilleur INTEGER, passages TEXT, date TEXT,
        compte_id INTEGER REFERENCES comptes(id))""")
    db.execute("""CREATE TABLE IF NOT EXISTS traces (
        record_id INTEGER PRIMARY KEY REFERENCES records(id) ON DELETE CASCADE,
        trace BLOB NOT NULL, livree TEXT NOT NULL DEFAULT 'standard',
        couleur TEXT NOT NULL DEFAULT '')""")
    colonnes_trace = {r[1] for r in db.execute("PRAGMA table_info(traces)")}
    if "livree" not in colonnes_trace:
        db.execute("ALTER TABLE traces ADD COLUMN livree TEXT NOT NULL DEFAULT 'standard'")
    if "couleur" not in colonnes_trace:
        db.execute("ALTER TABLE traces ADD COLUMN couleur TEXT NOT NULL DEFAULT ''")
    db.execute("""CREATE TABLE IF NOT EXISTS victoires_or (
        id INTEGER PRIMARY KEY, pseudo TEXT NOT NULL, piste TEXT NOT NULL, date TEXT NOT NULL,
        compte_id INTEGER REFERENCES comptes(id), medaille TEXT NOT NULL DEFAULT 'or'
            CHECK(medaille IN ('bronze','argent','or','diamant')))""")
    colonnes_victoires = {r[1] for r in db.execute("PRAGMA table_info(victoires_or)")}
    migrer_or = "medaille" not in colonnes_victoires or "victoires_or" in anciennes
    if "medaille" not in colonnes_victoires:
        db.execute("""ALTER TABLE victoires_or ADD COLUMN medaille TEXT NOT NULL DEFAULT 'or'
            CHECK(medaille IN ('bronze','argent','or','diamant'))""")
        db.execute("DROP INDEX IF EXISTS victoires_or_compte")
        db.execute("DROP INDEX IF EXISTS victoires_or_historique")
    db.execute("""CREATE TABLE IF NOT EXISTS karts_medailles (
        compte_id INTEGER NOT NULL REFERENCES comptes(id) ON DELETE CASCADE,
        medaille TEXT NOT NULL CHECK(medaille IN ('bronze','argent','or','diamant')),
        PRIMARY KEY(compte_id,medaille))""")

    for table, champs in (("records", "piste,cc,pseudo,pilote,temps,meilleur,passages,date"),
                          ("victoires_or", "pseudo,piste,date")):
        if table in anciennes:
            if "compte_id" in anciennes[table]:
                champs += ",compte_id"
            db.execute(f"INSERT INTO {table}({champs}) SELECT {champs} FROM {table}_avant")
            db.execute(f"DROP TABLE {table}_avant")
    if "traces" in anciennes:
        copie = db.execute("""INSERT INTO traces(record_id,trace)
            SELECT r.id,t.trace FROM traces_avant t JOIN records r USING(piste,cc,pseudo)""")
        # Conserver à part toute trace orpheline, sans la donner au prochain homonyme.
        if copie.rowcount != db.execute("SELECT count(*) FROM traces_avant").fetchone()[0]:
            db.execute("""CREATE TABLE traces_orphelines AS SELECT t.* FROM traces_avant t
                LEFT JOIN records r USING(piste,cc,pseudo) WHERE r.id IS NULL""")
        db.execute("DROP TABLE traces_avant")

    # SQLite autorise plusieurs NULL dans UNIQUE. Deux index séparent les identités.
    for table, dimensions in (("records", "piste,cc"), ("victoires_or", "piste,medaille")):
        db.execute(f"""CREATE UNIQUE INDEX IF NOT EXISTS {table}_compte
            ON {table}(compte_id,{dimensions}) WHERE compte_id IS NOT NULL""")
        db.execute(f"""CREATE UNIQUE INDEX IF NOT EXISTS {table}_historique
            ON {table}(pseudo,{dimensions}) WHERE compte_id IS NULL""")
    db.execute("CREATE INDEX IF NOT EXISTS ordre ON records(piste,cc,temps,pseudo)")
    if migrer_or:
        reconnaitre_or_historique(db)


def reconnaitre_or_historique(db, compte_id=None):
    places = ",".join("?" for _ in DEFIS_OR_HISTORIQUES)
    db.execute(f"""INSERT INTO karts_medailles(compte_id,medaille)
        SELECT compte_id,'or' FROM victoires_or
        WHERE medaille='or' AND compte_id IS NOT NULL AND (? IS NULL OR compte_id=?)
          AND piste IN ({places})
        GROUP BY compte_id HAVING count(DISTINCT piste)=?
        ON CONFLICT DO NOTHING""",
        (compte_id, compte_id, *DEFIS_OR_HISTORIQUES, len(DEFIS_OR_HISTORIQUES)))


def karts_debloques(db, compte_id):
    return [r[0] for r in db.execute(
        "SELECT medaille FROM karts_medailles WHERE compte_id=? ORDER BY medaille", (compte_id,))]


def initialiser(db):
    db.execute("""CREATE TABLE IF NOT EXISTS comptes (
        id INTEGER PRIMARY KEY, pseudo TEXT NOT NULL, cle TEXT NOT NULL UNIQUE,
        sel BLOB NOT NULL, mot BLOB NOT NULL, creation INTEGER NOT NULL)""")
    migrer_resultats(db)
    db.execute("DROP TABLE IF EXISTS pseudos_reserves")
    db.execute("""CREATE TABLE IF NOT EXISTS sessions (
        empreinte BLOB PRIMARY KEY, compte_id INTEGER NOT NULL REFERENCES comptes(id),
        expiration INTEGER NOT NULL)""")
    db.execute("CREATE INDEX IF NOT EXISTS sessions_compte ON sessions(compte_id)")
    db.execute("CREATE INDEX IF NOT EXISTS sessions_expiration ON sessions(expiration)")
    db.execute("""CREATE TABLE IF NOT EXISTS tickets (
        empreinte BLOB PRIMARY KEY, session BLOB NOT NULL REFERENCES sessions(empreinte) ON DELETE CASCADE,
        expiration INTEGER NOT NULL)""")
    db.execute("""CREATE TABLE IF NOT EXISTS preuves (
        empreinte BLOB PRIMARY KEY, session BLOB NOT NULL REFERENCES sessions(empreinte) ON DELETE CASCADE)""")
    db.execute("CREATE INDEX IF NOT EXISTS tickets_session ON tickets(session)")
    db.execute("CREATE INDEX IF NOT EXISTS tickets_expiration ON tickets(expiration)")
    db.execute("CREATE INDEX IF NOT EXISTS preuves_session ON preuves(session)")


def nettoyer(db):
    maintenant = int(time.time())
    db.execute("DELETE FROM sessions WHERE expiration<=?", (maintenant,))
    db.execute("DELETE FROM tickets WHERE expiration<=?", (maintenant,))


def compte_session(db, jeton, *, preuve=False):
    digest = empreinte(jeton)
    jointure = "JOIN preuves p ON p.session=s.empreinte" if preuve else ""
    cible = "p.empreinte" if preuve else "s.empreinte"
    ligne = db.execute(f"""SELECT c.id,c.pseudo,s.empreinte AS session,s.expiration FROM comptes c
        JOIN sessions s ON s.compte_id=c.id {jointure}
        WHERE {cible}=? AND s.expiration>?""", (digest, int(time.time()))).fetchone()
    if ligne is None:
        raise Refus(401, "Session absente, expirée ou révoquée.")
    return ligne


def creer_compte(db, pseudo, mot):
    normalise = cle(pseudo)
    if db.execute("SELECT 1 FROM comptes WHERE cle=?", (normalise,)).fetchone():
        raise Refus(409, "Ce pseudo est indisponible.")
    sel = secrets.token_bytes(16)
    digest = deriver(mot, sel)
    return db.execute("INSERT INTO comptes(pseudo,cle,sel,mot,creation) VALUES (?,?,?,?,?)",
                      (pseudo, normalise, sel, digest, int(time.time()))).lastrowid


def authentifier(base, d, ip, inscription):
    pseudo, mot = identifiants(d)
    limiter(ip, pseudo)
    # Le calcul coûteux de connexion se fait hors transaction d'écriture.
    if not inscription:
        with connexion(base) as db:
            compte = db.execute("SELECT * FROM comptes WHERE cle=?", (cle(pseudo),)).fetchone()
        digest = deriver(mot, compte["sel"] if compte else b"\x00" * 16)
        if not hmac.compare_digest(digest, compte["mot"] if compte else b"\x00" * 32):
            raise Refus(401, "Pseudo ou mot de passe incorrect.")
    with connexion(base, ecriture=True) as db:
        nettoyer(db)
        identifiant = creer_compte(db, pseudo, mot) if inscription else compte["id"]
        jeton, digest = aleatoire()
        expiration = expiration_session()
        db.execute("INSERT INTO sessions VALUES (?,?,?)", (digest, identifiant, expiration))
        nom = db.execute("SELECT pseudo FROM comptes WHERE id=?", (identifiant,)).fetchone()[0]
        return {"pseudo": nom, "jeton": jeton, "expiration": expiration}


def creer_ticket(db, compte):
    nettoyer(db)
    if db.execute("SELECT count(*) FROM tickets WHERE session=?", (compte["session"],)).fetchone()[0] >= 8:
        raise Refus(429, "Trop de tickets en attente. Patientez une minute.")
    ticket, digest = aleatoire()
    db.execute("INSERT INTO tickets VALUES (?,?,?)", (digest, compte["session"], int(time.time()) + TICKET_DUREE))
    return {"ticket": ticket}


def echanger_ticket(db, ticket):
    nettoyer(db)
    digest = empreinte(ticket)
    ligne = db.execute("SELECT session FROM tickets WHERE empreinte=? AND expiration>?",
                       (digest, int(time.time()))).fetchone()
    if ligne is None:
        raise Refus(401, "Ticket absent, expiré ou déjà utilisé.")
    session = ligne[0]
    compte = db.execute("""SELECT c.id,c.pseudo FROM comptes c JOIN sessions s ON s.compte_id=c.id
        WHERE s.empreinte=? AND s.expiration>?""", (session, int(time.time()))).fetchone()
    if compte is None:
        raise Refus(401, "Session absente, expirée ou révoquée.")
    db.execute("DELETE FROM tickets WHERE empreinte=?", (digest,))
    preuve, digest_preuve = aleatoire()
    db.execute("INSERT INTO preuves VALUES (?,?)", (digest_preuve, session))
    return compte, preuve
