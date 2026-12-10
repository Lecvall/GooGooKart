"""Vérifie une manche courte, le tableau final et la relance chez deux clients."""
import time

from essai_reseau import attendre, instances


def attendre_relance(journal, processus, texte):
    limite = time.monotonic() + 13
    while time.monotonic() < limite and processus.poll() is None:
        traces = journal.read_text()
        _, _, apres = traces.partition(texte)
        if texte in apres:
            return apres
        time.sleep(0.05)
    raise AssertionError(f"Relance absente de {journal.name}\n{journal.read_text()}")


def essai():
    with instances() as lancer:
        serveur, processus = lancer("serveur", "--serveur", "--arme", "Knacki froide", "--duree", "5", "--face-a-face")
        attendre(serveur, "Serveur WebSocket", processus)
        a, premier = lancer("A", "--rejoindre", "127.0.0.1", "--pseudo", "A",
                            "--auto-avance", "--tir-auto")
        attendre(a, "Partie reçue attente", premier)
        attendre(serveur, "Arrivée A, karts=1", processus)
        time.sleep(0.3)
        assert "Partie en_cours" not in serveur.read_text()
        print("1 joueur : état attente")

        b, second = lancer("B", "--rejoindre", "127.0.0.1", "--pseudo", "B")
        phase = "Partie en_cours joueurs=2"
        attendre(serveur, phase, processus)
        for journal, pair in ((a, premier), (b, second)):
            attendre(journal, "Partie reçue en_cours", pair)
        print("2 joueurs : état en_cours reçu par A et B")

        attendre(serveur, "A a knacké B", processus)
        attendre(serveur, "Résultat : A remporte la partie", processus)
        print("A a knacké B, puis le serveur annonce la victoire de A")
        tableau = "Tableau final reçu : A remporte la partie | A 1/0, B 0/1"
        for journal, pair in ((a, premier), (b, second)):
            attendre(journal, tableau, pair)
        print("A et B affichent le tableau final : A 1/0, B 0/1")

        relance = attendre_relance(serveur, processus, phase)
        for journal, pair in ((a, premier), (b, second)):
            suite = attendre_relance(journal, pair, "Partie reçue en_cours")
            reset = suite.split(tableau, 1)[1]
            for pseudo in ("A", "B"):
                assert f"État {pseudo} PV=100 éliminations=0 morts=0 arme=aucune" in reset, reset
        assert "Partie scores joueurs=2" in relance, relance
        print("Relance automatique : 100 PV, scores à zéro et armes retirées chez A et B")
        for journal in (serveur, a, b):
            assert "ERROR:" not in journal.read_text(), journal.read_text()


if __name__ == "__main__":
    essai()
