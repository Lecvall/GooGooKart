"""Vérifie l'option « objets » : les cubes ne donnent que les objets choisis à la création du serveur."""
import os
import re
import time

from essai_reseau import attendre, instances


def armes(journal):
    return set(re.findall(r"^État .+ arme=(.+)$", journal.read_text(), re.M)) - {"aucune"}


def essai():
    with instances() as lancer:
        journal, serveur = lancer("serveur", "--serveur", "--objets", "mine")
        attendre(journal, "Serveur WebSocket", serveur)
        a, client = lancer("A", "--rejoindre", "127.0.0.1", "--pseudo", "A", "--auto-avance", "--essai-cubes")
        attendre(a, "Cube5 ramassé", client)
        attendre(a, "État A PV=100 éliminations=0 morts=0 arme=Mine glitch", client)
        print("Avec --objets mine, A reçoit une Mine glitch")

    with instances() as lancer:
        journal, serveur = lancer("serveur", "--serveur", "--bots", "7", "--objets", "bouclier,pommes,inconnu")
        attendre(journal, "karts=7", serveur)
        a, client = lancer("A", "--rejoindre", "127.0.0.1", "--pseudo", "A")
        attendre(a, "karts=8", client)
        time.sleep(25)
        vues = armes(a)
        assert vues and vues <= {"Bouclier", "Confiture de pommes"}, vues
        assert "SCRIPT ERROR:" not in journal.read_text() + a.read_text()
        print("7 bots en 25 s :", ", ".join(sorted(vues)), "uniquement")

    with instances() as lancer:
        journal, serveur = lancer("serveur", "--serveur", "--bots", "7", "--objets", "inconnu")
        attendre(journal, "karts=7", serveur)
        a, client = lancer("A", "--rejoindre", "127.0.0.1", "--pseudo", "A")
        attendre(a, "karts=8", client)
        time.sleep(25)
        vues = armes(a)
        assert len(vues) >= 3, vues
        print("Liste invalide : tous les objets restent possibles,", len(vues), "vus")


if __name__ == "__main__":
    os.environ.setdefault("GOOGOO_PORT", "19194")
    essai()
