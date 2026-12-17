"""Source initiale de Margeniol-Gardenwarfer II. Le .blend fait ensuite foi."""

import sys
from itertools import pairwise
from math import cos, pi, sin, tau
from pathlib import Path

from mathutils import Vector as V

sys.path.insert(0, str(Path(__file__).resolve().parent))
from base_rig import (
    COTES,
    Modele,
    Sculpture,
    X,
    Y,
    Z,
    angles,
    flexion,
    melange,
    rotation,
)

NACRE, IVOIRE = "edead8", "fff8df"
SAPIN, OLIVE, GALON = "63805f", "859858", "c6d17b"
OR, BRONZE, ROUGE, CUIR = "edb952", "bd742e", "af3540", "725647"


def uniforme(m):
    base = m.decalage * Z
    habit = Sculpture("Tunique et culotte", "Colonne")

    def poids(i, p):
        return melange("Bassin", "Colonne", (p.z - m.decalage - 0.055) / 0.165)

    habit.profil(
        [OLIVE] * 4 + [SAPIN] * 8,
        [
            (-0.014, 0.147, 0.089),
            (0.005, 0.235, 0.155),
            (0.053, 0.302, 0.200),
            (0.103, 0.331, 0.222),
            (0.135, 0.342, 0.230),
            (0.188, 0.35, 0.235),
            (0.248, 0.349, 0.23),
            (0.318, 0.33, 0.213),
            (0.39, 0.296, 0.189),
            (0.453, 0.249, 0.157),
            (0.491, 0.174, 0.133),
            (0.516, 0.112, 0.088),
            (0.522, 0.083, 0.073),
        ],
        36,
        origine=base + 0.016 * Y,
        poids=poids,
    )
    habit.profil(
        [CUIR, CUIR, BRONZE, CUIR, CUIR],
        [
            (0.102, 0.332, 0.223),
            (0.105, 0.337, 0.228),
            (0.108, 0.338, 0.228),
            (0.111, 0.339, 0.229),
            (0.146, 0.348, 0.236),
            (0.151, 0.344, 0.234),
        ],
        36,
        origine=base + 0.016 * Y,
        poids=poids,
    )
    for couleur, rayon, y in [(OR, 0.054, -0.224), (CUIR, 0.037, -0.235)]:
        habit.boule(couleur, base + V((0, y, 0.128)), (rayon, 0.012, rayon * 0.63))
    habit.tige(OR, base + V((-0.01, -0.245, 0.125)), base + V((0.042, -0.245, 0.125)), 0.005, 0.005)
    habit.profil(
        [OLIVE, GALON, OLIVE],
        [(0.49, 0.145, 0.116), (0.519, 0.106, 0.086), (0.526, 0.104, 0.082), (0.533, 0.089, 0.073)],
        24,
        origine=base,
    )
    habit.creer(m, "Buste")
    cou = Sculpture("Vertèbres cervicales", "Cou")
    cou.profil(
        NACRE,
        [
            (0.485, 0.051, 0.041),
            (0.515, 0.043, 0.039),
            (0.54, 0.048, 0.045),
            (0.559, 0.042, 0.04),
            (0.595, 0.052, 0.045),
        ],
        16,
        origine=base,
        poids=lambda i, p: melange("Colonne", "Cou", i * 0.4),
    )
    cou.creer(m, "Buste")
    cotes = Sculpture("Cage thoracique", "Colonne")
    for s in (-1, 1):
        for j, (rx, ry) in enumerate([(0.353, 0.239), (0.349, 0.230), (0.33, 0.216), (0.304, 0.197)]):
            lignes = []
            for i in range(21):
                t = -1.50 + (2.97 + s * (-1) ** j * 0.131) * i / 20
                f = 0.30 if i in (0, 20) else (0.82 if i in (1, 19) else 1)
                lignes.append(
                    [
                        base
                        + V(
                            (
                                s * (rx + 0.015 * cos(a)) * cos(t),
                                0.016 - (ry + 0.016 * cos(a)) * sin(t),
                                0.222 + 0.060 * j + 0.034 * cos(t) - 0.016 * sin(t) + 0.024 * f * sin(a),
                            )
                        )
                        for a in angles(8)
                    ]
                )
            cotes.anneaux(lignes, NACRE)
    # Colonne vertébrale en relief entre les extrémités des côtes.
    for i in range(7):
        cotes.boule(
            IVOIRE, base + V((0, 0.25 - 0.0016 * i * i, 0.211 + 0.039 * i)), (0.037, 0.022, 0.026), n=10, r=6
        )
    cotes.creer(m, "Buste")
    medailles = Sculpture("Croix de campagne", "Colonne")
    for x, z in [(0.102, 0.38), (0.167, 0.392)]:
        o = base + V((x, -0.215 + 0.38 * (x - 0.10), z))
        medailles.profil(ROUGE, [(-0.021, 0.014, 0.007), (0.023, 0.023, 0.009)], 10, origine=o)
        medailles.tige(OR, o + V((-0.022, 0, 0.022)), o + V((0.022, 0, 0.022)), 0.005, 0.005)
        o -= 0.037 * Z + 0.006 * Y
        medailles.tige(OR, o + 0.011 * Y, o - 0.005 * Y, 0.026, 0.025, 16)
        medailles.tige(BRONZE, o - 0.005 * Y, o - 0.009 * Y, 0.017, 0.016, 16)
        medailles.boule(OR, o - 0.009 * Y, (0.009, 0.004, 0.009), n=8, r=4)
    medailles.creer(m, "Buste")


