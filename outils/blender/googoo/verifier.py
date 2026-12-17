"""Contrôle du fichier source ouvert et du GLB réimporté, sans sauvegarde."""
from pathlib import Path
import bpy
from mathutils import Matrix
from mathutils.kdtree import KDTree
from mathutils.bvhtree import BVHTree

GLB = Path(__file__).resolve().parents[3] / "goo-goo-kart/assets/pilotes/googoo/pilote.glb"
ACTIONS = {"Conduite": [0], "Gauche": [0,12,24], "Droite": [0,12,24],
           "Marche-loop": list(range(0,25,3))}


def verifier_poids(rig, objets):
    melanges = total = 0
    for obj in objets:
        assert obj.matrix_world == Matrix.Identity(4)
        indices = {g.index for g in obj.vertex_groups if g.name in rig.data.bones}
        for v in obj.data.vertices:
            poids = [g.weight for g in v.groups if g.group in indices and g.weight > 0]
            assert len(poids) <= 4 and abs(sum(poids)-1) < .0001, (obj.name,v.index,poids)
            melanges += len(poids) > 1
            total += 1
    print(f"{len(rig.data.bones)} os, {len(objets)} maillage(s), {total} sommets, {melanges} pondérations multiples")
    assert melanges > 500


def mesurer(source):
    scene = bpy.context.scene
    rig = bpy.data.objects["GooGoo"]
    objets = [o for o in scene.objects if o.type == 'MESH' and o.find_armature() == rig]
    assert set(bpy.data.actions.keys()) == set(ACTIONS)
    assert len(rig.data.bones) == 22
    verifier_poids(rig, objets)
    if source:
        assert rig.animation_data.action is None
        for os in rig.pose.bones:
            assert (os.matrix.translation-os.bone.head_local).length < .00001
    else:
        rig.animation_data.use_nla = False
        rig.animation_data.action = None
        for os in rig.pose.bones:
            os.matrix_basis = Matrix.Identity(4)
    for cote in (".L", ".R"):
        bras = [rig.data.bones[n+cote] for n in ("Bras","AvantBras","Main")]
        assert all(abs(os.head_local.z-.906)<1e-5 and abs(os.tail_local.z-.906)<1e-5 for os in bras)
        assert abs(bras[2].head_local.x) > .48

    def sommets():
        deps = bpy.context.evaluated_depsgraph_get()
        return [v.co.copy() for o in objets for v in o.evaluated_get(deps).data.vertices]

    bpy.context.view_layer.update()
    poses = {"Repos": sommets()}
    sol = min(v.z for v in poses["Repos"])
    print(f"Repos, hauteur {max(v.z for v in poses['Repos']):.4f} m, sol {sol:.6f} m")
    assert abs(sol)<.0001
    for nom, frames in ACTIONS.items():
        rig.animation_data.action = bpy.data.actions[nom]
        debut = int(rig.animation_data.action.frame_range[0])
        for i in frames:
            scene.frame_set(debut+i)
            points = sommets()
            poses[nom,i] = points
            if source:
                deps = bpy.context.evaluated_depsgraph_get()
                for cote in (".L", ".R"):
                    jambe = BVHTree.FromObject(bpy.data.objects["14 • Jambe"+cote], deps)
                    for piece in ("12 • Bras", "13 • Main"):
                        surface = BVHTree.FromObject(bpy.data.objects[piece+cote], deps)
                        assert not surface.overlap(jambe), (nom, i, cote, piece)
            if nom == "Marche-loop":
                assert abs(min(v.z for v in points)) < .002
            else:
                for cote in (".L", ".R"):
                    pied = rig.pose.bones["Pied"+cote].head
                    assert abs(pied.z-.067)<.0001 and abs(pied.y+.476)<.0001
    for a,b in [(("Marche-loop",0),("Marche-loop",24)), (("Conduite",0),("Gauche",0)),
                (("Conduite",0),("Droite",0))]:
        assert max((p-q).length for p,q in zip(poses[a],poses[b])) < .0001
    for a,b in [(("Marche-loop",0),("Marche-loop",6)), (("Gauche",24),("Droite",24))]:
        deplaces = sum((p-q).length > .03 for p,q in zip(poses[a],poses[b]))
        print(a,b,deplaces,"sommets déplacés de plus de 3 cm")
        assert deplaces>1000
    return poses


if __name__ == "__main__":
    assert bpy.app.background and bpy.data.filepath
    reference = mesurer(True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 24
    bpy.ops.import_scene.gltf(filepath=str(GLB))
    importe = mesurer(False)
    # La séparation aux coutures UV du GLB change les indices et duplique des points.
    for pose, points in reference.items():
        arbre = KDTree(len(points))
        for i,p in enumerate(points):
            arbre.insert(p,i)
        arbre.balance()
        ecart = max(arbre.find(v)[2] for v in importe[pose])
        print(f"{pose} : écart maximal GLB vers source {ecart*1000:.5f} mm")
        assert ecart < .0001
