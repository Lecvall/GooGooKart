"""Course WebSocket sur une boucle de test avec deux karts pilotés."""
import argparse
import json
from pathlib import Path
import time
from tempfile import TemporaryDirectory

from essai_reseau import arreter, attendre, instances


def essai(captures=None):
    with TemporaryDirectory() as dossier, instances() as lancer:
        statut = Path(dossier) / "statut.json"
        serveur, proc = lancer("serveur", "--serveur", "--mode", "course", "--cylindree", "500", "--balade", "0", "--bots", "0", "--tours", "2",
                               "--statut", str(statut), "--piste", "res://modes/course/piste_test.tscn", "--arme", "Salve de pop-ups")
        attendre(serveur, "Serveur WebSocket", proc)
        clients = []
        for nom in ["A", "B"]:
            photo = captures and nom == "A"
            options = ["--captures-course", str(captures.resolve())] if photo else []
            pair = lancer(nom, "--rejoindre", "127.0.0.1", "--pseudo", nom, "--pilote-course", "--auto-avance",
                          *options, graphique=bool(photo))
            clients.append(pair)
            attendre(pair[0], "Arrivée " + nom, pair[1])
        for etat in ["départ", "course"]:
            limite = time.monotonic() + 6
            while time.monotonic() < limite:
                valeur = json.loads(statut.read_text())
                if valeur["mode"] == "Course" and valeur["etat"] == etat:
                    assert valeur["cylindree"] == 500
                    assert (valeur["joueurs"], valeur["bots"]) == (2, 0), valeur
                    break
                time.sleep(0.05)
            else:
                raise AssertionError(f"Statut absent : {etat}")
        for log, p in clients:
            attendre(log, "Course 500cc", p)
            attendre(log, "Grille immobile true · décompte 3,2,1", p)
        attendre(clients[0][0], "Mauvais sens détecté", clients[0][1])
        attendre(clients[0][0], "Dernier checkpoint et ligne franchis", clients[0][1])
        for log, p in clients:
            attendre(log, "Tour 2 validé", p)
        attendre(serveur, "Résultat : Résultats de la course", proc)
        traces = serveur.read_text().splitlines()
        resultats = json.loads(next(l.removeprefix("Résultats course ") for l in traces if l.startswith("Résultats course ")))
        assert [l["points"] for l in resultats] == [10, 8]
        assert 0 < resultats[0]["temps"] <= resultats[1]["temps"]
        assert all(0 < l["meilleur"] < l["temps"] and l["tour"] == 2 for l in resultats)
        touches = 0
        lanceurs = set()
        for ligne in traces:
            if ligne.startswith("Salve course "):
                lanceur, liste = ligne.removeprefix("Salve course ").split(" ordre ")
                ordre = liste.split(",")
                lanceurs.add(ordre.index(lanceur))
            if ligne.startswith("Effet popups sur "):
                cible = ligne.removeprefix("Effet popups sur ")
                assert ordre.index(cible) < ordre.index(lanceur)
                touches += 1
        assert touches > 0 and lanceurs == {0, 1}
        assert any("Fenêtre d’effet visible en course" in log.read_text() for log, _ in clients)
        print("Fenêtre d’effet visible dans le HUD d’un pilote en course")
        print("Salves des deux rangs vérifiées ·", touches, "effets devant le lanceur")
        for ligne in resultats:
            print(ligne["pseudo"], ligne["temps"], "ms · meilleur tour", ligne["meilleur"], "ms ·", ligne["points"], "points")
        limite = time.monotonic() + 14
        while serveur.read_text().count("Partie depart joueurs=2") < 2 and time.monotonic() < limite:
            time.sleep(0.1)
        assert serveur.read_text().count("Partie depart joueurs=2") == 2
        for log, p in clients:
            attendre(log, "Tableau course affiché : 2 pilotes", p)
            pas = next(float(l.split()[-2]) for l in log.read_text().splitlines() if l.startswith("Déplacement maximal"))
            print(log.name, "déplacement maximal par pas", pas, "m")
            assert 0 < pas < 1.1, pas  # Turbo 500cc à 60 Hz = 0,77 m + correction lissée.
        for log, _ in [(serveur, proc), *clients]:
            assert "ERROR:" not in log.read_text(), log.read_text()
        print("OK : grille immobile, départ, raccourci refusé, mauvais sens, deux tours, résultats et relance.")


def essai_delai():
    with instances() as lancer:
        serveur, proc = lancer("serveur", "--serveur", "--mode", "course", "--cylindree", "500", "--balade", "0", "--bots", "0", "--tours", "1",
                               "--delai-arrivee", "1", "--points", "20,15,12,10,8,6,4,2")
        attendre(serveur, "Serveur WebSocket", proc)
        a, premier = lancer("A", "--rejoindre", "127.0.0.1", "--pseudo", "A")
        attendre(a, "Arrivée A", premier)
        b, second = lancer("B", "--rejoindre", "127.0.0.1", "--pseudo", "B", "--pilote-course")
        attendre(b, "Partie reçue en_cours", second)
        attendre(serveur, "Arrivée chronométrée B", proc)
        arreter(second)
        attendre(serveur, "Résultats course ", proc)
        resultat = json.loads(next(l.removeprefix("Résultats course ") for l in serveur.read_text().splitlines()
                                   if l.startswith("Résultats course ")))
        assert [(r["pseudo"], r["points"]) for r in resultat] == [("B", 20), ("A", 0)]
        assert resultat[0]["temps"] > 0 and resultat[1]["temps"] == 0
        print("OK : délai de clôture, abandon et victoire conservée après déconnexion, barème 20/0.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--captures", type=Path)
    essai(parser.parse_args().captures)
    essai_delai()
