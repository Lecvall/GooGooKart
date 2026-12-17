"""Carbo-man. Tête de la glissade, corps pondéré reconstruit en T-pose."""

import sys
from math import cos, sin, tau
from pathlib import Path
from random import Random

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "hmigo"))
import poses_rig as p
from base_rig import (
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
    rotation,
    tronc,
)

COULEURS = {
    "Sauce": "e9d59e",
    "Crème": "fff0c2",
    "Œuf": "d9bd80",
    "Spaghetti": "eac56c",
    "Peau": "edb99b",
    "Nez": "e4a383",
    "Narine": "cc7349",
    "Dent": "fff4d9",
    "Poivre": "322c26",
    "Cheveux": "372925",
    "Sourcil": "462623",
    "Iris": "663b26",
    "Éclat": "fffaf1",
    "Couenne": "a45933",
    "Lard grillé": "d88955",
    "Lardon": "e78882",
    "Gras": "f6cbaa",
    "Caramel": "b6834e",
}


def tete(rig, groupe):
    # Le GLB de référence du pouvoir encode les couleurs en sRGB dans COLOR_0.
    # Convertir en aplats éditables et séparer les éléments par matière.
    source = RACINE / "goo-goo-kart/assets/pilotes/carbo/tete.glb"
    bpy.ops.import_scene.gltf(filepath=str(source))
    modele = bpy.context.object
    mesh = modele.data
    teintes = mesh.color_attributes[0]
    palette = {nom: V([v / 255 for v in bytes.fromhex(rgb)]) for nom, rgb in COULEURS.items()}
    ensembles = {}
    for face in mesh.polygons:
        rgb = sum((V(teintes.data[i].color[:3]) for i in face.loop_indices), V()) / len(face.vertices)
        mat = min(palette, key=lambda cle: (palette[cle] - rgb).length_squared)
        if face.material_index:
            mat = "Sauce" if rgb.z < 0.67 else "Crème"
        nom = "Visage"
        if mat in (
            "Crème",
            "Sauce",
            "Œuf",
            "Spaghetti",
            "Poivre",
            "Lardon",
            "Couenne",
            "Gras",
            "Lard grillé",
            "Caramel",
        ):
            nom = "Nappe et garniture"
        elif mat in ("Cheveux", "Sourcil", "Iris", "Éclat", "Dent"):
            nom = "Cheveux et expression"
        piece, indices = ensembles.setdefault(nom, (Piece(nom, "Tete"), {}))
        f = []
        for i in face.vertices:
            if i not in indices:
                indices[i] = len(piece.points)
                x, y, z = mesh.vertices[i].co
                piece.points.append(V((-x, -y, p.TETE + z)))
                piece.poids.append({"Tete": 1})
            f.append(indices[i])
        piece.faces.append(f)
        piece.teintes.append(mat)
    bpy.data.objects.remove(modele, do_unlink=True)
    for piece, _ in ensembles.values():
        finir(piece, rig, groupe)


def garnir(piece, o, n, taille, hasard):
    """Petit dé de guanciale biseauté ou éclat de poivre."""
    n = n.normalized()
    u = n.orthogonal().normalized()
    a = hasard.uniform(0, tau)
    u = u * cos(a) + n.cross(u) * sin(a)
    v = n.cross(u)
    if taille < 0.01:
        contour = [(-1, -0.3), (0.77, -0.7), (0.64, 0.63), (-0.58, 0.65)]
        niveaux = [(1, -0.3), (0.72, 0.58)]
        mat = "Poivre"
    else:
        contour = [(-1, -0.61), (0.78, -0.61), (1, -0.36), (1, 0.61), (-0.79, 0.61), (-1, 0.36)]
        niveaux = [(0.95, -0.22), (1, 0.22), (0.94, 0.33), (0.92, 0.44), (0.79, 0.65)]
        mat = ["Couenne", "Lard grillé", "Gras", "Lardon"]
    piece.anneaux(
        [[o + taille * (r * (x * u + y * v) + h * n) for x, y in contour] for r, h in niveaux], mat
    )


