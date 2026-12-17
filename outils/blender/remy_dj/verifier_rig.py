"""Contrôle du fichier source ouvert et du GLB réimporté, sans sauvegarde."""

import json
import struct
import sys
from math import hypot, radians
from pathlib import Path

import bpy
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

IDENTIFIANT = Path(bpy.data.filepath).stem
ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI.parent / IDENTIFIANT))
from modele_rig import G

GLB = ICI.parents[2] / "goo-goo-kart/assets/pilotes" / IDENTIFIANT / "pilote_rig.glb"
ACTIONS = {"Conduite": [0], "Gauche": [0, 12, 24], "Droite": [0, 12, 24], "Marche-loop": list(range(0, 25, 3))}


def verifier_poids(rig, objets):
    melanges = total = 0
    for obj in objets:
        assert obj.matrix_world == Matrix.Identity(4)
        indices = {g.index for g in obj.vertex_groups if g.name in rig.data.bones}
        for v in obj.data.vertices:
            poids = [g.weight for g in v.groups if g.group in indices and g.weight > 0]
            assert len(poids) <= 4 and abs(sum(poids) - 1) < 0.0001, (obj.name, v.index, poids)
            melanges += len(poids) > 1
            total += 1
    print(
        f"{len(rig.data.bones)} os, {len(objets)} maillage(s), {total} sommets, {melanges} pondérations multiples"
    )
    assert melanges > 500
    print(sum(len(obj.data.loop_triangles) for obj in objets), "triangles")


def mesurer(source):
    scene = bpy.context.scene
    rig = bpy.data.objects[G.nom]
    objets = [o for o in scene.objects if o.type == "MESH" and o.find_armature() == rig]
    assert set(bpy.data.actions.keys()) == set(ACTIONS)
    assert len(rig.data.bones) == (21 if G.dj else 24)
    verifier_poids(rig, objets)
    if source:
        assert rig.animation_data.action is None
        for os in rig.pose.bones:
            assert (os.matrix.translation - os.bone.head_local).length < 0.00001
    else:
        rig.animation_data.use_nla = False
        rig.animation_data.action = None
        for os in rig.pose.bones:
            os.matrix_basis = Matrix.Identity(4)
    for cote in (".L", ".R"):
        bras = [rig.data.bones[n + cote] for n in ("Bras", "AvantBras", "Main")]
        assert all(
            abs(os.head_local.z - G.bassin - G.hauteur) < 1e-5
            and abs(os.tail_local.z - G.bassin - G.hauteur) < 1e-5
            for os in bras
        )
        assert abs(bras[2].head_local.x) > 0.45

    def sommets():
        deps = bpy.context.evaluated_depsgraph_get()
        return [v.co.copy() for o in objets for v in o.evaluated_get(deps).data.vertices]

    bpy.context.view_layer.update()
    poses = {"Repos": sommets()}
    sol = min(v.z for v in poses["Repos"])
    print(f"Repos, hauteur {max(v.z for v in poses['Repos']):.4f} m, sol {sol:.6f} m")
    assert abs(sol) < 0.0001
    for nom, frames in ACTIONS.items():
        rig.animation_data.action = bpy.data.actions[nom]
        debut = int(rig.animation_data.action.frame_range[0])
        for i in frames:
            scene.frame_set(debut + i)
            points = sommets()
            poses[nom, i] = points
            if source:
                deps = bpy.context.evaluated_depsgraph_get()
                for cote in (".L", ".R"):
                    jambe = BVHTree.FromObject(bpy.data.objects["Jambe" + cote], deps)
                    bras = ["Deltoïde et bras", "Main et pouce"] if G.dj else ["Patte avant", "Doigts rosés"]
                    for piece in bras:
                        surface = BVHTree.FromObject(bpy.data.objects[piece + cote], deps)
                        assert not surface.overlap(jambe), (nom, i, cote, piece)
                    if nom != "Marche-loop":
                        # Cercle médian de la jante en coordonnées du kart.
                        centre = Vector((0, -0.15 - G.recul, 0.22))
                        horizontal = Quaternion((1, 0, 0), radians(-22))
                        main = bpy.data.objects[bras[-1] + cote].evaluated_get(deps)
                        locale = [horizontal @ (v.co - centre) for v in main.data.vertices]
                        distances = [hypot(hypot(v.x, v.z) - 0.115, v.y) for v in locale]
                        assert min(distances) < 0.01, (nom, i, cote, min(distances))
            if nom == "Marche-loop":
                print("Sol", i, min(v.z for v in points))
                assert abs(min(v.z for v in points)) < 0.002
            else:
                for cote in (".L", ".R"):
                    pied = rig.pose.bones["Pied" + cote].head
                    assert abs(pied.z - G.appui[2]) < 0.0001 and abs(pied.y - G.appui[1]) < 0.0001
                    main = rig.pose.bones["Main" + cote].head
                    centre = Vector((0, -0.15 - G.recul, 0.22))
                    assert abs((main - centre).length - Vector(G.prise).length) < 0.0001
    for a, b in [
        (("Marche-loop", 0), ("Marche-loop", 24)),
        (("Conduite", 0), ("Gauche", 0)),
        (("Conduite", 0), ("Droite", 0)),
    ]:
        assert max((p - q).length for p, q in zip(poses[a], poses[b])) < 0.0001
    for a, b in [(("Marche-loop", 0), ("Marche-loop", 6)), (("Gauche", 24), ("Droite", 24))]:
        deplaces = sum((p - q).length > 0.03 for p, q in zip(poses[a], poses[b]))
        print(a, b, deplaces, "sommets déplacés de plus de 3 cm")
        assert deplaces > 1000
    return poses


if __name__ == "__main__":
    assert bpy.app.background and bpy.data.filepath
    data = GLB.read_bytes()
    gltf = json.loads(data[20 : 20 + struct.unpack("<I", data[12:16])[0]])
    surfaces = gltf["meshes"][0]["primitives"]
    assert len(surfaces) == (4 if G.dj else 1)
    if G.dj:
        mat = next(m for m in gltf["materials"] if m["name"] == "Pelage peigné")
        texture = mat["pbrMetallicRoughness"]["baseColorTexture"]
        assert texture.get("texCoord", 0) == 0
        assert "bufferView" in gltf["images"][gltf["textures"][texture["index"]]["source"]]
    for surface in surfaces:
        assert {"COLOR_0", "JOINTS_0", "WEIGHTS_0"} <= set(surface["attributes"])
    reference = mesurer(True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 24
    bpy.ops.import_scene.gltf(filepath=str(GLB))
    importe = mesurer(False)
    # La séparation aux coutures UV du GLB change les indices et duplique des points.
    for pose, points in reference.items():
        arbre = KDTree(len(points))
        for i, p in enumerate(points):
            arbre.insert(p, i)
        arbre.balance()
        ecart = max(arbre.find(v)[2] for v in importe[pose])
        print(f"{pose} : écart maximal GLB vers source {ecart * 1000:.5f} mm")
        assert ecart < 0.0001
