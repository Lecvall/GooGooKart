#!/usr/bin/env python3
"""Essai WebSocket avec deux clients Godot et des journaux horodatés."""
import argparse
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
        def lancer(nom, *arguments, pack=None, graphique=False):
            journal = Path(dossier) / nom
            sortie = ressources.enter_context(journal.open("w"))
            source = ["--main-pack", pack] if pack else ["--path", PROJET]
            commande = ["godot", *(["--resolution", "900x540"] if graphique else ["--headless"]), "--audio-driver", "Dummy", *source,
                        "--", *arguments, "--journal"]
            processus = subprocess.Popen(commande, stdout=sortie, stderr=subprocess.STDOUT)
            ressources.callback(arreter, processus)
            return journal, processus

        yield lancer


def essai(adresse=None, pack=None):
    with instances() as lancer:
        pairs = []
        if adresse is None:
            serveur, processus = lancer("serveur", pack=pack)
            attendre(serveur, "Serveur WebSocket", processus)
            pairs.append(("Serveur", serveur, processus))
            adresse = "127.0.0.1"
        a, premier = lancer("A", "--rejoindre", adresse, "--pseudo", "A", "--pilote", "1", "--auto-avance")
        attendre(a, "Arrivée A", premier)
        b, second = lancer("B", "--rejoindre", adresse, "--pseudo", "B", "--pilote", "4")
        pairs.extend([("A", a, premier), ("B", b, second)])
        for nom, journal, pair in pairs:
            attendre(journal, "karts=2", pair)
            for pseudo, pilote in [("A", "Aléatoire"), ("B", "Margeniol-Gardenwarfer II")]:
                assert any(f"Arrivée {pseudo}," in ligne and f"pilote={pilote}" in ligne
                           for ligne in journal.read_text().splitlines())
            print(f"{nom} : 2 karts, Aléatoire et Margeniol-Gardenwarfer II")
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
        for _, journal, _ in pairs:
            assert "ERROR:" not in journal.read_text(), journal.read_text()


if __name__ == "__main__":
    analyseur = argparse.ArgumentParser(description=__doc__)
    source = analyseur.add_mutually_exclusive_group()
    source.add_argument("--adresse", help="adresse d'un serveur déjà lancé")
    source.add_argument("--pack", type=Path, help="fichier PCK à lancer en serveur local")
    options = analyseur.parse_args()
    essai(options.adresse, options.pack.resolve() if options.pack else None)
