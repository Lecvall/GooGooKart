"""Source initiale de Vinaigre Balzamik, tortue en T-pose."""

import sys
from math import cos, pi, sin, sqrt
from pathlib import Path

import bpy
from mathutils import Vector as V

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "margeniol"))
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

PEAU = "79db4d"
CREME, JAUNE, OMBRE = "f1e7c2", "fae68c", "d4ad50"
OCRE, CUIR, SEMELLE = "e9ad49", "bc772f", "f6db87"


def laine(m):
    # Le GLB de portrait a les UV et le relief. Rétablir aussi le duvet diffus du .tres.
    mat = bpy.data.materials["Peau lainée"]
    nodes, liens = mat.node_tree.nodes, mat.node_tree.links
    bs = nodes.get("Principled BSDF")
    nodes.get("Normal Map").inputs["Strength"].default_value = 0.48
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(str(m.actifs / "duvet.png"))
    tex.image.pack()
    tex.location = (-810, 540)
    mel = nodes.new("ShaderNodeMixRGB")
    mel.blend_type = "MULTIPLY"
    mel.location = (-400, 530)
    mel.inputs[0].default_value = 1
    liens.new(tex.outputs["Color"], mel.inputs[1])
    liens.new(nodes.get("Attribute").outputs["Color"], mel.inputs[2])
    liens.new(mel.outputs["Color"], bs.inputs["Base Color"])


def carapace(m):
    coque = Sculpture("Dossière et bourrelet ivoire", "Colonne")
    base = m.decalage * Z
    o = base + 0.27 * Z + 0.132 * Y
    # Bande périphérique débordante et calotte émeraude.
    r = rotation(-90)
    coque.profil(
        ["d1be90", CREME, CREME, CREME, "decda7", CREME],
        [
            (-0.108, 0.211, 0.247),
            (-0.090, 0.278, 0.308),
            (-0.065, 0.295, 0.338),
            (-0.031, 0.306, 0.342),
            (0.014, 0.307, 0.342),
            (0.053, 0.293, 0.329),
            (0.060, 0.284, 0.312),
        ],
        40,
        r,
        o,
    )
    centre = o + 0.028 * Y
    coque.boule("388b3e", centre, (0.290, 0.197, 0.327), n=44, r=24)
    coque.creer(m, "Buste")
    # Sept écussons convexes et douze plaques marginales. Les sillons sont géométriques.
    plaques = Sculpture("Écailles de la carapace", "Colonne")

    def point(x, z, h):
        return centre + V((0.290 * x, 0.197 * sqrt(max(0.001, 1 - x * x - z * z)) + h, 0.327 * z))

    def ecaille(sommets, x, z, couleur):
        contour = []
        for a, b in zip(sommets, sommets[1:] + sommets[:1]):
            contour.extend(
                [(a[0] * t + b[0] * (1 - t), a[1] * t + b[1] * (1 - t)) for t in (0.93, 0.50, 0.07)]
            )
        lignes = [
            [point(x + (u - x) * k, z + (v - z) * k, h) for u, v in contour]
            for k, h in [
                (1, -0.005),
                (0.99, 0.005),
                (0.94, 0.010),
                (0.76, 0.015),
                (0.48, 0.019),
                (0.16, 0.021),
            ]
        ]
        plaques.anneaux(lignes, ["398636", "409c39", couleur, couleur, couleur])

    for i, angle in enumerate([0] + angles(6)):
        x, z = (0, 0) if not i else (0.54 * cos(angle), 0.54 * sin(angle))
        sommets = [(x + 0.305 * cos(a + pi / 6), z + 0.305 * sin(a + pi / 6)) for a in angles(6)]
        ecaille(sommets, x, z, "51b442" if i % 2 else "56b946")
    for a in angles(12):
        # Contour intérieur en dents de scie le long des six grands écussons.
        b = a + pi / 6
        u, v = (0.815, 0.638) if round(a * 6 / pi) % 2 == 0 else (0.638, 0.815)
        sommets = [
            (u * cos(a), u * sin(a)),
            (0.976 * cos(a), 0.976 * sin(a)),
            (0.976 * cos(b), 0.976 * sin(b)),
            (v * cos(b), v * sin(b)),
        ]
        ecaille(sommets, 0.84 * cos(a + pi / 12), 0.84 * sin(a + pi / 12), "48a53d")
    plaques.creer(m, "Buste")


