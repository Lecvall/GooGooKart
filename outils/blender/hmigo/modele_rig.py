"""Transcription de la sculpture procédurale de Hmigo en T-pose."""

import sys
from math import cos, sin
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import poses_rig as p
from base_rig import (
    Piece,
    V,
    X,
    Y,
    Z,
    angles,
    bras,
    buste,
    creer,
    finir,
    jambe,
    origine_main,
    rotation,
    tronc,
)

COULEURS = {
    "Noir": "16151a",
    "Peau": "f3bd98",
    "Blanc": "ffffff",
    "Vert": "5fae2f",
    "Vert clair": "86c440",
    "Jaune": "f7c52b",
    "Crème": "f3e58a",
    "Orange": "ee8526",
    "Brun": "b8551f",
    "Sourire": "5a2320",
    "Semelle": "66341e",
    "Truffe": "151419",
    "Liseré": "d9732f",
    "Or": "e6a51a",
}


def visage(rig, groupe):
    # Le port de tête fait partie de la géométrie au repos, même quand
    # KartRig impose le regard. Le cou reste vertical sous le menton.
    penche = rotation(9, "Y")
    base = p.TETE * Z

    def point(x, y, z):
        return base + penche @ V((x, y, z))

    tete = Piece("Crâne et joues", "Tete")
    tete.boule("Noir", point(0, 0.03, 0.3), (0.205, 0.2, 0.215), penche, 28, 16)
    tete.boule("Peau", point(0, -0.12, 0.2), (0.15, 0.12, 0.105), penche, 24, 14)
    for cote, s in p.COTES:
        oreille = Piece("Oreille" + cote, "Tete")
        oreille.boule(
            "Noir",
            point(s * 0.235, 0.04, 0.555),
            (0.145, 0.046, 0.15),
            penche @ rotation(s * 6, "Z"),
            28,
            14,
        )
        finir(oreille, rig, groupe)
        tete.boule("Peau", point(s * 0.073, -0.1, 0.36), (0.095, 0.1, 0.125), penche, 20, 12)
        tete.boule("Peau", point(s * 0.09, -0.1, 0.2), (0.105, 0.11, 0.085), penche, 20, 12)
        oeil = Piece("Œil" + cote, "Tete")
        oeil.boule("Blanc", point(s * 0.05, -0.178, 0.355), (0.038, 0.035, 0.078), penche, 20, 12)
        oeil.boule("Noir", point(s * 0.045, -0.207, 0.336), (0.018, 0.014, 0.038), penche)
        oeil.boule("Blanc", point(s * 0.045 - 0.004, -0.219, 0.35), (0.004, 0.003, 0.006), penche, 8, 6)
        oeil.tube(
            "Noir",
            [
                point(s * x, y, z)
                for x, y, z in [
                    (0.025, -0.167, 0.451),
                    (0.035, -0.164, 0.464),
                    (0.055, -0.155, 0.476),
                    (0.08, -0.149, 0.475),
                    (0.10, -0.153, 0.462),
                    (0.112, -0.154, 0.45),
                ]
            ],
            [0.002, 0.006, 0.007, 0.007, 0.006, 0.002],
            8,
            guide=Y,
        )
        finir(oeil, rig, groupe)
    finir(tete, rig, groupe)
    museau = Piece("Museau et truffe", "Tete")
    museau.boule("Peau", point(0, -0.25, 0.235), (0.08, 0.12, 0.068), penche, 24, 12)
    museau.boule("Truffe", point(0, -0.375, 0.262), (0.06, 0.048, 0.047), penche, 24, 12)
    museau.boule("Blanc", point(-0.02, -0.416, 0.285), (0.014, 0.008, 0.009), penche, 12, 8)
    # Poser le sourire sur l'enveloppe des joues, pointes amincies.
    ligne = []
    for i in range(25):
        x = -0.136 + 0.262 * i / 24
        z = 0.15 + 2.18 * x * x - 0.084 * x
        y = max(
            0.12 + 0.12 * max(0, 1 - (x / 0.15) ** 2 - ((z - 0.2) / 0.105) ** 2) ** 0.5,
            0.1 + 0.11 * max(0, 1 - ((abs(x) - 0.09) / 0.105) ** 2 - ((z - 0.2) / 0.085) ** 2) ** 0.5,
        )
        ligne.append(point(x, -y - 0.002, z))
    museau.tube("Sourire", ligne, [0.002 + 0.006 * sin(i * 3.14159 / 24) for i in range(25)], 8, guide=Y)
    finir(museau, rig, groupe)


