#!/usr/bin/env python3
# /// script
# dependencies = ["fonttools"]
# ///
"""Vérifie les chaînes de polices embarquées. Lancez avec uv run.

Les renseignements des pilotes, objets, arènes et pouvoirs sont eux aussi
définis dans des scripts et ressources Godot. Le contrôle inclut leurs
littéraux, qui peuvent circuler entre plusieurs interfaces (HUD, classement,
menus et affichage 3D). Il vérifie donc leur couverture dans chacune des
polices utilisées par ces interfaces. Les littéraux techniques sont inclus
par prudence, à l'exception des chemins de ressources et des URL.
Les littéraux des API de salons et de comptes sont également vérifiés.
"""

import argparse
import ast
from collections import defaultdict
from functools import cache
from pathlib import Path
import re
import unicodedata

from fontTools.ttLib import TTFont


PROJET = Path(__file__).resolve().parents[1] / "goo-goo-kart"
LITTERAL = re.compile(
    r"\#[^\n]*|^;[^\n]*|"
    r"""(?P<bord>"{3}|'{3}|"|')(?P<chaine>(?:\\.|(?!(?P=bord)).)*)(?P=bord)""",
    re.MULTILINE | re.DOTALL,
)
CHEMIN_POLICE = r'"res://([^"\n]+\.(?:ttf|otf|woff2?|tres))"'
RESSOURCE_POLICE = re.compile(r'^\[gd_resource type="Font\w*"')
ID_RESSOURCE = r'ExtResource\("([^"]+)"\)'


def sources(projet):
    for chemin in sorted(projet.rglob("*")):
        relatif = chemin.relative_to(projet)
        if any(partie.startswith(".") or partie == "tests" for partie in relatif.parts):
            continue
        if chemin.suffix in {".gd", ".tscn", ".tres", ".json", ".godot"}:
            yield relatif, chemin.read_text(encoding="utf-8")


def chaines(contenu):
    for match in LITTERAL.finditer(contenu):
        chaine = match.group("chaine")
        if chaine is None:
            continue
        valeur = re.sub(
            r"\\(?:u([0-9a-fA-F]{4})|U([0-9a-fA-F]{6})|(.))",
            lambda m: chr(int(m[1] or m[2], 16)) if m[1] or m[2]
            else {"n": "\n", "r": "\r", "t": "\t"}.get(m[3], m[3]),
            chaine,
            flags=re.DOTALL,
        )
        if any(0xD800 <= ord(c) <= 0xDFFF for c in valeur):
            valeur = valeur.encode("utf-16", "surrogatepass").decode("utf-16", "surrogatepass")
        yield valeur, contenu.count("\n", 0, match.start()) + 1


def verifier(projet):
    textes = defaultdict(set)
    polices = set()

    def est_police(chemin):
        return chemin.suffix != ".tres" or RESSOURCE_POLICE.match(
            (projet / chemin).read_text(encoding="utf-8")
        )

    @cache
    def couverture(chemin):
        if chemin.suffix == ".tres":
            definition = (projet / chemin).read_text(encoding="utf-8")
            ressources = {
                identifiant: Path(fichier)
                for fichier, identifiant in re.findall(
                    r'^\[ext_resource[^\n]*path=' + CHEMIN_POLICE + r' id="([^"]+)"\]',
                    definition,
                    re.MULTILINE,
                )
            }
            proprietes = re.findall(r"^(?:base_font|fallbacks)\s*=\s*(.+)$", definition, re.MULTILINE)
            ids = re.findall(ID_RESSOURCE, "\n".join(proprietes))
            return set().union(*(couverture(ressources[i]) for i in ids))
        with TTFont(projet / chemin) as police:
            glyphes = set(police.getBestCmap())
        importation = (projet / chemin.with_suffix(chemin.suffix + ".import")).read_text()
        secours = re.search(r"^fallbacks=(.*)$", importation, re.MULTILINE)
        if secours:
            for fichier in re.findall(CHEMIN_POLICE, secours[1]):
                glyphes.update(couverture(Path(fichier)))
        return glyphes

    for chemin, contenu in sources(projet):
        if chemin.suffix == ".tres" and RESSOURCE_POLICE.match(contenu):
            continue
        for valeur, ligne in chaines(contenu):
            if valeur.startswith("res://"):
                police = Path(valeur.removeprefix("res://"))
                if police.suffix in {".ttf", ".otf", ".woff", ".woff2", ".tres"} and est_police(police):
                    polices.add(police)
            if valeur.startswith(("res://", "user://", "uid://", "http://", "https://", "ws://", "wss://")):
                continue
            for caractere in set(valeur):
                if unicodedata.category(caractere) not in {"Cc", "Cf", "Cs"}:
                    textes[ord(caractere)].add(f"{chemin}:{ligne}")

    for nom in ("comptes.py", "lobby.py"):
        chemin = projet.parent / "salons" / nom
        if not chemin.is_file():
            continue
        arbre = ast.parse(chemin.read_text(encoding="utf-8"))
        for noeud in ast.walk(arbre):
            if isinstance(noeud, ast.Constant) and isinstance(noeud.value, str):
                for caractere in set(noeud.value):
                    if ord(caractere) > 127 and unicodedata.category(caractere) not in {"Cc", "Cf", "Cs"}:
                        textes[ord(caractere)].add(f"salons/{chemin.name}:{noeud.lineno}")

    if not polices:
        raise ValueError("Aucune police embarquée trouvée")
    manques = 0
    for police in sorted(polices):
        for code in sorted(textes.keys() - couverture(police)):
            caractere = chr(code)
            endroits = ", ".join(sorted(textes[code]))
            print(f"{police} · U+{code:04X} {caractere!r} · {endroits}")
            manques += 1
    if manques == 0:
        print(f"{len(textes)} caractères couverts par les {len(polices)} chaînes de polices embarquées.")
    return bool(manques)


if __name__ == "__main__":
    analyse = argparse.ArgumentParser(description=__doc__)
    analyse.add_argument("--projet", type=Path, default=PROJET)
    raise SystemExit(verifier(analyse.parse_args().projet))
