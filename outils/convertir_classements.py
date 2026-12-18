#!/usr/bin/env python3
"""Convertit une seule fois les records Speedrun antérieurs au nouveau drift."""

import argparse
from contextlib import closing, contextmanager
from fractions import Fraction
import json
import math
import os
from pathlib import Path
import shutil
import sqlite3
import struct
import tempfile


MIGRATION = "speedrun_drift_fb07d39"
ARCHIVES = (50, 100, 150, 200, 250)

# 91c09ff → fb07d39, du Diamant au Bronze. Les références à 1000 cc
# viennent de temps_1000cc.json et temps_aleatoire_1000cc.json. Les autres
# viennent des arrivees_pas de provenance.json, converties de 60 Hz en ms.
POINTS = {
    ("aleatoire", 300): ((68917, 81100), (76483, 88217), (86917, 99567), (121200, 121400)),
    ("aleatoire", 500): ((55067, 68067), (61050, 73967), (68667, 83500), (96867, 97050)),
    ("aleatoire", 1000): ((37961, 48548), (45244, 50215), (45960, 57698), (69249, 69264)),
    ("alpinus", 300): ((73233, 89900), (87367, 92150), (97983, 104850), (111817, 112233)),
    ("alpinus", 500): ((55650, 71317), (70617, 75933), (79517, 85650), (89767, 89900)),
    ("alpinus", 1000): ((33391, 45190), (41417, 48090), (55700, 62789), (65244, 65439)),
    ("blocus_2", 300): ((63217, 76367), (70933, 79733), (78583, 89500), (108317, 108317)),
    ("blocus_2", 500): ((52917, 63267), (57983, 66983), (63083, 74983), (86900, 86900)),
    ("blocus_2", 1000): ((37966, 46640), (38349, 48623), (44532, 52356), (62381, 62389)),
    ("empire", 1000): ((86222, 104787), (86723, 105987), (104530, 120637), (139175, 139336)),
    ("googoo", 1000): ((18899, 24565), (23575, 27482), (25977, 28849), (32843, 33065)),
    ("hmigo", 300): ((62683, 76433), (71750, 80683), (80883, 91200), (108267, 108650)),
    ("hmigo", 500): ((56850, 65083), (58750, 67383), (65100, 76033), (86417, 86683)),
    ("hmigo", 1000): ((34538, 44965), (39338, 50548), (46833, 52765), (61549, 61731)),
    ("voie_lardon", 300): ((57850, 70383), (72383, 80433), (82717, 92200), (105500, 105500)),
    ("voie_lardon", 500): ((45850, 58950), (57717, 67117), (65833, 76817), (84450, 84450)),
    ("voie_lardon", 1000): ((32172, 43065), (32937, 45232), (42009, 51515), (60261, 60264)),
}

def rapport_moyen(paires):
    paires = tuple(paires)
    return sum(Fraction(nouveau, ancien) for ancien, nouveau in paires) / len(paires)


# GooGoo : premiers tours avec dérapages à 0, 50 et 100 points d'aura
# (design/equilibrage-course.md). Un rapport moyen évite d'extrapoler la
# longueur d'un premier tour à toute la course. Empire : moyenne par cc des
# vingt mesures de bots disponibles à cette cylindrée.
RAPPORTS = {
    ("googoo", 300): rapport_moyen(((1688, 1772), (1435, 1565), (1295, 1438))),
    ("googoo", 500): rapport_moyen(((1363, 1408), (1157, 1302), (1043, 1195))),
}
for cylindree in (300, 500):
    RAPPORTS["empire", cylindree] = rapport_moyen(
        point for (_, cc), points in POINTS.items() if cc == cylindree for point in points
    )

# Format GT de trace_course.gd. Chaque échantillon porte une pose et huit
# octets d'état (les deux impulsions sont APPUI et REPLACE).
ENTETE = b"GT\x01\x03"
POSE = struct.Struct("<3f4h")
TAILLE = 28
INTERVALLE_MS = 50
MAXIMUM = 12000
APPUI, REPLACE = 0x20, 0x80


def interpoler(temps, points):
    for (a0, n0), (a1, n1) in zip(points, points[1:]):
        if a0 <= temps <= a1:
            return n0 + Fraction((temps - a0) * (n1 - n0), a1 - a0)
    ancien, nouveau = points[0] if temps < points[0][0] else points[-1]
    return Fraction(temps * nouveau, ancien)


def convertir_temps(temps, piste, cc):
    cle = (piste, cc)
    if cle in POINTS:
        return round(interpoler(temps, POINTS[cle]))
    if cle in RAPPORTS:
        return round(temps * RAPPORTS[cle])
    raise ValueError(f"Calibration absente pour {piste} en {cc} cc")


