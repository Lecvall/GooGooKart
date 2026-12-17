"""Formes pondérées communes à Hmigo, Carbo-man et Aléatoire."""

import sys
from pathlib import Path

import bpy
import poses_rig as p

ICI = Path(__file__).resolve().parent
RACINE = ICI.parents[2]
sys.path.insert(0, str(ICI.parent / "googoo"))
from modele import (
    MAT,
    PALETTE,
    Piece,
    V,
    X,
    Y,
    Z,
    angles,
    atelier,
    flexion,
    materiaux,
    melange,
    rotation,
)

__all__ = [
    "MAT",
    "RACINE",
    "Piece",
    "V",
    "X",
    "Y",
    "Z",
    "angles",
    "bras",
    "buste",
    "creer",
    "finir",
    "jambe",
    "origine_main",
    "rotation",
    "tronc",
]


def creer(nom, couleurs, construire, brillants=()):
    fichier = RACINE / "design/persos" / nom.lower() / (nom.lower() + ".blend")
    if fichier.exists() and "--remplacer-source" not in sys.argv:
        raise FileExistsError(f"Source préservée {fichier}. Pour réexporter, utiliser exporter_rig.py.")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    p.configurer(nom)
    scene = bpy.context.scene
    scene.name = nom
    PALETTE.clear()
    PALETTE.update(couleurs)
    materiaux()
    for cle in brillants:
        mat = MAT[cle]
        mat.roughness = 0.24
        mat.node_tree.nodes.get("Principled BSDF").inputs["Roughness"].default_value = 0.24
    rig = p.squelette(scene)
    groupes = []
    for etiquette in ("Tête et détails", "Torse et accessoires", "Bras et mains", "Jambes et pieds"):
        groupe = bpy.data.collections.new(etiquette)
        scene.collection.children.link(groupe)
        groupes.append(groupe)
    construire(rig, *groupes)
    bpy.ops.object.select_all(action="DESELECT")
    atelier(scene, rig)
    p.animer(scene, rig)
    fichier.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(fichier), compress=True)


def finir(piece, rig, groupe, plat=False):
    piece.creer(rig, groupe)
    obj = groupe.objects[piece.nom]
    if plat or rig.name == "Aleatoire":
        for face in obj.data.polygons:
            face.use_smooth = False
    return obj


def buste(rig, groupe, mat, sections, n=24):
    haut = Piece("Buste", "Colonne")

    def ourlet(i, v):
        # Soulever l'avant du vêtement quand les cuisses remontent.
        t = min(1.0, max(0.0, (v.z - p.BASSIN - 0.03) / 0.22))
        f = min(1.0, max(0.0, (0.095 - v.y) / 0.18))
        return {"Colonne": t, "Ourlet": (1 - t) * f, "Bassin": (1 - t) * (1 - f)}

    haut.profil(mat, sections, n, origine=Z * p.BASSIN, poids=ourlet)
    return finir(haut, rig, groupe)


def tronc(rig, groupe, tissu, peau, rayon, longueur):
    bassin = Piece("Bassin", "Bassin")
    bassin.boule(tissu, Z * p.BASSIN, (0.174, 0.142, 0.089), n=20)
    bassin.profil(
        tissu,
        [(-0.015, 0.169, 0.138), (0.033, 0.17, 0.138), (0.093, 0.145, 0.12), (0.15, 0.13, 0.111)],
        16,
        origine=Z * p.BASSIN,
        poids=lambda i, v: melange("Bassin", "Colonne", i * 0.29),
    )
    finir(bassin, rig, groupe)
    cou = Piece("Cou", "Cou")
    cou.profil(
        peau,
        [(h, rayon, rayon) for h in (-0.11, -0.06, -0.02, longueur)],
        16,
        origine=Z * p.TETE,
        poids=lambda i, v: melange("Colonne", "Cou", i * 0.55),
    )
    finir(cou, rig, groupe)


def bras(rig, groupe, cote, s, sections, mat, n=16):
    haut, bas, main = [nom + cote for nom in ("Bras", "AvantBras", "Main")]
    membre = Piece("Bras" + cote, haut)

    def poids(i, v):
        d = s * v.x
        if d < p.EPAULE + 0.03:
            return melange("Colonne", haut, (d - p.EPAULE + 0.083) / 0.113)
        if d > p.POIGNET - 0.03:
            return melange(bas, main, (d - p.POIGNET + 0.03) / 0.048)
        return flexion(haut, "Coude" + cote, bas, d - p.COUDE, 0.063)

    membre.profil(
        mat, [(d, r, r) for d, r in sections], n, rotation(s * 90, "Y"), Z * (p.BASSIN + p.HAUT), poids
    )
    return finir(membre, rig, groupe)


def jambe(rig, groupe, cote, s, mat, largeur=1.0, n=16):
    a, b, c = [nom + cote for nom in ("Cuisse", "Tibia", "Pied")]
    genou = p.BASSIN - p.JAMBE
    membre = Piece("Jambe" + cote, a)
    sections = [
        (0.085, 0.05),
        (0.111, 0.055),
        (0.15, 0.055),
        (0.186, 0.056),
        (0.225, 0.062),
        (genou - 0.086, 0.066),
        (genou - 0.058, 0.067),
        (genou - 0.028, 0.065),
        (genou, 0.066),
        (genou + 0.029, 0.067),
        (genou + 0.056, 0.069),
        (genou + 0.12, 0.075),
        (p.BASSIN - 0.096, 0.079),
        (p.BASSIN - 0.056, 0.081),
        (p.BASSIN - 0.018, 0.082),
        (p.BASSIN + 0.006, 0.081),
        (p.BASSIN + 0.024, 0.073),
        (p.BASSIN + 0.046, 0.052),
    ]

    def poids(i, v):
        if v.z > p.BASSIN - 0.063:
            return melange(a, "Bassin", (v.z - p.BASSIN + 0.063) / 0.112)
        if v.z < 0.15:
            return melange(c, b, (v.z - 0.084) / 0.066)
        return flexion(a, "Genou" + cote, b, genou - v.z, 0.068)

    membre.profil(
        mat, [(z, r * largeur, r * largeur) for z, r in sections], n, origine=X * (s * 0.105), poids=poids
    )
    return finir(membre, rig, groupe)


def origine_main(s):
    return V((s * p.POIGNET, 0, p.BASSIN + p.HAUT))
