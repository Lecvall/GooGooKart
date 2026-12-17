"""Construction initiale uniquement. Pour réexporter les retouches, utiliser exporter_rig.py."""

import sys
from math import cos, sin
from pathlib import Path

from mathutils import Quaternion as Q
from mathutils import Vector as V

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "remy_dj"))

from atelier_rig import (
    PEAU,
    POIL,
    Piece,
    angles,
    construire,
    jambes,
    poids_bras,
    transition,
)
from poses_rig import COTES, Gabarit, X, Y, Z

G = Gabarit(
    "Alpinus",
    0.174,
    0.245,
    0.085,
    0.257,
    0.508,
    0.768,
    0.364,
    0.45,
    0.071,
    0.16,
    (0.320, -0.451, 0.080),
    (0.164, 0.056, 0.070),
)
BASE = Z * G.bassin
# Les trois bruns du modèle historique (crinière, pelage, mèches) convertis en sRGB.
FONCE, BRUN, REFLET = "a76f47", "b67e4b", "bb8555"
CHAIR, ONGLES = "d5ae99", "e2bfa9"


def buste(rig):
    def taille(i, p):
        return transition("Bassin", "Colonne", (p.z - G.bassin + 0.025) / 0.231)

    dos = Piece("Dos et bassin", "Bassin", POIL)
    dos.profil(
        BASE,
        [
            (-0.063, 0.124, 0.088, 0.012),
            (-0.048, 0.17, 0.13, 0.017),
            (-0.009, 0.2, 0.151, 0.02),
            (0.046, 0.218, 0.16, 0.022),
            (0.116, 0.238, 0.17, 0.032),
            (0.192, 0.254, 0.178, 0.044),
            (0.268, 0.276, 0.182, 0.047),
            (0.328, 0.293, 0.177, 0.045),
            (0.382, 0.301, 0.169, 0.043),
            (0.418, 0.27, 0.157, 0.041),
            (0.466, 0.218, 0.134, 0.04),
            (0.504, 0.151, 0.112, 0.028),
            (0.532, 0.104, 0.087, 0.018),
            (0.548, 0.076, 0.065, 0.016),
        ],
        BRUN,
        28,
        taille,
    )
    dos.creer(rig, "Buste")
    torse = Piece("Plastron et pectoraux", "Colonne", PEAU)
    torse.boule(BASE + V((0, -0.077, 0.212)), (0.202, 0.112, 0.181), CHAIR, 22, 12, taille)
    for s in (-1, 1):
        torse.boule(
            BASE + V((s * 0.098, -0.095, 0.328)),
            (0.14, 0.109, 0.11),
            CHAIR,
            18,
            10,
            taille,
            rot=Q(Y, -0.16 * s),
        )
    torse.creer(rig, "Buste")
    nuque = Piece("Nuque", "Cou", POIL)
    nuque.profil(
        BASE,
        [
            (0.346, 0.137, 0.116),
            (0.4, 0.147, 0.117),
            (0.445, 0.153, 0.12),
            (0.499, 0.159, 0.119),
            (0.536, 0.144, 0.105),
        ],
        FONCE,
        22,
        lambda i, p: transition("Colonne", "Cou", i / 4),
    )
    nuque.creer(rig, "Buste")


