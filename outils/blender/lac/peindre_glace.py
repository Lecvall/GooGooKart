"""Peint la glace à l'échelle du lac (Python 3 et Pillow)."""
from math import cos, sin, tau
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw, ImageFilter

r = Random(458)
w, h = 1024, 768
bruit = Image.new("L", (32, 24))
bruit.putdata([r.randrange(256) for _ in range(32*24)])
brume = bruit.resize((w,h), Image.Resampling.BICUBIC)
fond = Image.new("RGB",(w,h))
fond.putdata([(48+t//4,133+t//4,208+t//7) for t in brume.getdata()])
dessin = ImageDraw.Draw(fond,"RGBA")
for i in range(140):
    x,y=r.randrange(w),r.randrange(h)
    longueur=r.uniform(12,104)
    dessin.polygon([(x,y),(x+longueur,y-8),(x+longueur*.4,y-.6)],fill=(175,231,255,r.randint(10,45)))
for i in range(135):
    x,y=r.randrange(w),r.randrange(h)
    angle=r.uniform(0,tau)
    points=[(x,y)]
    for j in range(r.randrange(2,7)):
        angle+=r.uniform(-.45,.45)
        d=r.uniform(9,43)
        x,y=x+d*cos(angle),y+d*sin(angle)
        points.append((x,y))
        if r.random()<.30:
            dessin.line([(x,y),(x+18*cos(angle+1),y+18*sin(angle+1)),(x+32*cos(angle+.8),y+32*sin(angle+.8))],fill=(197,242,255,86))
    dessin.line(points,fill=(32,105,182,72),width=3)
    dessin.line(points,fill=(211,247,255,r.randrange(85,184)),width=1)
for i in range(120):
    a=r.uniform(0,tau)
    rayon=r.uniform(.87,.99)
    longueur=r.uniform(.06,.68)
    points=[(w/2*(1+rayon*cos(a+longueur*j/40)),h/2*(1+rayon*sin(a+longueur*j/40))) for j in range(41)]
    dessin.line(points,fill=(232,251,255,r.randrange(26,88)),width=r.choice([1,1,2]))
for i in range(80):
    x,y=r.randrange(w),r.randrange(h)
    rayon=r.uniform(1,3)
    dessin.line([(x-rayon,y),(x+rayon,y)],fill=(243,255,255,151))
    dessin.line([(x,y-rayon),(x,y+rayon)],fill=(243,255,255,145))
fond.resize((512, 384), Image.Resampling.LANCZOS).save(Path(__file__).resolve().parents[3]/"goo-goo-kart/assets/arenes/lac/glace.webp",quality=89)
