"""Réexporter les modifications du .blend sans jamais le réécrire.

Fusion et conversion en palette UV en mémoire, dans un Blender d'arrière-plan.
Deux surfaces suffisent pour la peau, le tissu et les détails brillants.
"""
from pathlib import Path
import bpy
from mathutils import Color, Matrix

DOSSIER = Path(__file__).resolve().parents[3] / "goo-goo-kart/assets/pilotes/googoo"


def preparer(rig):
    if bpy.context.mode != 'OBJECT':
        bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.object.select_all(action='DESELECT')
    rig.animation_data.action = None
    rig.data.pose_position = 'REST'
    for obj in bpy.context.scene.objects:
        if obj.type != 'MESH' or obj.find_armature() != rig:
            continue
        obj.hide_set(False)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        for mod in list(obj.modifiers):
            if mod.type != 'ARMATURE':
                bpy.ops.object.modifier_apply(modifier=mod.name)
        os = {g.index for g in obj.vertex_groups if g.name in rig.data.bones}
        for v in obj.data.vertices:
            poids = [g.weight for g in v.groups if g.group in os and g.weight > 0]
            if len(poids) > 4 or abs(sum(poids)-1) > .0001:
                raise ValueError(f"{obj.name}, sommet {v.index}, poids incorrects {poids}")
    bpy.ops.object.join()
    corps = bpy.context.object
    corps.name = "Pilote"
    corps.data.name = "GooGoo"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    mesh = corps.data
    uv = mesh.uv_layers.new(name="Teinte")
    mesh.uv_layers.active = uv
    palette = []
    for m in mesh.materials:
        shader = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
        palette.append((shader.inputs["Base Color"].default_value[:],
                        shader.inputs["Roughness"].default_value < .45))
    # Une couleur par texel. Le GLB embarque la palette en sRGB pour Compatibility.
    image = bpy.data.images.new("Nuancier", width=len(palette), height=1)
    image.pixels[:] = [v for c, _ in palette for v in (*Color(c[:3]).from_scene_linear_to_srgb(), 1)]
    image.file_format = 'PNG'
    image.pack()
    surfaces = []
    for f in mesh.polygons:
        _, brillant = palette[f.material_index]
        surfaces.append(int(brillant))
        for i in f.loop_indices:
            uv.data[i].uv = ((f.material_index+.5)/len(palette), .5)
    mesh.materials.clear()
    for nom, rugosite in (("GooGoo mat", .68), ("GooGoo brillant", .24)):
        m = bpy.data.materials.new(nom)
        m.use_backface_culling = True
        m.use_nodes = True
        shader = m.node_tree.nodes.get("Principled BSDF")
        texture = m.node_tree.nodes.new('ShaderNodeTexImage')
        texture.image = image
        texture.interpolation = 'Closest'
        m.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
        shader.inputs["Roughness"].default_value = rugosite
        mesh.materials.append(m)
    for f, indice in zip(mesh.polygons, surfaces):
        f.material_index = indice
    rig.select_set(True)
    rig.data.pose_position = 'POSE'
    for os in rig.pose.bones:
        os.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    print(f"{len(rig.data.bones)} os, {len(mesh.vertices)} sommets, {len(mesh.loop_triangles)} triangles")


if __name__ == "__main__":
    if not bpy.app.background or not bpy.data.filepath:
        raise RuntimeError("Utiliser blender -b avec le fichier source enregistré.")
    preparer(bpy.data.objects["GooGoo"])
    DOSSIER.mkdir(parents=True, exist_ok=True)
    resultat = bpy.ops.export_scene.gltf(
        filepath=str(DOSSIER / "pilote.glb"), export_format='GLB', use_selection=True,
        export_animations=True, export_animation_mode='ACTIONS', export_anim_single_armature=True,
        export_frame_range=False, export_anim_slide_to_zero=True, export_force_sampling=True, export_optimize_animation_size=True,
        export_rest_position_armature=True, export_reset_pose_bones=True,
        export_skins=True, export_vertex_color='NONE', export_texcoords=True)
    if resultat != {'FINISHED'}:
        raise RuntimeError(resultat)
