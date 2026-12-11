"""Volumes de collision et export des pièces d'arène.

Une pièce est un GLB qui porte son visuel et ses collisions. Les objets dont le
nom finit par « -convcolonly » deviennent dans Godot un StaticBody3D avec une
forme convexe, sans maillage visible. Les points sont donnés dans le repère
Godot (x vers l'est, y vers le haut, z vers le sud).
"""
import math

import bmesh
import bpy


def volume(nom, points):
    """Enveloppe convexe des points, exportée comme collision seule."""
    maillage = bpy.data.meshes.new(nom)
    bm = bmesh.new()
    for x, y, z in points:
        bm.verts.new((x, -z, y))
    bmesh.ops.convex_hull(bm, input=bm.verts)
    bm.to_mesh(maillage)
    bm.free()
    # Un nom unique évite le suffixe « .001 » de Blender, qui masquerait « -convcolonly ».
    base, numero = nom, 1
    while bpy.data.objects.get(nom + "-convcolonly"):
        numero += 1
        nom = f"{base}{numero}"
    objet = bpy.data.objects.new(nom + "-convcolonly", maillage)
    bpy.context.collection.objects.link(objet)
    objet.display_type = "WIRE"
    return objet


def boite(nom, centre, taille):
    x, y, z = centre
    l, h, p = (t / 2 for t in taille)
    return volume(nom, [(x + i * l, y + j * h, z + k * p)
                        for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)])


def cylindre(nom, centre, rayon, hauteur, cotes=16):
    """Prisme vertical posé sur le point centre."""
    x, y, z = centre
    return volume(nom, [(x + rayon * math.cos(i * math.tau / cotes), y + h,
                         z + rayon * math.sin(i * math.tau / cotes))
                        for i in range(cotes) for h in (0, hauteur)])


def decaler(points, origine):
    ox, oy, oz = origine
    return [(x - ox, y - oy, z - oz) for x, y, z in points]


def exporter(chemin, objets):
    """Exporte les objets dans un GLB, puis les retire de la scène Blender."""
    bpy.ops.object.select_all(action="DESELECT")
    for objet in objets:
        objet.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(chemin), export_format="GLB", use_selection=True,
                              export_yup=True, export_vertex_color="ACTIVE",
                              export_materials="EXPORT", export_normals=True)
    for objet in objets:
        bpy.data.objects.remove(objet)
