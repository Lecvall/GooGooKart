"""Reconstruit la planche et les portraits monochromes d'Aléatoire (Pillow)."""

from math import cos, pi, sin
from pathlib import Path

from PIL import Image, ImageDraw, ImageOps


DOSSIER = Path(__file__).resolve().parent
JEU = DOSSIER.parents[1] / "goo-goo-kart"
TAILLE = 96
BASSIN = (48, 68)
# Chaque quart de planche a son propre pilote. Repères : sommet, bassin X, bassin Y.
VUES = [
    (6, 301, 502),      # Face : bûcheron joyeux.
    (44, 823, 506),     # Avant-droite : mécanicien furieux.
    (690, 183, 1168),   # Droite : ado effrayé.
    (706, 847, 1200),   # Arrière-droite : grand-père triste.
    (32, 300, 536),     # Dos : homme en costume surpris.
    (10, 935, 521),     # Arrière-gauche : punk dégoûté.
    (677, 424, 1172),   # Gauche : basketteur blasé.
    (672, 995, 1159),   # Avant-gauche : intello en plein fou rire.
]
GRIS = (12, 41, 69, 100, 138, 177, 216, 255)
PALETTE = bytes(valeur for gris in GRIS for valeur in (gris,) * 3)
INDICES = [min(range(len(GRIS)), key=lambda i: abs(GRIS[i] - v)) for v in range(256)]


def monochrome(image):
    indices = ImageOps.grayscale(image).point(INDICES)
    resultat = Image.frombytes("P", indices.size, indices.tobytes())
    resultat.putpalette(PALETTE)
    return resultat


def interrogation(dessin, x, y):
    dessin.rectangle((x, y, x + 8, y + 9), fill="#292929")
    dessin.line((x, y, x + 6, y), fill="white")
    dessin.line((x + 2, y + 9, x + 10, y + 9), fill="#b1b1b1")
    for j, ligne in enumerate(("01110", "10001", "00001", "00110", "00100", "00000", "00100")):
        for i, pixel in enumerate(ligne):
            if pixel == "1":
                dessin.point((x + 2 + i, y + 1 + j), fill="white")


