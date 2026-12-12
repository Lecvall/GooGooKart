#!/usr/bin/env python3
"""Génère un identifiant commun au serveur et aux clients avant les exports."""
import hashlib
import json
from pathlib import Path

PROJET = Path(__file__).resolve().parents[1] / "goo-goo-kart"


def calculer(projet=PROJET):
    # Même sélection et cadrage que reseau/authentification.gd.
    # La configuration éditeur et l’enveloppe HTML ne définissent pas le jeu réseau.
    empreinte = hashlib.sha256()
    for chemin in sorted(projet.rglob("*"), key=lambda p: p.relative_to(projet).as_posix()):
        relatif = chemin.relative_to(projet)
        if (not chemin.is_file() or relatif.parts[0] in {".godot", "tests"}
                or chemin.suffix not in {".gd", ".tscn", ".tres"}):
            continue
        empreinte.update(relatif.as_posix().encode() + b"\0" + chemin.read_bytes() + b"\0")
    return empreinte.hexdigest()[:20]


def generer():
    build = calculer()
    (PROJET / "reseau/version.json").write_text(json.dumps({"build": build}) + "\n")
    print(build)
    return build


if __name__ == "__main__":
    generer()
