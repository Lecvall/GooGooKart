"""Vérifie l'option « Pilotes uniques » : refus d'un pilote pris, bots qui cèdent le leur."""
import os
import re
import time

from essai_reseau import attendre, arreter, instances

REFUS = "Ce pilote est déjà pris, choisissez-en un autre."


def rejoindre(lancer, pseudo, pilote):
    return lancer(pseudo, "--rejoindre", "127.0.0.1", "--pseudo", pseudo, "--pilote", pilote)


def essai():
    with instances() as lancer:
        journal, serveur = lancer("serveur", "--serveur", "--pilotes-uniques", "--bots", "7")
        attendre(journal, "karts=7", serveur)
        a, premier = rejoindre(lancer, "A", "2")
        attendre(a, "Arrivée A, karts=7, pilote=Hmigo", premier)
        time.sleep(0.5)
        presents = {}
        for ligne in journal.read_text().splitlines():
            if arrivee := re.match(r"Arrivée (.+), karts=\d+, pilote=(.+)", ligne):
                presents[arrivee[1]] = arrivee[2]
            elif depart := re.match(r"Départ (.+), karts=", ligne):
                del presents[depart[1]]
        assert len(presents) == len(set(presents.values())) == 8, presents
        print("7 bots et A : huit pilotes différents")

        b, second = rejoindre(lancer, "B", "2")
        attendre(b, REFUS, second)
        assert "Arrivée B," not in journal.read_text()
        arreter(second)
        c, troisieme = rejoindre(lancer, "C", "3")
        attendre(c, "Arrivée C,", troisieme)
        print("B refusé sur Hmigo, C accepté sur Rémy")

        arreter(premier)
        attendre(journal, "Départ A,", serveur)
        d, quatrieme = rejoindre(lancer, "D", "2")
        attendre(d, "Arrivée D,", quatrieme)
        print("Hmigo redevient libre au départ de A")
        for sortie in (journal, a, c, d):
            # Un client arrêté net laisse le serveur écrire une dernière fois dans sa socket fermée.
            assert "SCRIPT ERROR:" not in sortie.read_text(), sortie.read_text()

    with instances() as lancer:
        journal, serveur = lancer("serveur", "--serveur")
        attendre(journal, "Serveur WebSocket", serveur)
        for pseudo in ("A", "B"):
            sortie, client = rejoindre(lancer, pseudo, "2")
            attendre(sortie, f"Arrivée {pseudo},", client)
        print("Sans l'option, A et B jouent tous les deux Hmigo")


if __name__ == "__main__":
    os.environ.setdefault("GOOGOO_PORT", "19193")
    essai()
