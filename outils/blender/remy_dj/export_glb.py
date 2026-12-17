"""Fusion temporaire des meshes skinnés et publication atomique du GLB."""

from pathlib import Path
from tempfile import TemporaryDirectory

import bpy
from mathutils import Matrix

RACINE = Path(__file__).resolve().parents[3]


def exporter(identifiant, nom):
    if not bpy.app.background or not bpy.data.filepath:
        raise RuntimeError("Ouvrir la source avec blender -b pour l'export.")
    rig = bpy.data.objects[nom]
    if bpy.context.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")
    rig.animation_data.action = None
    rig.data.pose_position = "REST"
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH" or obj.find_armature() != rig:
            continue
        obj.hide_set(False)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        for mod in list(obj.modifiers):
            if mod.type != "ARMATURE":
                bpy.ops.object.modifier_apply(modifier=mod.name)
        indices = {g.index for g in obj.vertex_groups if g.name in rig.data.bones}
        for v in obj.data.vertices:
            poids = [p.weight for p in v.groups if p.group in indices and p.weight > 0]
            if len(poids) > 4 or abs(sum(poids) - 1) > 0.0001:
                raise ValueError(f"{obj.name}, sommet {v.index}, poids incorrects {poids}")
    bpy.ops.object.join()
    corps = bpy.context.object
    corps.name = "Pilote"
    corps.data.name = nom
    if corps.data.uv_layers:
        corps.data.uv_layers[0].active_render = True
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    rig.select_set(True)
    rig.data.pose_position = "POSE"
    for os in rig.pose.bones:
        os.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    dest = RACINE / "goo-goo-kart/assets/pilotes" / identifiant / "pilote_rig.glb"
    with TemporaryDirectory(dir=RACINE) as temporaire:
        fichier = Path(temporaire) / dest.name
        resultat = bpy.ops.export_scene.gltf(
            filepath=str(fichier),
            export_format="GLB",
            use_selection=True,
            export_animations=True,
            export_animation_mode="ACTIONS",
            export_anim_single_armature=True,
            export_frame_range=False,
            export_anim_slide_to_zero=True,
            export_force_sampling=True,
            export_optimize_animation_size=True,
            export_rest_position_armature=True,
            export_reset_pose_bones=True,
            export_skins=True,
            export_vertex_color="ACTIVE",
            export_texcoords=True,
        )
        if resultat != {"FINISHED"}:
            raise RuntimeError(resultat)
        fichier.replace(dest)
