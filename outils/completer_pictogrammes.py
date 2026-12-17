#!/usr/bin/env python3
# /// script
# dependencies = ["fonttools"]
# ///
"""Ajoute les glyphes Noto au sous-ensemble Pictogrammes avec uv run.

Passez le dossier des polices Noto Sans, Noto Sans Symbols et Noto Sans
Symbols 2 (version statique Regular). Les métriques verticales de la police
du jeu sont conservées pour éviter de modifier la hauteur des menus.
"""

import argparse
from pathlib import Path

from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont


DESTINATION = Path(__file__).resolve().parents[1] / "goo-goo-kart/ui/polices/Pictogrammes.ttf"
SOURCES = {
    "NotoSansSymbols2-Regular.ttf": "⌖◆◉★♨✦➤▶◀♠",
    "NotoSansSymbols-Regular.ttf": "♪♫←↑→↓",
    "NotoSans-Regular.ttf": "ʳᵉ",
}


def completer(dossier):
    with TTFont(DESTINATION, recalcTimestamp=False) as police:
        ordre = list(police.getGlyphOrder())
        droits = set(police["name"].getDebugName(0).splitlines())
        for fichier, caracteres in SOURCES.items():
            with TTFont(dossier / fichier) as source:
                droits.update(source["name"].getDebugName(0).splitlines())
                glyphes = source.getGlyphSet()
                facteur = police["head"].unitsPerEm / source["head"].unitsPerEm
                for caractere in caracteres:
                    code = ord(caractere)
                    if code in police.getBestCmap():
                        continue
                    nom_source = source.getBestCmap()[code]
                    nom = f"uni{code:04X}"
                    plume = TTGlyphPen(None)
                    contours = DecomposingRecordingPen(glyphes)
                    glyphes[nom_source].draw(contours)
                    contours.replay(TransformPen(plume, (facteur, 0, 0, facteur, 0, 0)))
                    glyphe = plume.glyph()
                    police["glyf"][nom] = glyphe
                    glyphe.recalcBounds(police["glyf"])
                    largeur = source["hmtx"][nom_source][0]
                    police["hmtx"][nom] = (round(largeur * facteur), glyphe.xMin)
                    ordre.append(nom)
                    for table in police["cmap"].tables:
                        if table.isUnicode():
                            table.cmap[code] = nom
        police.setGlyphOrder(ordre)
        noms = police["name"]
        for entree in noms.names:
            if entree.nameID == 0:
                entree.string = "\n".join(sorted(droits))
            elif entree.nameID in (1, 3, 4, 6, 16):
                entree.string = "GooGooKart Pictogrammes" if entree.nameID != 6 else "GooGooKart-Pictogrammes"
        police.save(DESTINATION)


if __name__ == "__main__":
    analyse = argparse.ArgumentParser(description=__doc__)
    analyse.add_argument("dossier_noto", type=Path)
    completer(analyse.parse_args().dossier_noto)
