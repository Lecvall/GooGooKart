"""Construction initiale uniquement. Pour réexporter les retouches, utiliser exporter_rig.py."""

import sys
from pathlib import Path

from mathutils import Quaternion as Q
from mathutils import Vector as V

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "remy_dj"))
from atelier_rig import VESTE, Piece, construire, jambes, poids_bras, transition
from poses_rig import COTES, Gabarit, X, Z

G = Gabarit(
    "Remy",
    0.126,
    0.223,
    0.060,
    0.155,
    0.304,
    0.456,
    0.283,
    0.420,
    0.048,
    0.100,
    (0.296, -0.399, 0.062),
    (0.145, 0.044, 0.031),
    ((0.008, 0.084, 0.082), (0.185, 0.326, 0.168), (0.279, 0.455, 0.493), (0.392, 0.568, 0.446)),
)
FOURRURE, CREME, ROSE = "ce955d", "f6cf9b", "e69a96"
BLANC, GRIS, BORD = "f9f6ec", "c4cbd0", "e0dcd2"
BASE = G.bassin * Z


def blouse(rig):
    def taille(i, p):
        return transition("Bassin", "Colonne", (p.z - G.bassin + 0.01) / 0.205)

    veste = Piece("Veste croisée", "Colonne", VESTE)
    veste.profil(
        BASE,
        [
            (-0.039, 0.111, 0.082),
            (-0.029, 0.146, 0.114),
            (-0.012, 0.179, 0.137),
            (0.012, 0.198, 0.151),
            (0.046, 0.215, 0.165),
            (0.082, 0.222, 0.17),
            (0.13, 0.221, 0.169),
            (0.18, 0.212, 0.163),
            (0.23, 0.195, 0.153),
            (0.269, 0.17, 0.138),
            (0.291, 0.154, 0.125),
            (0.316, 0.133, 0.107),
            (0.34, 0.111, 0.091),
            (0.362, 0.077, 0.067),
        ],
        BLANC,
        32,
        taille,
    )
    veste.profil(
        BASE,
        [
            (0.326, 0.115, 0.096),
            (0.334, 0.119, 0.1),
            (0.353, 0.111, 0.093),
            (0.364, 0.106, 0.091),
            (0.367, 0.092, 0.081),
        ],
        [BORD, BLANC, BLANC, GRIS],
        26,
    )
    veste.creer(rig, "Tenue")
    patte = Piece("Passepoil, double boutonnage et barrette", "Colonne", VESTE)
    patte.tube(
        [
            BASE + V(p)
            for p in [
                (-0.041, -0.145, 0.012),
                (-0.043, -0.161, 0.046),
                (-0.045, -0.166, 0.084),
                (-0.048, -0.165, 0.129),
                (-0.05, -0.159, 0.18),
                (-0.052, -0.15, 0.222),
                (-0.054, -0.143, 0.244),
                (-0.015, -0.14, 0.267),
                (0.034, -0.121, 0.292),
                (0.074, -0.089, 0.315),
            ]
        ],
        [0.0035] + [0.005] * 8 + [0.004],
        "9daac0",
        8,
        taille,
    )
    for z, y in [(0.073, 0.168), (0.14, 0.166), (0.207, 0.156)]:
        for x in (-0.023, 0.047):
            patte.boule(BASE + V((x, -y + 0.003, z)), (0.0115, 0.009, 0.0115), "50363b", 10, 6, taille)
    patte.tube(
        [
            BASE + V((x, y, z))
            for x, y, z in [(0.074, -0.131, 0.254), (0.10, -0.116, 0.259), (0.127, -0.093, 0.264)]
        ],
        [0.010, 0.010, 0.009],
        "c38330",
        10,
    )
    patte.creer(rig, "Tenue")
    cou = Piece("Cou crème", "Cou", VESTE)
    cou.profil(
        BASE,
        [(0.322, 0.079, 0.062), (0.357, 0.088, 0.074), (0.396, 0.094, 0.084), (0.446, 0.095, 0.089)],
        CREME,
        20,
        lambda i, p: transition("Colonne", "Cou", i / 3),
    )
    cou.creer(rig, "Tenue")


