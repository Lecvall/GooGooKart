"""Dessine en haute résolution puis réduit l'insigne sur le capot de Rémy."""
from pathlib import Path
from PIL import Image, ImageDraw

racine = Path(__file__).resolve().parents[3]
image = Image.new("RGBA", (512, 512))
plume = ImageDraw.Draw(image)
encre = "#54372e"
plume.ellipse((9, 9, 503, 503), fill=encre)
plume.ellipse((23, 23, 489, 489), fill="#f3ce83")
plume.ellipse((32, 32, 480, 480), fill="#fff3d4")
# Cuillère posée en diagonale, manche arrondi en bas à gauche.
plume.line([(142, 371), (337, 194)], fill=encre, width=34)
plume.ellipse((126, 355, 159, 388), fill=encre)
plume.line([(143, 369), (333, 197)], fill="#ba7743", width=19)
bol = Image.new("RGBA", (154, 176))
b = ImageDraw.Draw(bol)
b.ellipse((20, 7, 136, 166), fill=encre)
b.ellipse((29, 15, 127, 157), fill="#d59650")
b.arc((37, 27, 119, 133), 165, 267, fill="#ffe2a1", width=9)
bol = bol.rotate(-41, Image.Resampling.BICUBIC, expand=True)
image.alpha_composite(bol, (348-bol.width//2, 168-bol.height//2))
# Le chiffre est tracé à la main comme sur la fiche.
plume = ImageDraw.Draw(image)
plume.arc((109, 112, 220, 217), 185, 382, fill=encre, width=17)
plume.line([(210, 187),(194, 206),(126, 267),(218, 263)], fill=encre, width=17, joint="curve")
image.resize((128,128),Image.Resampling.LANCZOS).save(
    racine/"goo-goo-kart/assets/pilotes/remy/medaillon.webp",lossless=True)
