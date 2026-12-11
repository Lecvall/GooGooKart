"""Icône du HUD de la Sauce Lawin : un petit feu qui lance un regard noir.

Dessinée en grand puis réduite à 96 px, comme les autres icônes de ui/hud.
Usage : python3 outils/dessiner_lawin.py [--apercu chemin.png]
"""
import argparse
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

TAILLE = 96
ECHELLE = 8
N = TAILLE * ECHELLE
SORTIE = Path(__file__).resolve().parent.parent / "goo-goo-kart" / "ui" / "hud" / "lawin.webp"

CONTOUR = (58, 14, 10, 255)
ROUGE = (226, 47, 24)
ORANGE = (255, 128, 22)
JAUNE = (255, 214, 64)
CREME = (255, 246, 196)
NOIR = (34, 10, 12, 255)


def p(x, y):
    return (x * N, y * N)


def bezier(a, b, c, pas=40):
    return [((1 - t) ** 2 * a[0] + 2 * (1 - t) * t * b[0] + t * t * c[0],
             (1 - t) ** 2 * a[1] + 2 * (1 - t) * t * b[1] + t * t * c[1])
            for t in (i / pas for i in range(pas + 1))]


def flamme(cx, bas, largeur, hauteur, penche=0.0):
    """Silhouette d'une flamme : un ventre rond et trois langues qui ondulent vers le haut."""
    rayon = largeur / 2
    cy = bas - rayon
    points = []
    # Ventre : demi-cercle du bas, de droite à gauche.
    for i in range(41):
        a = math.pi * i / 40
        points.append((cx + rayon * math.cos(a), cy + rayon * math.sin(a) * 0.92))
    haut = bas - hauteur
    gauche = (cx - rayon, cy)
    droite = (cx + rayon, cy)
    # Langue gauche, langue centrale (la plus haute, qui se recourbe), langue droite.
    pointe_g = (cx - rayon * 1.08 + penche, haut + hauteur * 0.24)
    creux_g = (cx - rayon * 0.36, cy - hauteur * 0.22)
    pointe_c = (cx + rayon * 0.02 + penche * 1.4, haut)
    creux_d = (cx + rayon * 0.4, cy - hauteur * 0.26)
    pointe_d = (cx + rayon * 1.05 + penche, haut + hauteur * 0.17)
    points += bezier(gauche, (cx - rayon * 1.05, cy - hauteur * 0.12), pointe_g)
    points += bezier(pointe_g, (cx - rayon * 0.5, cy - hauteur * 0.36), creux_g)
    points += bezier(creux_g, (cx - rayon * 0.6, haut + hauteur * 0.3), pointe_c)
    points += bezier(pointe_c, (cx + rayon * 0.45, haut + hauteur * 0.3), creux_d)
    points += bezier(creux_d, (cx + rayon * 0.55, cy - hauteur * 0.45), pointe_d)
    points += bezier(pointe_d, (cx + rayon * 1.1, cy - hauteur * 0.1), droite)
    return [(x * N, y * N) for x, y in points]


def masque(contour):
    m = Image.new("L", (N, N), 0)
    ImageDraw.Draw(m).polygon(contour, fill=255)
    return m


def degrade(haut, milieu, bas, y0, y1):
    """Dégradé vertical sur toute l'image, de y0 (haut) à y1 (bas), en fractions."""
    image = Image.new("RGBA", (N, N))
    d = ImageDraw.Draw(image)
    for y in range(N):
        t = min(1, max(0, (y / N - y0) / (y1 - y0)))
        a, b, u = (haut, milieu, t * 2) if t < .5 else (milieu, bas, t * 2 - 1)
        d.line([(0, y), (N, y)], fill=tuple(round(a[i] + (b[i] - a[i]) * u) for i in range(3)) + (255,))
    return image


def dessiner():
    image = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    corps = masque(flamme(.5, .93, .68, .88, penche=-.03))
    coeur = masque(flamme(.5, .9, .48, .6, penche=.01))
    # Contour épais et sombre, comme les autres icônes.
    bord = corps.filter(ImageFilter.MaxFilter(2 * (ECHELLE * 3) + 1))
    image.paste(Image.new("RGBA", (N, N), CONTOUR), (0, 0), bord)
    image.paste(degrade(ROUGE, ORANGE, JAUNE, .06, .95), (0, 0), corps)
    image.paste(degrade(ORANGE, JAUNE, CREME, .38, .92), (0, 0), coeur)
    # Reflet sur la joue gauche.
    reflet = Image.new("L", (N, N), 0)
    ImageDraw.Draw(reflet).ellipse([*p(.24, .58), *p(.31, .72)], fill=110)
    reflet = ImageChops.multiply(reflet.filter(ImageFilter.GaussianBlur(ECHELLE * 2)), corps)
    image.paste(Image.new("RGBA", (N, N), (255, 255, 230, 255)), (0, 0), reflet)

    d = ImageDraw.Draw(image)
    # Regard noir : yeux plissés, coupés en biais par des sourcils froncés en V.
    for signe in (-1, 1):
        cx = .5 + signe * .115
        d.ellipse([*p(cx - .085, .555), *p(cx + .085, .705)], fill=NOIR)
        d.ellipse([*p(cx - .07, .57), *p(cx + .07, .69)], fill=(255, 255, 250, 255))
        # Pupille tournée vers le côté : il toise.
        d.ellipse([*p(cx - .02 + .028, .605), *p(cx + .04 + .028, .675)], fill=NOIR)
        d.ellipse([*p(cx + .021, .614), *p(cx + .036, .63)], fill=(255, 255, 255, 255))
        # Paupière : un trapèze couleur flamme qui écrase le haut de l'œil vers le nez.
        interieur = cx - signe * .1
        exterieur = cx + signe * .1
        d.polygon([p(interieur, .50), p(exterieur, .50), p(exterieur, .575), p(interieur, .635)],
                  fill=(255, 176, 40, 255))
        # Sourcil épais.
        d.line([p(exterieur + signe * .005, .55), p(interieur - signe * .005, .625)],
               fill=NOIR, width=ECHELLE * 5, joint="curve")
        for bout in (p(exterieur + signe * .005, .55), p(interieur - signe * .005, .625)):
            r = ECHELLE * 2.5
            d.ellipse([bout[0] - r, bout[1] - r, bout[0] + r, bout[1] + r], fill=NOIR)
    # Bouche boudeuse, en arc vers le bas.
    d.arc([*p(.41, .765), *p(.59, .865)], start=200, end=340, fill=NOIR, width=ECHELLE * 4)

    return image.resize((TAILLE, TAILLE), Image.LANCZOS)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--apercu", help="enregistre aussi un agrandissement sur fond sombre")
    args = parser.parse_args()
    icone = dessiner()
    icone.save(SORTIE, "WEBP", lossless=True)
    print("Écrit", SORTIE)
    if args.apercu:
        fond = Image.new("RGBA", (TAILLE * 4, TAILLE * 4), (60, 60, 80, 255))
        fond.alpha_composite(icone.resize((TAILLE * 4, TAILLE * 4), Image.NEAREST))
        fond.save(args.apercu)


if __name__ == "__main__":
    main()