def convertir_passages(ancien, nouveau, passages):
    tours = [b - a for a, b in zip([0] + passages, passages)]
    if not tours or passages[-1] != ancien or min(tours) <= 0:
        raise ValueError("Passages d’origine incohérents")
    rapport = Fraction(nouveau, ancien)
    passages = [round(temps * rapport) for temps in passages]
    # Le cumul absorbe l'arrondi au ms. Le meilleur tour vient des écarts,
    # comme dans l'annuaire, pour garder les trois champs cohérents.
    meilleur = min(b - a for a, b in zip([0] + passages, passages))
    return meilleur, passages


def normaliser(quaternion):
    norme = math.hypot(*quaternion)
    return tuple(v / norme for v in quaternion) if norme else (0, 0, 0, 1)


def ancres_trace(etats, dernier):
    # Les deux extrémités sont fixes. Les impulsions intermédiaires gardent
    # chacune leur case, même si leurs arrondis tombent sur la même.
    fin = len(etats) - 1
    evenements = [i for i in range(1, fin) if etats[i][4] & APPUI or etats[i][5] & REPLACE]
    if len(evenements) >= dernier:
        raise ValueError("Trop d’événements pour la durée de la trace convertie")
    ancres = [(0, 0)]
    for rang, i in enumerate(evenements):
        cible = round(Fraction(i * dernier, fin))
        cible = max(ancres[-1][0] + 1, min(cible, dernier - len(evenements) + rang))
        ancres.append((cible, i))
    return ancres + [(dernier, fin)]


def reechantillonner(trace, temps):
    contenu = trace[len(ENTETE):]
    if (not trace.startswith(ENTETE) or not contenu or len(contenu) % TAILLE
            or len(contenu) > TAILLE * MAXIMUM):
        raise ValueError("Format de trace invalide")
    dernier = (temps + INTERVALLE_MS - 1) // INTERVALLE_MS
    if not 0 < dernier < MAXIMUM:
        raise ValueError("Durée convertie hors des limites de la revue")
    poses, etats = [], []
    for i in range(0, len(contenu), TAILLE):
        x, y, z, *q = POSE.unpack_from(contenu, i)
        if not all(map(math.isfinite, (x, y, z))):
            raise ValueError("Position de trace invalide")
        poses.append(((x, y, z), normaliser(q)))
        etats.append(contenu[i + POSE.size:i + TAILLE])

    ancres = ancres_trace(etats, dernier)
    impulsions = {j: etats[i] for j, i in ancres if i != 0 or j == 0}
    resultat = bytearray(ENTETE)
    for (debut, origine), (fin, destination) in zip(ancres, ancres[1:]):
        # Le dernier échantillon garde la pose finale au-delà de la ligne.
        borne = fin + 1 if fin == dernier else fin
        for j in range(debut, borne):
            entier, reste = divmod((j - debut) * (destination - origine), fin - debut)
            a = origine + entier
            b = min(a + 1, len(poses) - 1)
            # Un replacement est un saut, même lorsque la lecture tombe entre
            # les deux poses source.
            f = 0 if etats[b][5] & REPLACE else reste / (fin - debut)
            p0, q0 = poses[a]
            p1, q1 = poses[b]
            position = (x + (y - x) * f for x, y in zip(p0, p1))
            if sum(x * y for x, y in zip(q0, q1)) < 0:
                q1 = tuple(-x for x in q1)
            rotation = normaliser(tuple(x + (y - x) * f for x, y in zip(q0, q1)))
            resultat.extend(POSE.pack(*position, *(round(v * 32767) for v in rotation)))
            etat = bytearray(etats[a if f < 0.5 else b])
            etat[4] &= ~APPUI
            etat[5] &= ~REPLACE
            if j in impulsions:
                etat[4] |= impulsions[j][4] & APPUI
                etat[5] |= impulsions[j][5] & REPLACE
            resultat.extend(etat)
    return bytes(resultat)


def ouvrir(base, mode):
    return sqlite3.connect(f"{base.as_uri()}?mode={mode}", uri=True)


def etat_fichier(chemin):
    try:
        info = chemin.stat()
    except FileNotFoundError:
        return None
    return info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns, info.st_ctime_ns


@contextmanager
def ouvrir_conversion(base, appliquer):
    if appliquer:
        with closing(ouvrir(base, "rw")) as db:
            yield db
        return

    # Même SQLite en mode lecture seule peut écrire un fichier -shm à côté
    # d'une base WAL. L'essai travaille sur une copie stable et jetable.
    fichiers = [base, base.with_name(base.name + "-wal"), base.with_name(base.name + "-journal")]
    avant = [etat_fichier(fichier) for fichier in fichiers]
    if avant[0] is None:
        raise FileNotFoundError(base)
    with tempfile.TemporaryDirectory(prefix="essai-drift-") as dossier:
        for fichier, etat in zip(fichiers, avant):
            if etat is not None:
                shutil.copyfile(fichier, Path(dossier) / fichier.name)
        if avant != [etat_fichier(fichier) for fichier in fichiers]:
            raise ValueError("La base a changé pendant la copie d’essai, relancer la commande")
        with closing(ouvrir(Path(dossier) / base.name, "rw")) as db:
            yield db