def plastron(m):
    base = m.decalage * Z
    corps = Sculpture("Peau et plastron", "Colonne")

    def poids(i, p):
        return melange("Bassin", "Colonne", (p.z - m.decalage - 0.04) / 0.172)

    corps.profil(
        PEAU,
        [
            (0.225 + 0.285 * sin(a), 0.264 * cos(a), 0.21 * cos(a))
            for a in [pi * (i / 24 - 0.5) for i in range(1, 24)]
        ],
        28,
        origine=base,
        poids=poids,
    )
    sections = []
    couleurs = []
    # Les plaques ventrales suivent un seul volume, y compris au fond de la rainure.
    for z in [
        -0.042,
        -0.030,
        0.003,
        0.045,
        0.086,
        0.117,
        0.127,
        0.133,
        0.139,
        0.149,
        0.185,
        0.225,
        0.254,
        0.274,
        0.281,
        0.287,
        0.293,
        0.301,
        0.332,
        0.368,
        0.401,
        0.435,
        0.462,
        0.488,
        0.509,
    ]:
        k = sqrt(1 - ((z - 0.233) / 0.282) ** 2)
        pli = z in (0.133, 0.287)
        sections.append((z, k * (0.246 if pli else 0.257), k * (0.186 if pli else 0.197)))
        couleurs.append(OMBRE if z in (0.127, 0.133, 0.281, 0.287) else JAUNE)
    corps.profil(couleurs[:-1], sections, 32, origine=base - 0.083 * Y, poids=poids)
    corps.creer(m, "Buste")
    cou = Sculpture("Encolure", "Cou")
    cou.profil(
        [OMBRE, JAUNE, CREME, CREME, PEAU, PEAU],
        [
            (0.366, 0.152, 0.135),
            (0.396, 0.177, 0.152),
            (0.42, 0.184, 0.16),
            (0.44, 0.181, 0.159),
            (0.446, 0.163, 0.149),
            (0.468, 0.145, 0.143),
            (0.512, 0.133, 0.134),
        ],
        28,
        origine=base - 0.09 * Y,
        poids=lambda i, p: melange("Colonne", "Cou", i / 6),
    )
    cou.creer(m, "Buste")


def bras(m, cote, s):
    haut, pli, bas, main = [nom + cote for nom in ("Bras", "Coude", "AvantBras", "Main")]
    o = m.epaule + (s - 1) * m.epaule.x * X + m.decalage * Z
    a, b = m.bras

    def poids(i, p):
        d = (p.x - o.x) * s
        if d < 0.047:
            return melange("Colonne", haut, (d + 0.052) / 0.099)
        if d > a + b - 0.038:
            return melange(bas, main, (d - a - b + 0.038) / 0.067)
        return flexion(haut, pli, bas, d - a, 0.080)

    membre = Sculpture("Patte antérieure" + cote, haut)
    membre.profil(
        PEAU,
        [
            (d, r, r * 0.99)
            for d, r in [
                (-0.064, 0.042),
                (-0.041, 0.067),
                (-0.017, 0.082),
                (0.006, 0.086),
                (0.035, 0.087),
                (0.060, 0.086),
                (0.091, 0.081),
                (a - 0.073, 0.077),
                (a - 0.045, 0.074),
                (a - 0.021, 0.071),
                (a, 0.070),
                (a + 0.021, 0.071),
                (a + 0.045, 0.074),
                (a + 0.072, 0.075),
                (a + 0.105, 0.07),
                (a + b - 0.035, 0.06),
                (a + b - 0.018, 0.056),
                (a + b, 0.054),
                (a + b + 0.021, 0.049),
            ]
        ],
        18,
        rotation(s * 90, "Y"),
        o,
        poids,
    )
    membre.creer(m, "Bras")
    paume = Sculpture("Main à trois doigts" + cote, main)
    o += s * (a + b) * X
    paume.boule(PEAU, o + 0.025 * s * X, (0.063, 0.050, 0.057), n=18, r=10)
    for i in range(3):
        base = o + V((s * (0.069 - 0.005 * i), -0.006, 0.029 - 0.028 * i))
        paume.boule(PEAU, base, (0.030, 0.036, 0.022), rotation(-s * 19, "Z"), 12, 8)
        paume.boule(PEAU, base - 0.027 * Y, (0.019, 0.021, 0.017), n=10, r=6)
    paume.boule(PEAU, o + V((s * 0.031, -0.040, 0.033)), (0.031, 0.024, 0.021), rotation(s * 13, "Y"), 14, 8)
    paume.creer(m, "Bras")


