extends Node3D

const MODELE := "res://assets/decors/arbre_meme/arbre_meme.glb"

func _ready() -> void:
	if OS.has_feature("dedicated_server") or DisplayServer.get_name() == "headless":
		return
	var scene := load(MODELE) as PackedScene
	var arbre := scene.instantiate()
	# Évite que la couronne projette une grande ombre sur la piste.
	for maillage: MeshInstance3D in arbre.find_children("*", "MeshInstance3D", true, false):
		maillage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arbre)