def bras(m, cote, s):
    haut, pli, bas, main = [nom + cote for nom in ("Bras", "Coude", "AvantBras", "Main")]
    o = m.epaule + (s - 1) * m.epaule.x * X + m.decalage * Z
    a, b = m.bras
    ornement = Sculpture("Épaulette" + cote, "Colonne")
    base = o + 0.058 * Z - 0.028 * s * X
    ornement.profil(
        [SAPIN, OLIVE, GALON, OLIVE],
        [
            (-0.030, 0.075, 0.076),
            (-0.019, 0.096, 0.092),
            (0.004, 0.100, 0.094),
            (0.012, 0.098, 0.090),
            (0.025, 0.069, 0.061),
        ],
        20,
        origine=base,
    )
    for k in range(13):
        t = tau * k / 13
        d = V((cos(t), sin(t), 0))
        if abs(d.y) < 0.45:
            continue
        ornement.tige(OR, base + 0.084 * d - 0.014 * Z, base + 0.094 * d - 0.077 * Z, 0.008, 0.005, 7)
        ornement.boule(BRONZE, base + 0.094 * d - 0.077 * Z, (0.006, 0.006, 0.009), n=7, r=4)
    ornement.creer(m, "Buste")
    membre = Sculpture("Humérus, radius et cubitus" + cote, haut)

    def poids(i, p):
        d = (p.x - o.x) * s
        if d < 0.03:
            return melange("Colonne", haut, (d + 0.025) / 0.055)
        if d > a + b - 0.025:
            return melange(bas, main, (d - a - b + 0.025) / 0.047)
        return flexion(haut, pli, bas, d - a, 0.034)

    rep = rotation(90 * s, "Y")
    membre.profil(
        NACRE,
        [
            (d, r, r)
            for d, r in [
                (-0.031, 0.021),
                (-0.023, 0.037),
                (-0.006, 0.039),
                (0.012, 0.036),
                (0.037, 0.026),
                (0.082, 0.019),
                (a - 0.073, 0.016),
                (a - 0.035, 0.018),
                (a - 0.020, 0.024),
                (a - 0.009, 0.027),
                (a, 0.026),
                (a + 0.009, 0.024),
                (a + 0.018, 0.016),
            ]
        ],
        14,
        rep,
        o,
        poids,
    )
    for signe in (-1, 1):
        lignes = []
        for d, r, ecart in [
            (-0.016, 0.009, 0.006),
            (-0.008, 0.013, 0.008),
            (0, 0.014, 0.010),
            (0.009, 0.013, 0.011),
            (0.022, 0.011, 0.012),
            (0.053, 0.009, 0.016),
            (0.119, 0.008, 0.018),
            (b - 0.034, 0.009, 0.013),
            (b - 0.017, 0.011, 0.012),
            (b - 0.008, 0.013, 0.011),
            (b, 0.011, 0.010),
        ]:
            lignes.append(
                [
                    o
                    + s * (a + d) * X
                    + Y * (r * cos(t) + signe * ecart)
                    + Z * (r * sin(t) + signe * ecart * 0.48)
                    for t in angles(10)
                ]
            )
        membre.anneaux(lignes, IVOIRE, poids)
    membre.creer(m, "Bras")
    poignet = o + (a + b) * s * X
    paume = Sculpture("Carpe et phalanges" + cote, main)
    paume.boule(NACRE, poignet + 0.019 * s * X + 0.006 * Y, (0.036, 0.022, 0.036), n=14, r=8)
    for i in range(4):
        base = poignet + V((s * (0.036 - 0.001 * i), 0.017, 0.026 - 0.017 * i))
        chemin = [
            base - 0.009 * s * X - 0.012 * Y,
            base,
            base + s * 0.023 * X + 0.008 * Y,
            base + s * 0.050 * X - 0.012 * Y,
            base + s * 0.045 * X - 0.039 * Y,
        ]
        for u, v in pairwise(chemin):
            paume.tige(IVOIRE, u, v, 0.008, 0.007, 7)
            paume.boule(NACRE, v, (0.009, 0.009, 0.008), n=7, r=4)
    paume.tige(NACRE, poignet + 0.026 * Z, poignet + V((s * 0.024, -0.027, 0.031)), 0.012, 0.011)
    paume.boule(IVOIRE, poignet + V((s * 0.032, -0.026, 0.028)), (0.018, 0.011, 0.012), n=10, r=6)
    paume.creer(m, "Bras")
    if s < 0:
        gourde = Sculpture("Gourde du poignet", bas)
        centre = poignet - 0.051 * s * X
        gourde.tige(CUIR, centre - 0.013 * X, centre + 0.013 * X, 0.026, 0.026, 14)
        gourde.boule("849570", centre - 0.039 * Z, (0.028, 0.021, 0.035), n=12, r=8)
        gourde.tige(OR, centre - 0.025 * Z, centre - 0.008 * Z, 0.013, 0.011)
        gourde.creer(m, "Bras")