def jambes(m, cote, s):
    haut, pli, bas, pied = [nom + cote for nom in ("Cuisse", "Genou", "Tibia", "Pied")]
    o = m.hanche + (s - 1) * m.hanche.x * X + m.decalage * Z
    a, b = m.jambes

    def poids(i, p):
        d = o.z - p.z
        if d < 0.064:
            return melange("Bassin", haut, (d + 0.041) / 0.105)
        if d > a + b - 0.061:
            return melange(bas, pied, (d - a - b + 0.061) / 0.083)
        return flexion(haut, pli, bas, d - a, 0.092)

    membre = Sculpture("Patte postérieure" + cote, haut)
    membre.profil(
        PEAU,
        [
            (-d, r, r * 1.04)
            for d, r in [
                (-0.043, 0.061),
                (-0.018, 0.083),
                (0.009, 0.093),
                (0.034, 0.096),
                (0.071, 0.098),
                (0.126, 0.095),
                (a - 0.086, 0.085),
                (a - 0.052, 0.081),
                (a - 0.024, 0.078),
                (a, 0.076),
                (a + 0.024, 0.075),
                (a + 0.052, 0.074),
                (a + 0.087, 0.073),
                (a + 0.123, 0.071),
                (a + b - 0.055, 0.063),
                (a + b - 0.028, 0.062),
                (a + b, 0.056),
            ]
        ],
        18,
        origine=o,
        poids=poids,
    )
    membre.creer(m, "Jambes")
    boot = Sculpture("Bottine à semelle miel" + cote, pied)
    o -= (a + b) * Z
    boot.profil(
        [CUIR, SEMELLE, SEMELLE, SEMELLE, CUIR, OCRE, OCRE, OCRE, OCRE, OCRE, OCRE],
        [
            (-0.080, 0.073, 0.105, -0.039),
            (-0.076, 0.084, 0.114, -0.039),
            (-0.070, 0.089, 0.119, -0.039),
            (-0.051, 0.089, 0.119, -0.039),
            (-0.046, 0.087, 0.118, -0.039),
            (-0.040, 0.087, 0.118, -0.039),
            (-0.012, 0.086, 0.117, -0.039),
            (0.016, 0.083, 0.113, -0.035),
            (0.037, 0.081, 0.099, -0.028),
            (0.050, 0.076, 0.085, -0.012),
            (0.065, 0.073, 0.075),
            (0.076, 0.070, 0.069),
        ],
        22,
        origine=o,
    )
    boot.profil(
        [CUIR, OCRE, SEMELLE, CUIR],
        [
            (0.048, 0.073, 0.076),
            (0.056, 0.079, 0.081),
            (0.079, 0.079, 0.081),
            (0.085, 0.075, 0.076),
            (0.085, 0.064, 0.067),
        ],
        20,
        origine=o,
    )
    for p in boot.points:
        p.x = o.x + 0.94 * (p.x - o.x)
    boot.creer(m, "Jambes")


if __name__ == "__main__":
    m = Modele(
        "vinaigre",
        position=(0.39, 0.236),
        epaule=(0.218, -0.087, 0.335),
        bras=(0.193, 0.174),
        hanche=(0.116, -0.101, 0.075),
        jambes=(0.243, 0.227),
        cheville=(0.269, -0.536, 0.155),
        hauteur_pied=0.080,
        tete=(0, -0.071, 0.473),
        hauteur_tete=0.455,
    )
    m.portrait("visage.glb", 1.13)
    laine(m)
    carapace(m)
    plastron(m)
    for cote, s in COTES:
        bras(m, cote, s)
        jambes(m, cote, s)
    m.enregistrer(
        lambda t: m.conduite(t, 7.5, 13, (0.144, 0.011, 0.069), (1, -0.34, 0.23), 5.0, -72),
        lambda t: m.marche(t, 0.112, 0.060, 0.093, 0.13, 0.033, 0.29, 63),
    )
