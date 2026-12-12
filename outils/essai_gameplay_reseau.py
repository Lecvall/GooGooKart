"""Deux clients rendus : confidentialité réelle du mortier sur WebSocket."""
import argparse
from pathlib import Path
from essai_reseau import attendre, instances


def essai(captures):
    with instances() as lancer:
        serveur, proc = lancer("serveur", "--serveur", "--joueurs-min", "2",
                                "--arme", "Caca boudin", "--scenario-bonus", "caca")
        attendre(serveur, "Serveur WebSocket", proc)
        pairs = [(serveur, proc)]
        for nom in ["A", "B"]:
            dossier = captures / nom
            dossier.mkdir(parents=True, exist_ok=True)
            journal, client = lancer(nom, "--rejoindre", "127.0.0.1", "--pseudo", nom,
                                      "--pilote", "0" if nom == "A" else "5",
                                      "--scenario-bonus", "caca", "--captures", str(dossier),
                                      graphique=True)
            attendre(journal, "Arrivée " + nom, client)
            pairs.append((journal, client))
        for (journal, client), nombre in zip(pairs[1:], [3, 0]):
            attendre(journal, "Marqueurs caca privés : " + str(nombre), client)
            attendre(journal, "Capture caca", client)
        attendre(serveur, "Caca boudin écrasé", proc)
        for journal, _ in pairs:
            assert "ERROR:" not in journal.read_text(), journal.read_text()
        print("Mortier WebSocket : 3 marqueurs chez le lanceur, 0 chez l'adversaire, projectiles et impacts reçus.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--captures", type=Path, required=True)
    essai(parser.parse_args().captures.resolve())
