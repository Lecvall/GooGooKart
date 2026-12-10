"""Peint le panorama du soir avec Pillow, sans texture externe."""
from PIL import Image
from math import cos, sin, pi, exp
from pathlib import Path
import random

rng = random.Random(54)
largeur, hauteur = 1024, 512
nappes = []
for w,h in [(32,38),(75,85),(163,180),(330,320)]:
    bruit = Image.new("L",(w,h))
    bruit.putdata([rng.randrange(256) for _ in range(w*h)])
    bruit.paste(bruit.crop((0,0,1,h)),(w-1,0))
    nappes.append(bruit.resize((largeur,hauteur),Image.Resampling.BICUBIC).load())
image = Image.new("RGB",(largeur,hauteur))
pixels=image.load()
for y in range(hauteur):
    elev=(.5-y/hauteur)*pi
    for x in range(largeur):
        az=(x/largeur-.78)*2*pi
        halo=exp(-5*(1-cos(az))-9*abs(elev-.09))
        t=exp(-4*abs(elev))
        fond=[v+(h-v)*t for v,h in zip((72,128,203),(249,190,173))]
        fond=[min(255,v+halo*s) for v,s in zip(fond,(49,39,12))]
        b=sum(n[x,y]*p for n,p in zip(nappes,(.54,.26,.14,.06)))
        masque=min(1,max(0,(b-142)/9))*min(1,max(0,(elev-.008)*21))
        lumiere=min(1,max(0,(b-144)/35))
        for i,(ombre,clair) in enumerate(zip((169,150,185),(255,216,185))):
            fond[i]=fond[i]*(1-masque)+(ombre+(clair-ombre)*lumiere)*masque
        if cos(az)*cos(elev-.09)>.9997: fond=(255,247,189)
        pixels[x,y]=tuple(int(c) for c in fond)
image.save(Path(__file__).resolve().parents[3]/"goo-goo-kart/assets/arenes/docks/ciel.jpg",quality=89)
