#!/usr/bin/env python3
"""Analyse les exports de maillages_arenes.gd avec NumPy et Shapely 2.

    uv run --with numpy --with shapely outils/chevauchements_arenes.py /tmp/arenes/*.txt
"""
import argparse
import csv
import sys
from pathlib import Path

import numpy as np
from shapely import STRtree, area, intersection, polygons


def lire(chemin):
    noms = []
    triangles = []
    for ligne in chemin.read_text().splitlines():
        if ligne.startswith("#"):
            nom = ligne[1:]
        else:
            noms.append(nom)
            triangles.append([float(valeur) for valeur in ligne.split()])
    return np.array(noms), np.array(triangles).reshape(-1, 3, 3)


def examiner(triangles):
    normales = np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0])
    longueurs = np.linalg.norm(normales, axis=1)
    normales /= np.maximum(longueurs[:, None], 1e-12)
    axes = np.abs(normales).argmax(axis=1)
    for axe in range(3):
        indices = np.flatnonzero((axes == axe) & (longueurs > 1e-9))
        projection = [dimension for dimension in range(3) if dimension != axe]
        polygones = polygons(triangles[indices][:, :, projection])
        arbre = STRtree(polygones)
        # Interroge par lots pour borner la mémoire des arènes denses.
        for debut in range(0, len(indices), 128):
            gauche, droite = arbre.query(polygones[debut:debut + 128])
            gauche += debut
            ordre = gauche < droite
            gauche, droite = gauche[ordre], droite[ordre]
            a, b = indices[gauche], indices[droite]
            produit = np.einsum("ij,ij->i", normales[a], normales[b])
            paralleles = np.abs(produit) > 1 - 1e-7
            gauche, droite = gauche[paralleles], droite[paralleles]
            a, b = a[paralleles], b[paralleles]
            ecarts = np.einsum("ijk,ik->ij", triangles[b] - triangles[a, :1], normales[a])
            proches = np.abs(ecarts).max(axis=1) < .02
            a, b = a[proches], b[proches]
            distances = np.abs(ecarts[proches].mean(axis=1))
            meme_orientation = produit[paralleles][proches] > 0
            recouvrements = area(intersection(polygones[gauche[proches]], polygones[droite[proches]]))
            # Écarte les arêtes communes et le bruit d’arrondi à l’import.
            for i in np.flatnonzero(recouvrements > 1e-6):
                aire = recouvrements[i] / abs(normales[a[i], axe])
                yield a[i], b[i], distances[i], aire, meme_orientation[i]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("exports", type=Path, nargs="+")
    sortie = csv.writer(sys.stdout)
    sortie.writerow(["arène", "surface A", "surface B", "distance (m)", "aire (m²)", "centre A", "centre B", "même orientation"])
    for chemin in parser.parse_args().exports:
        noms, triangles = lire(chemin)
        centres = triangles.mean(axis=1)
        for a, b, ecart, aire, meme_orientation in examiner(triangles):
            sortie.writerow([chemin.stem, noms[a], noms[b], f"{ecart:.6f}", f"{aire:.6f}",
                             " ".join(f"{v:.3f}" for v in centres[a]),
                             " ".join(f"{v:.3f}" for v in centres[b]), int(meme_orientation)])


if __name__ == "__main__":
    main()