def bras(rig, cote, s):
    origine = BASE + G.hauteur * Z
    poids = poids_bras(G, cote, s)
    manche = Piece("Manche à revers" + cote, "Bras" + cote, VESTE)
    manche.profil(
        origine,
        [
            (0.082, 0.041),
            (0.109, 0.065),
            (0.139, 0.073),
            (0.159, 0.075),
            (0.19, 0.071),
            (0.218, 0.063),
            (0.232, 0.058),
            (0.233, 0.062),
            (0.237, 0.064),
            (0.25, 0.062),
            (0.255, 0.059),
            (0.255, 0.046),
            (0.247, 0.043),
        ],
        [BLANC] * 6 + [GRIS, BORD, BLANC, BORD, GRIS, GRIS],
        20,
        poids,
        s,
    )
    manche.creer(rig, "Tenue")
    membre = Piece("Patte avant" + cote, "Bras" + cote, VESTE)
    membre.profil(
        origine,
        [
            (0.176, 0.041),
            (0.218, 0.043),
            (0.251, 0.04),
            (0.271, 0.037),
            (0.286, 0.035),
            (0.297, 0.035),
            (0.304, 0.035),
            (0.313, 0.035),
            (0.323, 0.035),
            (0.345, 0.036),
            (0.373, 0.035),
            (0.411, 0.032),
            (0.433, 0.029),
            (0.455, 0.027),
            (0.472, 0.026),
        ],
        CREME,
        16,
        poids,
        s,
    )
    membre.creer(rig, "Pattes avant")
    patte = Piece("Doigts rosés" + cote, "Main" + cote, VESTE)
    o = origine + X * (s * G.poignet)
    patte.boule(o + V((s * 0.032, 0.004, 0)), (0.051, 0.042, 0.049), CREME, 16, 10)
    for i in range(-1, 2):
        p = o + V((s * (0.065 - 0.003 * abs(i)), -0.021, 0.024 * i))
        patte.boule(p, (0.021, 0.031, 0.0155), ROSE, 12, 7, rot=Q(Z, -s * 0.28))
    patte.boule(o + V((s * 0.024, -0.033, 0.026)), (0.026, 0.017, 0.021), ROSE, 12, 7, rot=Q(Z, -s * 0.4))
    patte.creer(rig, "Pattes avant")


def pattes(rig, cote, s):
    jambes(
        rig,
        G,
        cote,
        s,
        [
            (0.046, 0.028),
            (0.059, 0.031),
            (0.077, 0.032),
            (0.105, 0.029),
            (0.155, 0.029),
            (0.207, 0.032),
            (0.237, 0.035),
            (0.262, 0.036),
            (0.273, 0.037),
            (0.283, 0.038),
            (0.294, 0.038),
            (0.306, 0.039),
            (0.33, 0.041),
            (0.38, 0.049),
            (0.425, 0.057),
            (0.456, 0.064),
            (0.482, 0.066),
            (0.503, 0.066),
            (0.53, 0.062),
            (0.555, 0.046),
        ],
        FOURRURE,
        VESTE,
    )
    pied = Piece("Pied à trois doigts" + cote, "Pied" + cote, VESTE)
    o = s * G.hanche * X
    pied.profil(
        o,
        [
            (0, 0.044, 0.066, -0.025),
            (0.005, 0.058, 0.081, -0.027),
            (0.018, 0.071, 0.091, -0.029),
            (0.038, 0.075, 0.096, -0.027),
            (0.057, 0.069, 0.089, -0.024),
            (0.077, 0.058, 0.07, -0.016),
            (0.088, 0.041, 0.045, -0.004),
            (0.091, 0.022, 0.03),
        ],
        CREME,
        20,
    )
    for k in (-1, 0, 1):
        p = o + V((k * 0.041, -0.108 + 0.009 * abs(k), 0.032))
        pied.boule(p, (0.025, 0.05 - 0.006 * abs(k), 0.031), ROSE, 12, 7, rot=Q(Z, k * 0.13))
    pied.creer(rig, "Jambes et pieds")


def queue(rig):
    piece = Piece("Queue en S et pinceau", "Bassin", VESTE)
    centres = [
        G.queue[0],
        (0.041, 0.147, 0.097),
        (0.082, 0.207, 0.114),
        (0.139, 0.272, 0.132),
        G.queue[1],
        (0.215, 0.366, 0.25),
        (0.235, 0.397, 0.344),
        (0.253, 0.424, 0.426),
        G.queue[2],
        (0.297, 0.479, 0.555),
        (0.318, 0.505, 0.597),
        (0.341, 0.526, 0.614),
        (0.366, 0.543, 0.61),
        (0.387, 0.557, 0.58),
        (0.395, 0.567, 0.538),
        (0.396, 0.571, 0.493),
        G.queue[3],
    ]
    rayons = [
        0.032,
        0.031,
        0.029,
        0.027,
        0.025,
        0.025,
        0.024,
        0.024,
        0.026,
        0.028,
        0.03,
        0.035,
        0.038,
        0.037,
        0.03,
        0.021,
        0.002,
    ]

    def poids(i, p):
        if i < 2:
            return transition("Bassin", "Queue1", 0.5 + i * 0.5)
        if i < 7:
            return transition("Queue1", "Queue2", (i - 2) / 4)
        return transition("Queue2", "Queue3", (i - 6) / 4)

    piece.tube([BASE + V(p) for p in centres], rayons, [FOURRURE] * 10 + ["9e653c"] * 6, 14, poids)
    for i in range(3):
        debut = BASE + V((0.349 + 0.013 * i, 0.517 + 0.009 * i, 0.582))
        piece.tube(
            [debut, debut + V((0.009, 0.013, -0.04)), debut + V((0.013, 0.018, -0.077 - 0.016 * i))],
            [0.015, 0.016, 0.001],
            "b57a44",
            8,
            lambda j, p: {"Queue3": 1},
        )
    piece.creer(rig, "Queue")


def sculpter(rig):
    blouse(rig)
    queue(rig)
    for cote, s in COTES:
        bras(rig, cote, s)
        pattes(rig, cote, s)


if __name__ == "__main__":
    construire("remy", G, sculpter)