def bras(rig, cote, s):
    o = BASE + G.hauteur * Z
    poids = poids_bras(G, cote, s)
    membre = Piece("Deltoïde et bras" + cote, "Bras" + cote, POIL)
    membre.profil(
        o,
        [
            (0.138, 0.09),
            (0.167, 0.112),
            (0.203, 0.136),
            (0.236, 0.15),
            (0.268, 0.158),
            (0.305, 0.156),
            (0.345, 0.144),
            (0.38, 0.132),
            (0.412, 0.123),
            (0.445, 0.119),
            (0.474, 0.115),
            (0.49, 0.112),
            (0.508, 0.111),
            (0.524, 0.112),
            (0.539, 0.115),
            (0.566, 0.119),
            (0.597, 0.125),
            (0.635, 0.128),
            (0.674, 0.121),
            (0.703, 0.106),
            (0.731, 0.088),
            (0.755, 0.073),
            (0.778, 0.065),
            (0.795, 0.052),
        ],
        BRUN,
        22,
        poids,
        s,
    )
    # Mèches enracinées sur le relief du deltoïde et de l'avant-bras.
    for d, rayon, largeur, fin, n in [(0.288, 0.137, 0.04, 0.382, 13), (0.627, 0.113, 0.034, 0.718, 11)]:
        for i, a in enumerate(angles(n)):
            radial = Y * sin(a) + Z * cos(a)
            x = d + 0.012 * sin(3 * a)
            centres = [
                o + s * x * X + radial * (rayon - 0.015),
                o + s * (x + 0.035) * X + radial * (rayon + 0.003),
                o + s * (fin + 0.016 * sin(4 * a)) * X + radial * (rayon + 0.001),
            ]
            membre.tube(
                centres,
                [largeur * 0.75, largeur, 0.002],
                (FONCE if i % 4 == 0 else REFLET if i % 3 == 0 else BRUN),
                7,
                poids,
            )
    membre.creer(rig, "Bras")
    poing = Piece("Main et pouce" + cote, "Main" + cote, PEAU)
    main = o + s * G.poignet * X
    poing.boule(main + V((s * 0.048, 0.008, 0.001)), (0.088, 0.071, 0.082), CHAIR, 18, 10)
    for i in range(4):
        z = 0.049 - 0.034 * i
        dx = 0.110 - 0.007 * abs(1 - i)
        trajet = [
            main + V((s * x, y, z))
            for x, y in [
                (dx - 0.033, -0.006),
                (dx, -0.024),
                (dx + 0.005, -0.05),
                (dx - 0.008, -0.069),
                (dx - 0.033, -0.08),
                (dx - 0.046, -0.074),
            ]
        ]
        poing.tube(trajet, [0.024, 0.023, 0.022, 0.021, 0.018, 0.012], CHAIR, 10)
        poing.boule(trajet[-2] + V((-0.003 * s, -0.013, 0)), (0.011, 0.005, 0.011), ONGLES, 9, 5)
    pouce = [
        main + V((s * x, y, z))
        for x, y, z in [
            (0.021, -0.012, 0.025),
            (0.027, -0.043, 0.044),
            (0.044, -0.061, 0.072),
            (0.056, -0.066, 0.093),
            (0.063, -0.066, 0.104),
        ]
    ]
    poing.tube(pouce, [0.033, 0.035, 0.029, 0.024, 0.016], CHAIR, 12)
    poing.boule(pouce[-1], (0.017, 0.017, 0.016), CHAIR, 10, 6)
    poing.boule(pouce[-1] + V((0.004 * s, -0.016, -0.004)), (0.012, 0.006, 0.014), ONGLES, 10, 6)
    poing.creer(rig, "Bras")


def pieds(rig, cote, s):
    jambes(
        rig,
        G,
        cote,
        s,
        [
            (0.064, 0.052),
            (0.085, 0.062),
            (0.111, 0.07),
            (0.14, 0.074),
            (0.185, 0.078),
            (0.228, 0.083),
            (0.269, 0.086),
            (0.293, 0.087),
            (0.313, 0.088),
            (0.33, 0.09),
            (0.35, 0.092),
            (0.374, 0.096),
            (0.4, 0.105),
            (0.442, 0.12),
            (0.484, 0.13),
            (0.524, 0.129),
            (0.568, 0.12),
            (0.599, 0.102),
            (0.63, 0.078),
        ],
        FONCE,
        POIL,
    )
    pied = Piece("Pied à quatre orteils" + cote, "Pied" + cote, PEAU)
    o = s * G.hanche * X
    pied.profil(
        o,
        [
            (0, 0.066, 0.079, -0.027),
            (0.006, 0.085, 0.101, -0.035),
            (0.028, 0.096, 0.112, -0.039),
            (0.05, 0.099, 0.115, -0.04),
            (0.078, 0.09, 0.102, -0.03),
            (0.096, 0.076, 0.086, -0.013),
            (0.114, 0.061, 0.061),
            (0.12, 0.042, 0.044),
        ],
        CHAIR,
        20,
    )
    for i in range(4):
        p = o + V((s * (-0.069 + i * 0.045), -0.144 + 0.01 * i, 0.039))
        pied.boule(p, (0.033 - 0.002 * i, 0.061 - i * 0.005, 0.039 - i * 0.002), CHAIR, 12, 8)
        pied.boule(p + V((0, -0.044 + 0.005 * i, 0.017)), (0.019 - 0.001 * i, 0.015, 0.013), ONGLES, 10, 6)
    pied.creer(rig, "Jambes et pieds")


def sculpter(rig):
    buste(rig)
    for cote, s in COTES:
        bras(rig, cote, s)
        pieds(rig, cote, s)


if __name__ == "__main__":
    construire("dj_alpinus", G, sculpter)
