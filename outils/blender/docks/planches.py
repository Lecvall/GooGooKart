"""Compose les planches à partir des deux captures Godot de capturer.gd."""
from pathlib import Path
import re
import sys
from PIL import Image, ImageDraw, ImageFont

racine = Path(__file__).resolve().parents[3]
images = Path(sys.argv[1])
sortie = racine / "captures/arenes/docks"
police = ImageFont.truetype("DejaVuSans-Bold.ttf", 22)
numero = ImageFont.truetype("DejaVuSans-Bold.ttf", 16)
scene = (racine / "goo-goo-kart/arenes/docks/docks.tscn").read_text()
for angle in ("heros", "plan"):
    concept = Image.open(racine / f"design/arenes/docks-sales/{angle}.png").convert("RGB")
    vue = Image.open(images / f"{angle}.png").convert("RGB")
    titre = "Godot · Vue de trois quarts"
    if angle == "plan":
        dessin = ImageDraw.Draw(vue)
        for nom, x, z in re.findall(r'\[node name="(Depart\d+|Bosquet\d+|Cube\d+)"[^\n]*\nposition = Vector3\(([-.\d]+), [^,]+, ([-.\d]+)\)', scene):
            cx = vue.width / 2 + float(x) * vue.height / 78
            cy = vue.height / 2 + float(z) * vue.height / 78
            if nom.startswith("Depart"):
                dessin.ellipse((cx-12,cy-12,cx+12,cy+12), fill="#ffc15a", outline="#18242e", width=2)
                dessin.text((cx,cy),nom[6:],font=numero,fill="#18242e",anchor="mm")
            else:
                cube = nom.startswith("Cube")
                dessin.regular_polygon((cx,cy,12),6 if cube else 5,fill="#57e5e9" if cube else "#95d97a",outline="#18242e",width=2)
        vue = vue.crop((180,0,1100,720))
        titre = "Godot · Plan de circulation"
    largeur = 1100 if angle == "heros" else 900
    hauteur = 619 if angle == "heros" else 900
    planche = Image.new("RGB",(2*largeur,hauteur+44),"#162939")
    for i,photo in enumerate((concept,vue)):
        photo.thumbnail((largeur,hauteur),Image.Resampling.LANCZOS)
        planche.paste(photo,(i*largeur+(largeur-photo.width)//2,44+(hauteur-photo.height)//2))
    bandeau=ImageDraw.Draw(planche)
    bandeau.text((15,9),"Concept validé",font=police,fill="white")
    bandeau.text((largeur+15,9),titre,font=police,fill="white")
    planche.save(sortie / f"comparaison-{angle}.webp",quality=92)
