"""Peigner une petite texture répétable pour la projection triplanaire du pelage."""
from pathlib import Path
from random import Random
from math import sin, tau
from PIL import Image, ImageDraw, ImageFilter

def peindre(destination):
    rng = Random(241)
    n = 192
    image = Image.new("RGB",(n,n),(223,219,210))
    brush = ImageDraw.Draw(image)
    for i in range(9400):
        x,y = rng.randrange(n),rng.randrange(n)
        dx = round(3 * sin(x*tau/n) + 2*sin(y*tau/n) + rng.uniform(-2,2))
        dy = rng.randrange(3,12)
        tone = rng.randrange(164,255)
        for u in (-n,0,n):
            for v in (0,-n):
                a,b = x+u,y+v
                brush.line([(a,b),(a+dx*.7,b+dy*.5),(a+dx,b+dy)], fill=(tone,tone,tone))
    image.filter(ImageFilter.GaussianBlur(.38)).save(destination)

if __name__ == '__main__':
    peindre(Path(__file__).resolve().parents[3]/'goo-goo-kart/assets/pilotes/dj_alpinus/pelage.png')
