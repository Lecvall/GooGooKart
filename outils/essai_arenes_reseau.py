"""Joue une manche de 60 s avec deux clients et quatre bots par arène."""
import argparse
from collections import defaultdict
import math
import os
import re
import time

from essai_reseau import attendre, instances


def essayer(arene):
    with instances() as lancer:
        journal, serveur = lancer("serveur", "--serveur", "--arene", arene,
                                   "--bots", "4", "--joueurs-min", "6", "--duree", "60")
        attendre(journal, "karts=4", serveur)
        logs = [journal]
        for nom in ("TemoinA", "TemoinB"):
            sortie, client = lancer(nom, "--rejoindre", "127.0.0.1", "--pseudo", nom)
            attendre(sortie, f"Arrivée {nom}", client)
            logs.append(sortie)
        attendre(journal, "Partie en_cours joueurs=6", serveur)
        echeance = time.monotonic() + 68
        while "Partie scores joueurs=6" not in journal.read_text():
            if serveur.poll() is not None or time.monotonic() > echeance:
                raise RuntimeError(f"{arene} : manche incomplète\n{journal.read_text()[-2000:]}")
            time.sleep(0.25)

        traces = journal.read_text()
        positions = defaultdict(list)
        for pseudo, instant, x, y, z in re.findall(
                r"^POSITION (Bot .+) ([\d.]+) (-?[\d.]+) (-?[\d.]+) (-?[\d.]+)$",
                traces, re.MULTILINE):
            positions[pseudo].append((float(instant), (float(x), float(y), float(z))))
        assert len(positions) == 4, positions.keys()
        for pseudo, points in positions.items():
            # Écarte les déplacements instantanés (téléportations) du total.
            distance = sum(d for a, b in zip(points, points[1:])
                           if (d := math.dist(a[1], b[1])) <= 5.0)
            assert distance > 100, (pseudo, distance)
            depart, repere = points[0]
            max_arret = 0.0
            for instant, position in points:
                if math.dist(repere, position) > 2.0:
                    depart, repere = instant, position
                max_arret = max(max_arret, instant - depart)
            assert max_arret < 5.5, (arene, pseudo, max_arret)
            print(f"{arene} / {pseudo} : {distance:.0f} m, arrêt max {max_arret:.1f} s", flush=True)
        cubes = len(re.findall(r"^Cube\d+ ramassé", traces, re.MULTILINE))
        roquettes = traces.count("Roquette créée par Bot ")
        remplacements = len(re.findall(r"^Dégagement -\d+  replacement", traces, re.MULTILINE))
        assert cubes > 0 and roquettes > 0, (arene, cubes, roquettes)
        for log in logs:
            assert "ERROR:" not in log.read_text(), log.read_text()[-2000:]
        print(f"{arene} : 60 s, deux clients, quatre bots, {cubes} cubes, "
              f"{roquettes} tirs, {remplacements} replacements de dégagement", flush=True)


if __name__ == "__main__":
    analyseur = argparse.ArgumentParser(description=__doc__)
    analyseur.add_argument("arenes", nargs="*", default=["essai", "docks", "mine"])
    os.environ.setdefault("GOOGOO_PORT", "29482")
    for choix in analyseur.parse_args().arenes:
        essayer(choix)