def vue(source, secteur):
    haut, centre, assise = VUES[secteur]
    debut = (secteur % 2) * (source.width // 2)
    fin = source.width if secteur % 2 else source.width // 2
    facteur = (BASSIN[1] - 6) / (assise - haut)
    # Seul le haut des jambes dépasse de la coque.
    extrait = source.crop((debut, haut, fin, assise + round(5 / facteur)))
    extrait = extrait.resize((round(extrait.width * facteur), round(extrait.height * facteur)),
                             Image.Resampling.BOX)
    cellule = Image.new("RGBA", (TAILLE, TAILLE))
    cellule.paste(extrait, (BASSIN[0] - round((centre - debut) * facteur), 6))
    return cellule


def animer(cellule, angle, pose, phase):
    image = Image.new("RGBA", cellule.size)
    for y in range(TAILLE):
        haut = max(0, min(1, (BASSIN[1] - y) / 57))
        # Le haut du corps se penche au virage, le bassin reste sur le siège.
        penche = 5 * pose * cos(angle * pi / 4) + (phase - 1) * 0.9
        x = round(penche * haut)
        # De profil, le virage se lit dans la hauteur de l'épaule la plus proche.
        epaule = 2 * pose * sin(angle * pi / 4)
        ligne = y - round(haut * (epaule + (1 if phase == 1 else 0)))
        if ligne >= 0:
            image.paste(cellule.crop((0, ligne, TAILLE, ligne + 1)), (x, y))
    return image


def brouiller(image, intensite):
    # Deux filets blancs débordent des cheveux même entre les parasites.
    dessin = ImageDraw.Draw(image)
    for y, sens in [(13, -1), (29, 1)]:
        bord = image.crop((0, y, TAILLE, y + 1)).getbbox()
        x = bord[0] if sens == -1 else bord[2] - 1
        dessin.line((x, y, x + sens * (3 + intensite), y), fill="white")
        dessin.point((x + sens * (5 + intensite), y), fill="#b1b1b1")
    if intensite == 0:
        return
    # L'écho garde l'ancienne silhouette. Son tramage laisse voir le décor.
    force = intensite == 2
    masque = image.getchannel("A")
    echo = ImageOps.colorize(ImageOps.grayscale(image), "#454545", "#d8d8d8").convert("RGBA")
    trame = ImageDraw.Draw(masque)
    trame.rectangle((0, 54, TAILLE - 1, TAILLE - 1), fill=0)
    for y in range(3, 54, 4):
        trame.line((0, y, TAILLE - 1, y), fill=0)
    echo.putalpha(masque)

    # Un seul côté du visage tombe en gros carrés JPEG, l'autre reste identifiable.
    boite = (34, 12, 58, 36) if force else (40, 35, 58, 53)
    bloc = 6 if force else 3
    morceau = image.crop(boite)
    pixels = morceau.resize((morceau.width // bloc, morceau.height // bloc), Image.Resampling.BOX)
    image.paste(pixels.resize(morceau.size, Image.Resampling.NEAREST), boite)
    bandes = [(11, 5, -12), (21, 6, 14), (39, 5, -10), (53, 3, 8)] if force else [
        (15, 4, 8), (28, 3, -9), (42, 4, 7)]
    for y, hauteur, decalage in bandes:
        bande = image.crop((0, y, TAILLE, y + hauteur))
        dessin.rectangle((0, y, TAILLE - 1, y + hauteur - 1), fill=(0, 0, 0, 0))
        image.paste(bande, (decalage, y))
    double = Image.new("RGBA", image.size)
    double.paste(echo, (-10, 1) if force else (7, -1))
    double.alpha_composite(image)
    image.paste(double)
    for y, sens in [(12, -1), (23, 1), (40, -1)]:
        bord = image.crop((0, y, TAILLE, y + 1)).getbbox()
        x = bord[0] if sens < 0 else bord[2] - 1
        dessin.line((x, y, x + sens * (5 + intensite), y), fill="#d8d8d8")
        x += sens * (9 + intensite)
        dessin.rectangle((x, y - 1, x + 2, y), fill="#8a8a8a")
    # Un macrobloc du tirage se substitue à quelques pixels de la chevelure.
    bord = image.crop((0, 15, TAILLE, 16)).getbbox()
    interrogation(dessin, bord[2] - 6, 8)


def portraits():
    source = Image.open(DOSSIER / "reference.webp").convert("RGBA")
    visages = [(23, 0, 361, 338), (804, 0, 1142, 338),
               (380, 506, 718, 844), (1161, 506, 1499, 844)]
    vignette = Image.new("RGB", (96, 96), "#646464")
    for i, cadre in enumerate(visages):
        tete = source.crop(cadre).resize((47, 47), Image.Resampling.BOX)
        vignette.paste(tete, ((i % 2) * 49, (i // 2) * 49), tete)
    insigne = Image.new("RGBA", (11, 10))
    interrogation(ImageDraw.Draw(insigne), 0, 0)
    insigne = insigne.resize((22, 20), Image.Resampling.NEAREST)
    vignette.paste(insigne, (37, 38), insigne)
    vignette = monochrome(vignette).convert("RGB")
    for dossier, taille in [("vitrine/pilotes", (441, 442)), ("hud", (96, 96))]:
        portrait = vignette.resize(taille, Image.Resampling.NEAREST)
        portrait.save(JEU / "ui" / dossier / "aleatoire.webp", lossless=True)


def preparer():
    sources = []
    for nom in ("vues_avant", "vues_arriere"):
        source = Image.open(DOSSIER / (nom + ".webp")).convert("RGBA")
        source.putalpha(source.getchannel("A").point(lambda a: 255 if a >= 150 else 0))
        sources.append(source)
    planche = Image.new("RGBA", (8 * TAILLE, 15 * TAILLE))
    for secteur in range(8):
        cellule = vue(sources[secteur // 4], secteur)
        for rang, pose in enumerate((0, -1, 1)):
            for phase in range(5):
                image = animer(cellule, secteur, pose, phase % 3)
                brouiller(image, max(0, phase - 2))
                planche.paste(image, (secteur * TAILLE, (5 * rang + phase) * TAILLE))
    alpha = planche.getchannel("A").point(lambda a: 255 if a >= 150 else 0)
    resultat = monochrome(planche)
    transparent = len(GRIS)
    resultat.putpalette(PALETTE + bytes(3))
    resultat.paste(transparent, mask=ImageOps.invert(alpha))
    resultat.save(JEU / "assets/pilotes/aleatoire/pilote.png", transparency=transparent, optimize=True)
    portraits()


if __name__ == "__main__":
    preparer()
