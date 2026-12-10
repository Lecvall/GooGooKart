"""Essai de combat de bout en bout avec deux joueurs et le serveur dédié."""
import time
from essai_reseau import attendre, instances


def essai():
    with instances() as lancer:
        serveur, processus = lancer("serveur", "--serveur", "--arme", "Knacki froide", "--face-a-face")
        attendre(serveur, "Serveur WebSocket", processus)
        a, premier = lancer("A", "--rejoindre", "127.0.0.1", "--pseudo", "A",
                            "--auto-avance", "--tir-auto")
        attendre(a, "Arrivée A", premier)
        b, second = lancer("B", "--rejoindre", "127.0.0.1", "--pseudo", "B")
        for texte in ("Cube5 ramassé", "Roquette créée par A", "Explosion de la Knacki",
                      "PV B 0", "A a knacké B"):
            attendre(serveur, texte, processus)
            print(texte)
        mort = time.monotonic()
        attendre(serveur, "Réapparition B PV 100", processus)
        delai = time.monotonic() - mort
        assert 2.7 < delai < 3.5, delai
        print(f"Réapparition B PV 100 après {delai:.2f} s")
        for journal, pair in ((a, premier), (b, second)):
            for texte in ("A a knacké B", "État A PV=100 éliminations=1 morts=0",
                          "État B PV=0 éliminations=0 morts=1 arme=aucune",
                          "État B PV=100 éliminations=0 morts=1 arme=aucune"):
                attendre(journal, texte, pair)
        print("Scores et PV répliqués chez A et B")
        for journal in (serveur, a, b):
            assert "ERROR:" not in journal.read_text(), journal.read_text()


if __name__ == "__main__":
    essai()
