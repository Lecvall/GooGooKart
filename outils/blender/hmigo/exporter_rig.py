"""Export partagé Hmigo / Carbo-man / Aléatoire, uniquement depuis le .blend ouvert."""

import sys
from pathlib import Path

import bpy

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI.parent / "googoo"))
from exporter import preparer


def separer_portrait(corps):
    # Le jeu peut remplacer cette partie seule par les huit dessins animés.
    # Dans un lecteur GLB ordinaire, le portrait en relief reste affiché.
    bpy.ops.object.select_all(action="DESELECT")
    corps.select_set(True)
    corps.vertex_groups.active = corps.vertex_groups["Tete"]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.vertex_group_select()
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    portrait = next(o for o in bpy.context.selected_objects if o != corps)
    portrait.name = portrait.data.name = "Relief"


if not bpy.app.background or not bpy.data.filepath:
    raise RuntimeError("Utiliser blender -b avec le fichier source enregistré.")
rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
nom = rig.name
assert nom in ("Hmigo", "Carbo", "Aleatoire")
dossier = ICI.parents[2] / "goo-goo-kart/assets/pilotes" / nom.lower()
preparer(rig)
corps = bpy.context.object
corps.data.name = nom
for mat in corps.data.materials:
    mat.name = mat.name.replace("GooGoo", nom)
    # Les bandes du sourire de Carbo sont des faces simples.
    if nom == "Carbo":
        mat.use_backface_culling = False
if nom == "Aleatoire":
    separer_portrait(corps)
    rig.select_set(True)
# Conserver noms et rig après fusion, publier seulement une fois le GLB complet.
temporaire = dossier / ".pilote_rig.glb"
resultat = bpy.ops.export_scene.gltf(
    filepath=str(temporaire),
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
    export_vertex_color="NONE",
    export_texcoords=True,
)
if resultat != {"FINISHED"}:
    raise RuntimeError(resultat)
temporaire.replace(dossier / "pilote_rig.glb")
