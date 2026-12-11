"""python3 outils/blender/carbo/portraits.py <dossier des captures Godot>"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

captures = Path(sys.argv[1])
interface = Path(__file__).resolve().parents[3] / "goo-goo-kart/ui"
for prise, dossier, taille in [("visage", "hud", 96), ("buste", "vitrine/pilotes", 441)]:
    sujet = Image.open(captures / (prise + ".png")).convert("RGBA")
    fond = Image.new("RGB", sujet.size, "#645247")
    dessin = ImageDraw.Draw(fond)
    dessin.ellipse((23,18,617,741), fill="#fff0bc")
    ciel = Image.new("RGB", sujet.size, "#93cad3")
    collines = ImageDraw.Draw(ciel)
    collines.ellipse((-280,424,530,821), fill="#9abb73")
    collines.ellipse((234,474,850,728), fill="#749b5e")
    masque = Image.new("L", sujet.size)
    ImageDraw.Draw(masque).ellipse((47,42,593,710), fill=255)
    fond.paste(ciel, mask=masque)
    fond.paste(sujet, mask=sujet.getchannel("A"))
    fond.resize((taille,taille), Image.Resampling.LANCZOS).save(
        interface / dossier / "carbo.webp", quality=94, method=6)
