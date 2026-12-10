#!/usr/bin/env python3
"""Essai WebSocket local avec trois instances Godot et des journaux horodatés."""
import math
from pathlib import Path
import subprocess
import tempfile
import time
from contextlib import ExitStack, contextmanager

PROJET = Path(__file__).resolve().parents[1] / "goo-goo-kart"


def attendre(journal, texte, processus):
    limite = time.monotonic() + 10
    while time.monotonic() < limite and processus.poll() is None:
        if texte in journal.read_text():
            return
        time.sleep(0.05)
    raise RuntimeError(f"{texte!r} absent de {journal.name}\n{journal.read_text()}")


def positions(journal):
    return [tuple(map(float, ligne.split()[2:])) for ligne in journal.read_text().splitlines()
            if ligne.startswith("POSITION A ")]


def arreter(processus):
    if processus.poll() is None:
        processus.terminate()
        try:
            processus.wait(timeout=3)
        except subprocess.TimeoutExpired:
            processus.kill()
            processus.wait()


@contextmanager
def instances():
    with tempfile.TemporaryDirectory() as dossier, ExitStack() as ressources:
        def lancer(nom, *arguments):
            journal = Path(dossier) / nom
            sortie = ressources.enter_context(journal.open("w"))
            commande = ["godot", "--headless", "--audio-driver", "Dummy", "--path", PROJET,
                        "--", *arguments, "--journal"]
            processus = subprocess.Popen(commande, stdout=sortie, stderr=subprocess.STDOUT)
            ressources.callback(arreter, processus)
            return journal, processus

        yield lancer


def essai():
    with instances() as lancer:
        serveur, processus = lancer("serveur", "--serveur")
        attendre(serveur, "Serveur WebSocket", processus)
        a, premier = lancer("A", "--rejoindre", "127.0.0.1", "--pseudo", "A", "--auto-avance")
        attendre(a, "Arrivée A", premier)
        b, second = lancer("B", "--rejoindre", "127.0.0.1", "--pseudo", "B")
        for nom, journal, pair in [("Serveur", serveur, processus), ("A", a, premier), ("B", b, second)]:
            attendre(journal, "karts=2", pair)
            print(f"{nom} : 2 karts")
        time.sleep(2)
        locales = positions(a)
        distantes = positions(b)[2:]  # Laisser arriver le premier état répliqué.
        assert len(distantes) >= 8, "Échantillons insuffisants"
        trajet = math.dist(distantes[0][1:], distantes[-1][1:])
        erreurs = []
        for instant, *position in distantes:
            proche = min(locales, key=lambda ligne: abs(ligne[0] - instant))
            erreurs.append(math.dist(position, proche[1:]))
        moyenne = sum(erreurs) / len(erreurs)
        print(f"A vu par B : déplacement {trajet:.2f} m, écart moyen {moyenne:.2f} m")
        assert trajet > 5 and moyenne < 2, "Le kart distant doit suivre le kart local"
        arreter(premier)
        attendre(b, "Départ A, karts=1", second)
        print("B : Départ A, karts=1")
        for journal in (serveur, a, b):
            assert "ERROR:" not in journal.read_text(), journal.read_text()


if __name__ == "__main__":
    essai()