def pull(rig, groupe):
    tronc(rig, groupe, "Orange", "Noir", 0.045, 0.154)
    buste(
        rig,
        groupe,
        ["Vert clair"] * 3 + ["Vert"] * 2 + ["Crème", "Vert", "Vert", "Vert", "Vert", "Vert"],
        [
            (-0.03, 0.203, 0.17),
            (-0.025, 0.214, 0.18),
            (0.028, 0.21, 0.176),
            (0.033, 0.198, 0.17),
            (0.038, 0.195, 0.168),
            (0.137, 0.183, 0.16),
            (0.207, 0.172, 0.153),
            (0.264, 0.158, 0.147),
            (0.284, 0.155, 0.14),
            (0.32, 0.14, 0.12),
            (0.346, 0.107, 0.095),
            (0.355, 0.068, 0.066),
        ],
    )
    noeud = Piece("Nœud papillon", "Colonne")
    o = V((0, -0.144, p.BASSIN + 0.329))
    for _, s in p.COTES:
        noeud.profil(
            ["Or", "Jaune", "Jaune", "Jaune", "Jaune", "Or"],
            [
                (0.003, 0.018, 0.012),
                (0.021, 0.031, 0.018),
                (0.097, 0.066, 0.029),
                (0.121, 0.075, 0.034),
                (0.139, 0.072, 0.032),
                (0.147, 0.061, 0.027),
                (0.148, 0.049, 0.022),
            ],
            18,
            rotation(s * 88, "Y"),
            o,
        )
    noeud.boule("Jaune", o - Y * 0.02, (0.036, 0.032, 0.04))
    finir(noeud, rig, groupe)


def manche(rig, groupe, cote, s):
    e, c, m = p.EPAULE, p.COUDE, p.POIGNET
    bras(
        rig,
        groupe,
        cote,
        s,
        [
            (e - 0.057, 0.03),
            (e - 0.034, 0.055),
            (e, 0.064),
            (e + 0.038, 0.064),
            (e + 0.096, 0.064),
            (e + 0.10, 0.067),
            (e + 0.166, 0.066),
            (e + 0.17, 0.061),
            (c - 0.033, 0.061),
            (c - 0.016, 0.06),
            (c, 0.06),
            (c + 0.016, 0.06),
            (c + 0.034, 0.06),
            (c + 0.067, 0.06),
            (m - 0.089, 0.056),
            (m - 0.082, 0.068),
            (m - 0.051, 0.068),
            (m - 0.046, 0.064),
            (m - 0.046, 0.03),
            (m - 0.014, 0.03),
            (m, 0.031),
            (m + 0.015, 0.03),
        ],
        ["Vert"] * 4 + ["Crème"] * 3 + ["Vert"] * 7 + ["Vert clair"] * 4 + ["Noir"] * 3,
    )
    main = Piece("Main" + cote, "Main" + cote)
    o = origine_main(s)
    main.profil(
        "Blanc",
        [
            (-0.012, 0.041, 0.041),
            (-0.004, 0.052, 0.052),
            (0.011, 0.053, 0.053),
            (0.019, 0.047, 0.047),
            (0.02, 0.034, 0.034),
        ],
        16,
        rotation(s * 90, "Y"),
        o,
    )
    main.boule("Blanc", o + s * 0.054 * X, (0.063, 0.061, 0.064), n=20)
    for i in range(3):
        main.boule(
            "Blanc",
            o + V((s * 0.099, -0.023, 0.036 - 0.037 * i)),
            (0.033, 0.041, 0.024),
            rotation(-s * 10, "Z"),
            14,
            8,
        )
    main.boule(
        "Blanc", o + V((s * 0.046, -0.053, 0.046)), (0.04, 0.029, 0.03), rotation(-s * 18, "Z"), 14, 8
    )
    finir(main, rig, groupe)


def soulier(rig, groupe, cote, s):
    jambe(rig, groupe, cote, s, ["Liseré", "Orange"] + ["Orange"] * 15, 1.05)
    pied = Piece("Soulier" + cote, "Pied" + cote)
    o = X * (s * 0.105)
    pied.profil(
        ["Semelle"] * 3 + ["Liseré"] + ["Brun"] * 9,
        [
            (0, 0.071, 0.122, -0.056),
            (0.005, 0.084, 0.137, -0.056),
            (0.014, 0.088, 0.14, -0.056),
            (0.024, 0.088, 0.141, -0.056),
            (0.03, 0.089, 0.142, -0.056),
            (0.049, 0.091, 0.143, -0.056),
            (0.076, 0.092, 0.14, -0.056),
            (0.096, 0.089, 0.135, -0.056),
            (0.113, 0.084, 0.121, -0.055),
            (0.126, 0.077, 0.106, -0.047),
            (0.135, 0.073, 0.088, -0.03),
            (0.144, 0.07, 0.07, -0.005),
            (0.153, 0.07, 0.068, 0),
            (0.157, 0.061, 0.059, 0),
        ],
        24,
        origine=o,
    )
    pied.tube(
        "Liseré", [o + V((0.069 * cos(a), 0.068 * sin(a), 0.15)) for a in angles(24)], [0.008] * 24, 8, True
    )
    finir(pied, rig, groupe)


def construire(rig, tete, torse, manches, jambes):
    visage(rig, tete)
    pull(rig, torse)
    for cote, s in p.COTES:
        manche(rig, manches, cote, s)
        soulier(rig, jambes, cote, s)


if __name__ == "__main__":
    creer("Hmigo", COULEURS, construire, ["Truffe"])