def sauvegarder(base):
    fd, nom = tempfile.mkstemp(prefix=f"{base.stem}.avant-drift-", suffix=".sqlite3", dir=base.parent)
    os.close(fd)
    copie = Path(nom)
    try:
        # Une connexion de lecture distincte peut sauvegarder le dernier
        # état validé pendant que BEGIN IMMEDIATE bloque les autres écritures.
        with closing(ouvrir(base, "ro")) as source, closing(sqlite3.connect(copie)) as cible:
            source.backup(cible)
            cible.execute("PRAGMA journal_mode=DELETE")
            if cible.execute("PRAGMA quick_check").fetchall() != [("ok",)]:
                raise ValueError("Sauvegarde SQLite illisible")
    except BaseException:
        copie.unlink(missing_ok=True)
        raise
    return copie


def convertir_base(base, appliquer=False, afficher=print):
    base = Path(base).resolve()
    with ouvrir_conversion(base, appliquer) as db, db:
        db.execute("BEGIN IMMEDIATE" if appliquer else "BEGIN")
        table_migrations = db.execute(
            "SELECT 1 FROM sqlite_master WHERE type='table' AND name='migrations'"
        ).fetchone()
        if table_migrations and db.execute("SELECT 1 FROM migrations WHERE nom=?", (MIGRATION,)).fetchone():
            afficher("Conversion déjà appliquée.")
            return

        lignes = db.execute("""
            SELECT r.id,r.piste,r.cc,r.pseudo,r.compte_id IS NULL,
                   r.temps,r.meilleur,r.passages,t.trace
            FROM records r LEFT JOIN traces t ON t.record_id=r.id
            ORDER BY r.piste,r.cc,r.temps,r.pseudo,r.compte_id IS NULL,r.id
        """)
        changements, traces = [], []
        groupe = None
        for identifiant, piste, cc, pseudo, historique, ancien, meilleur, cumuls, trace in lignes:
            if (piste, cc) != groupe:
                groupe = piste, cc
                avant = apres = None
                afficher(f"\n{piste} · {cc} cc")
            if cc in ARCHIVES:
                nouveau, meilleur_converti, echantillons = ancien, meilleur, "archive"
            else:
                try:
                    if ancien == avant:
                        nouveau = apres
                    else:
                        nouveau = convertir_temps(ancien, piste, cc)
                        # Un arrondi peut créer un ex æquo entre deux anciens
                        # temps distincts. Garder au moins une ms d'écart.
                        if apres is not None:
                            nouveau = max(nouveau, apres + 1)
                    if not 0 < nouveau <= 2147483647:
                        raise ValueError("Temps converti hors des limites du classement")
                    meilleur_converti, passages = convertir_passages(ancien, nouveau, json.loads(cumuls))
                    echantillons = "sans trace"
                    if trace is not None:
                        convertie = reechantillonner(trace, nouveau)
                        traces.append((convertie, identifiant))
                        echantillons = f"{(len(trace) - len(ENTETE)) // TAILLE} → {(len(convertie) - len(ENTETE)) // TAILLE} échantillons"
                    changements.append((nouveau, meilleur_converti, json.dumps(passages), identifiant))
                except (TypeError, ValueError) as erreur:
                    raise ValueError(f"Record {identifiant} ({piste}, {cc} cc) : {erreur}") from erreur
            avant, apres = ancien, nouveau
            nom = f"{pseudo} (historique)" if historique else pseudo
            afficher(f"  {nom} · {ancien} → {nouveau} ms · meilleur {meilleur} → {meilleur_converti} ms · {echantillons}")

        afficher(f"\n{len(changements)} records et {len(traces)} traces à convertir.")
        if appliquer:
            copie = sauvegarder(base)
            afficher(f"Sauvegarde complète dans {copie}")
            db.execute("CREATE TABLE IF NOT EXISTS migrations (nom TEXT PRIMARY KEY)")
            db.executemany("UPDATE records SET temps=?,meilleur=?,passages=? WHERE id=?", changements)
            db.executemany("UPDATE traces SET trace=? WHERE record_id=?", traces)
            db.execute("INSERT INTO migrations(nom) VALUES (?)", (MIGRATION,))
    afficher("Conversion appliquée." if appliquer else "Essai terminé en lecture seule.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path, help="fichier speedrun.sqlite3")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--essai", action="store_true", help="afficher la conversion sans modifier la base (par défaut)")
    mode.add_argument("--appliquer", action="store_true", help="sauvegarder puis convertir la base")
    args = parser.parse_args()
    try:
        convertir_base(args.base, args.appliquer)
    except (OSError, sqlite3.Error, ValueError) as erreur:
        parser.exit(1, f"Conversion interrompue : {erreur}\n")


if __name__ == "__main__":
    main()