def jambes(m, cote, s):
    haut, pli, bas, pied = [nom + cote for nom in ("Cuisse", "Genou", "Tibia", "Pied")]
    o = m.hanche + (s - 1) * m.hanche.x * X + m.decalage * Z
    a, b = m.jambes
    membre = Sculpture("Fémur, genou et tibia" + cote, haut)

    def poids(i, p):
        d = o.z - p.z
        if d < 0.06:
            return melange("Bassin", haut, (d + 0.03) / 0.09)
        if d > a + b - 0.035:
            return melange(bas, pied, (d - a - b + 0.035) / 0.057)
        return flexion(haut, pli, bas, d - a, 0.045)

    membre.profil(
        NACRE,
        [
            (-d, r, r)
            for d, r in [
                (-0.028, 0.033),
                (0.008, 0.04),
                (0.031, 0.035),
                (0.064, 0.029),
                (0.154, 0.022),
                (a - 0.060, 0.024),
                (a - 0.031, 0.029),
                (a - 0.016, 0.034),
                (a, 0.034),
                (a + 0.018, 0.033),
                (a + 0.036, 0.026),
                (a + 0.069, 0.019),
                (a + 0.155, 0.014),
                (a + b - 0.035, 0.016),
                (a + b - 0.015, 0.022),
                (a + b, 0.021),
            ]
        ],
        14,
        origine=o,
        poids=poids,
    )
    membre.profil(
        [OLIVE, OLIVE, SAPIN, GALON, OLIVE],
        [
            (0.019, 0.090, 0.086),
            (-0.04, 0.094, 0.084),
            (-0.102, 0.082, 0.077),
            (-0.120, 0.08, 0.075),
            (-0.129, 0.079, 0.075),
            (-0.136, 0.069, 0.068),
        ],
        18,
        origine=o,
        poids=poids,
    )
    membre.creer(m, "Jambes")
    rotule = Sculpture("Rotule" + cote, pli)
    rotule.boule(IVOIRE, o - a * Z - 0.025 * Y, (0.029, 0.018, 0.032), n=12, r=6)
    rotule.creer(m, "Jambes")
    tarse = Sculpture("Tarse et orteils" + cote, pied)
    o -= (a + b) * Z
    tarse.boule(NACRE, o - 0.018 * Z, (0.041, 0.051, 0.036 / cos(pi / 8)), n=14, r=8)
    for i in range(4):
        base = o + V((s * (i - 1.5) * 0.022, -0.038, -0.023))
        bout = base + V((s * (i - 1.5) * 0.008, -0.064 + 0.005 * i, -0.015))
        tarse.tige(IVOIRE, base, bout, 0.011, 0.009, 8)
        tarse.boule(NACRE, bout - 0.013 * Y, (0.014, 0.023, 0.016 / cos(pi / 6)), n=10, r=6)
    tarse.creer(m, "Jambes")


if __name__ == "__main__":
    m = Modele(
        "margeniol",
        position=(0.39, 0.205),
        epaule=(0.31, -0.014, 0.444),
        bras=(0.234, 0.226),
        hanche=(0.136, -0.030, 0.085),
        jambes=(0.27, 0.257),
        cheville=(0.256, -0.533, 0.081),
        hauteur_pied=0.054,
        tete=(0, 0, 0.552),
        hauteur_tete=0.40,
    )
    m.portrait("pilote.glb")
    m.mat.node_tree.nodes.get("Principled BSDF").inputs["Roughness"].default_value = 0.58
    uniforme(m)
    for cote, s in COTES:
        bras(m, cote, s)
        jambes(m, cote, s)
    m.enregistrer(
        lambda t: m.conduite(t, 9, 16, (0.15, 0.027, 0.014), (0.95, -0.70, -0.34), 1.2, -73),
        lambda t: m.marche(t, 0.149, 0.095, 0.050, 0.095, 0.018, 0.40, 69),
    )