def torse(rig, groupe):
    tronc(rig, groupe, "Œuf", "Peau", 0.079, 0.039)
    sections = [
        (-0.036, 0.166, 0.14),
        (-0.016, 0.185, 0.153),
        (0.035, 0.191, 0.155),
        (0.112, 0.197, 0.15),
        (0.179, 0.201, 0.147),
        (0.223, 0.206, 0.143),
        (0.266, 0.213, 0.134),
        (0.286, 0.194, 0.126),
        (0.318, 0.152, 0.106),
        (0.341, 0.106, 0.083),
        (0.355, 0.076, 0.064),
    ]
    buste(
        rig,
        groupe,
        ["Œuf", "Œuf", "Sauce", "Sauce", "Sauce", "Crème", "Crème", "Crème", "Crème", "Crème"],
        sections,
    )
    decor = Piece("Spaghetti et filets de sauce", "Colonne")
    o = Z * p.BASSIN
    for cote in (-1, 1):
        for x, h in [(-0.10, 0.094), (-0.046, 0.043), (0.074, 0.131), (0.134, 0.065)]:
            if cote < 0:
                x = -x
            y = cote * 0.145 * (1 - (x / 0.206) ** 2) ** 0.5
            z = 0.262
            decor.tube(
                "Crème",
                [
                    o + V((x + dx, y * c, z - d))
                    for dx, c, d in [
                        (0, 0.79, -0.025),
                        (0, 0.93, 0),
                        (0.005, 0.98, 0.44 * h),
                        (0.003, 1.015, h - 0.013),
                        (0, 1.02, h),
                        (0, 1.01, h + 0.012),
                    ]
                ],
                [0.015, 0.026, 0.014, 0.016, 0.018, 0.006],
                10,
                guide=X,
            )
    for dx in (0, 0.019):
        decor.tube(
            "Spaghetti",
            [
                o + V((x + dx, y, z))
                for x, y, z in [
                    (0.129, 0.103, 0.257),
                    (0.135, 0.076, 0.31),
                    (0.143, 0.036, 0.331),
                    (0.141, -0.015, 0.338),
                    (0.138, -0.062, 0.319),
                    (0.137, -0.096, 0.284),
                    (0.13, -0.116, 0.245),
                    (0.117, -0.129, 0.217),
                    (0.103, -0.136, 0.206),
                ]
            ],
            [0.004, 0.007, 0.008, 0.008, 0.008, 0.008, 0.008, 0.007, 0.004],
            8,
            guide=X,
        )
    finir(decor, rig, groupe)
    des = Piece("Poivre et guanciale", "Colonne")
    rng = Random(299)
    for k in range(89):
        i = rng.randint(4, 8)
        h, rx, ry = sections[i]
        h2, x2, y2 = sections[i + 1]
        a = rng.uniform(0, tau)
        t = rng.random()
        centre = o + V(((rx + (x2 - rx) * t) * cos(a), (ry + (y2 - ry) * t) * sin(a), h + (h2 - h) * t))
        n = V((cos(a), sin(a), ((rx - x2) + (ry - y2)) * 0.5 / (h2 - h))).normalized()
        garnir(des, centre, n, rng.uniform(0.003, 0.007) if k < 69 else rng.uniform(0.023, 0.036), rng)
    finir(des, rig, groupe, True)


def membre(rig, groupe, cote, s):
    e, c, m = p.EPAULE, p.COUDE, p.POIGNET
    bras(
        rig,
        groupe,
        cote,
        s,
        [
            (e - 0.055, 0.042),
            (e - 0.031, 0.066),
            (e, 0.078),
            (e + 0.038, 0.079),
            (e + 0.071, 0.071),
            (c - 0.056, 0.064),
            (c - 0.032, 0.058),
            (c - 0.015, 0.055),
            (c, 0.054),
            (c + 0.015, 0.055),
            (c + 0.032, 0.058),
            (c + 0.056, 0.058),
            (c + 0.064, 0.054),
            (m - 0.065, 0.048),
            (m - 0.03, 0.041),
            (m, 0.038),
            (m + 0.021, 0.036),
        ],
        ["Crème"] * 4 + ["Sauce"] * 7 + ["Crème"] + ["Peau"] * 4,
    )
    des = Piece("Épaule garnie" + cote, "Bras" + cote)
    rng = Random(354 + s)
    for i in range(10):
        a = (i % 5) * tau / 5 + rng.uniform(-0.3, 0.3)
        n = V((0, sin(a), cos(a)))
        point = V((s * (e + 0.027 + 0.052 * (i // 5)), 0, p.BASSIN + p.HAUT)) + n * (
            0.077 - 0.011 * (i // 5)
        )
        garnir(des, point, n, 0.026 if i < 5 else 0.006, rng)
    finir(des, rig, groupe, True)
    main = Piece("Main" + cote, "Main" + cote)
    o = origine_main(s)
    main.boule("Peau", o + X * (0.045 * s), (0.055, 0.042, 0.048))
    for i in range(4):
        main.boule(
            "Peau",
            o + V((s * (0.083 - 0.003 * i), -0.019, 0.034 - 0.023 * i)),
            (0.024, 0.033, 0.014),
            rotation(-s * 19, "Z"),
            12,
            8,
        )
    main.boule(
        "Peau", o + V((s * 0.038, -0.038, 0.036)), (0.032, 0.019, 0.02), rotation(-s * 26, "Z"), 12, 8
    )
    finir(main, rig, groupe)


def pied(rig, groupe, cote, s):
    jambe(rig, groupe, cote, s, ["Crème", "Crème"] + ["Œuf"] * 8 + ["Sauce"] * 7, 0.92)
    pied = Piece("Chausson glacé" + cote, "Pied" + cote)
    o = X * (s * 0.105)
    pied.profil(
        ["Caramel", "Caramel", "Œuf", "Sauce", "Crème", "Crème", "Crème", "Crème", "Crème"],
        [
            (0, 0.069, 0.113, -0.054),
            (0.006, 0.078, 0.126, -0.054),
            (0.019, 0.079, 0.127, -0.054),
            (0.025, 0.081, 0.129, -0.054),
            (0.053, 0.081, 0.129, -0.054),
            (0.084, 0.079, 0.124, -0.054),
            (0.106, 0.075, 0.103, -0.037),
            (0.12, 0.066, 0.071, -0.011),
            (0.13, 0.064, 0.064, 0),
            (0.135, 0.058, 0.056, 0),
        ],
        20,
        origine=o,
    )
    finir(pied, rig, groupe)


def construire(rig, visage, haut, manches, jambes):
    tete(rig, visage)
    torse(rig, haut)
    for cote, s in p.COTES:
        membre(rig, manches, cote, s)
        pied(rig, jambes, cote, s)


if __name__ == "__main__":
    creer("Carbo", COULEURS, construire, ["Crème", "Sauce", "Œuf", "Gras"])
