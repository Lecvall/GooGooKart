"""Visage en relief tiré de la première case et corps à carreaux en huit gris."""

import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "hmigo"))
import poses_rig as p
from base_rig import (
    MAT,
    RACINE,
    Piece,
    V,
    X,
    Z,
    bras,
    buste,
    creer,
    finir,
    jambe,
    origine_main,
    tronc,
)

GRIS = (12, 41, 69, 100, 138, 177, 216, 255)
COULEURS = {str(i): f"{c:02x}" * 3 for i, c in enumerate(GRIS)}
PIXEL = 0.014


def portrait(rig, groupe):
    # La grille de face conserve les pixels opaques du bûcheron. Les marches
    # de la silhouette relient les deux nappes incurvées jusque sous la barbe.
    image = bpy.data.images.load(str(RACINE / "goo-goo-kart/assets/pilotes/aleatoire/pilote.png"))
    image.colorspace_settings.name = "Non-Color"
    pixels = image.pixels[:]
    dessin = {}
    for y in range(4, 43):
        for x in range(96):
            if y >= 35 and abs(x - 47.5) > 16 - (y - 35) * 0.86:
                continue
            i = 4 * ((image.size[1] - 1 - y) * image.size[0] + x)
            if pixels[i + 3] > 0.5:
                dessin[x, y] = str(min(range(8), key=lambda j: abs(pixels[i] * 255 - GRIS[j])))
    bpy.data.images.remove(image)
    piece = Piece("Portrait", "Tete")
    sommets = {}

    def indice(x, y, face):
        cle = x, y, face
        if cle not in sommets:
            sommets[cle] = len(piece.points)
            dx = (x - 48) / 18
            dz = (y - 25) / 19
            relief = max(0.018, 0.167 - 0.108 * dx**2 - 0.102 * dz**2)
            if face == -1:
                relief += 0.031 * max(0, 1 - ((x - 49) / 6) ** 2 - ((y - 26) / 5) ** 2)
            piece.points.append(V(((x - 48) * PIXEL, face * relief, p.TETE + (39 - y) * PIXEL)))
            piece.poids.append({"Tete": 1})
        return sommets[cle]

    for (x, y), teinte in dessin.items():
        contour = [(x, y), (x + 1, y), (x + 1, y + 1), (x, y + 1)]
        devant, derriere = [[indice(a, b, f) for a, b in contour] for f in (-1, 1)]
        piece.faces += [tuple(reversed(devant)), tuple(derriere)]
        bonnet = 2 + ((x // 2) % 2) + int(y < 12)
        dos = (bonnet if y < 19 else 1 + (x // 3 + y // 4) % 2) if teinte != "0" else 0
        piece.teintes += [teinte, str(dos)]
        for i, (dx, dy) in enumerate([(0, -1), (1, 0), (0, 1), (-1, 0)]):
            if (x + dx, y + dy) not in dessin:
                j = (i + 1) % 4
                piece.faces.append((devant[i], devant[j], derriere[j], derriere[i]))
                piece.teintes.append("0" if teinte != "7" else "5")
    finir(piece, rig, groupe)


def carreaux(obj, n, debut, fin, rythme):
    # Motif porté par les faces. Il suit les déformations sans filtrage.
    for i in range(6):
        if not obj.data.materials.get(str(i)):
            obj.data.materials.append(MAT[str(i)])
    for f in obj.data.polygons:
        i, j = divmod(f.index, n)
        if debut <= i < fin:
            teinte = [2, 3, 4, 3][j % 4] + [0, -1, 0, 1][(i // rythme) % 4]
            f.material_index = obj.data.materials.find(str(teinte))


def insigne(rig, groupe):
    # Le « ? » reprend le macrobloc de brouillage de la planche.
    plaque = Piece("Point d’interrogation", "Colonne")
    o = Z * (p.BASSIN + 0.221)
    contour = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for y, ligne in enumerate(
        (
            "000000000",
            "011111110",
            "011777110",
            "017111710",
            "011111710",
            "011117110",
            "011171110",
            "011111110",
            "011171110",
            "011111110",
            "000000000",
        )
    ):
        for x, c in enumerate(ligne):
            plaque.anneaux(
                [
                    [o + V(((4 - x + a * 0.5) * 0.014, d, (5 - y + b * 0.5) * 0.014)) for a, b in contour]
                    for d in (0.134, 0.166)
                ],
                c,
            )
    finir(plaque, rig, groupe)


def torse(rig, groupe):
    tronc(rig, groupe, "1", "1", 0.067, 0.014)
    obj = buste(
        rig,
        groupe,
        ["0", "1"] + ["2"] * 12 + ["1", "0"],
        [
            (-0.024, 0.185, 0.146),
            (-0.012, 0.202, 0.152),
            (0.012, 0.205, 0.152),
            (0.044, 0.21, 0.152),
            (0.072, 0.213, 0.154),
            (0.099, 0.215, 0.156),
            (0.127, 0.219, 0.159),
            (0.155, 0.22, 0.159),
            (0.183, 0.216, 0.159),
            (0.21, 0.214, 0.157),
            (0.235, 0.208, 0.155),
            (0.263, 0.204, 0.149),
            (0.283, 0.197, 0.143),
            (0.303, 0.188, 0.132),
            (0.317, 0.168, 0.124),
            (0.335, 0.142, 0.118),
            (0.35, 0.114, 0.104),
        ],
        28,
    )
    carreaux(obj, 28, 2, 14, 1)
    insigne(rig, groupe)
    revers = Piece("Col et boutons", "Colonne")
    for h in (0.151, 0.212, 0.273):
        revers.boule("6", (0, -0.157, p.BASSIN + h), (0.014, 0.011, 0.014), n=6, r=4)
    for _, s in p.COTES:
        revers.anneaux(
            [
                [
                    V((s * x, y, p.BASSIN + z))
                    for x, y, z in [
                        (0.009, -0.156 + d, 0.31),
                        (0.105, -0.161 + d, 0.229),
                        (0.158, -0.109 + d, 0.303),
                        (0.078, -0.096 + d, 0.35),
                    ]
                ]
                for d in (0, -0.012)
            ],
            "1",
        )
    finir(revers, rig, groupe)


def membre(rig, groupe, cote, s):
    e, c, m = p.EPAULE, p.COUDE, p.POIGNET
    obj = bras(
        rig,
        groupe,
        cote,
        s,
        [
            (e - 0.071, 0.036),
            (e - 0.042, 0.068),
            (e, 0.078),
            (e + 0.034, 0.08),
            (e + 0.064, 0.082),
            (e + 0.094, 0.081),
            (c - 0.056, 0.077),
            (c - 0.028, 0.072),
            (c, 0.069),
            (c + 0.029, 0.071),
            (c + 0.058, 0.075),
            (c + 0.086, 0.075),
            (m - 0.061, 0.076),
            (m - 0.043, 0.08),
            (m - 0.018, 0.077),
            (m - 0.014, 0.055),
            (m, 0.049),
            (m + 0.021, 0.047),
        ],
        ["2"] * 12 + ["0", "4", "1", "0", "5"],
        12,
    )
    carreaux(obj, 12, 1, 12, 1)
    main = Piece("Main" + cote, "Main" + cote)
    o = origine_main(s)
    main.boule("6", o + s * 0.051 * X, (0.063, 0.055, 0.061), n=10, r=6)
    for i in range(3):
        main.boule("5", o + V((s * 0.092, -0.027, 0.034 - i * 0.035)), (0.026, 0.036, 0.021), n=8, r=6)
    main.boule("6", o + V((s * 0.037, -0.052, 0.032)), (0.037, 0.022, 0.026), n=8, r=6)
    finir(main, rig, groupe)


def botte(rig, groupe, cote, s):
    jambe(
        rig,
        groupe,
        cote,
        s,
        ["0", "1", "2", "1", "2", "2", "3", "2", "2", "2", "3", "2", "2", "2", "1", "1", "1"],
        1.08,
        10,
    )
    pied = Piece("Bottine" + cote, "Pied" + cote)
    o = X * (s * 0.105)
    pied.profil(
        ["0", "4", "0", "1", "2", "1", "0", "1"],
        [
            (0, 0.082, 0.131, -0.052),
            (0.017, 0.094, 0.145, -0.052),
            (0.032, 0.094, 0.145, -0.052),
            (0.042, 0.095, 0.145, -0.052),
            (0.088, 0.094, 0.142, -0.052),
            (0.109, 0.088, 0.128, -0.048),
            (0.137, 0.077, 0.089, -0.014),
            (0.149, 0.079, 0.081, 0),
            (0.171, 0.072, 0.077, 0),
        ],
        12,
        origine=o,
    )
    for y, z in [(-0.124, 0.118), (-0.096, 0.132)]:
        pied.tube("5", [o + V((x, y, z - 8 * x * x)) for x in (-0.058, -0.04, 0.04, 0.058)], [0.008] * 4, 4)
    finir(pied, rig, groupe)


def construire(rig, tete, haut, manches, jambes):
    portrait(rig, tete)
    torse(rig, haut)
    for cote, s in p.COTES:
        membre(rig, manches, cote, s)
        botte(rig, jambes, cote, s)


if __name__ == "__main__":
    creer("Aleatoire", COULEURS, construire)
