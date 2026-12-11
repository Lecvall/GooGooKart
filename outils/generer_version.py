#!/usr/bin/env python3
"""Génère un identifiant commun au serveur et aux clients avant les exports."""
import hashlib
import json
from pathlib import Path

PROJET = Path(__file__).resolve().parents[1] / "goo-goo-kart"


def generer():
    empreinte = hashlib.sha256()
    for chemin in sorted(PROJET.rglob("*")):
        relatif = chemin.relative_to(PROJET)
        if (not chemin.is_file() or relatif.parts[0] in {".godot", "tests"}
                or chemin.suffix not in {".gd", ".tscn", ".tres", ".godot", ".html"}):
            continue
        empreinte.update(relatif.as_posix().encode() + b"\0" + chemin.read_bytes() + b"\0")
    build = empreinte.hexdigest()[:20]
    (PROJET / "reseau/version.json").write_text(json.dumps({"build": build}) + "\n")
    print(build)
    return build


if __name__ == "__main__":
    generer()
