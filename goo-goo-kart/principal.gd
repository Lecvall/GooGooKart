extends Node3D

const SCENE_KART := preload("res://karts/kart.tscn")

@onready var depart: Marker3D = $Arene/Reapparitions/Depart1


func _ready() -> void:
	var kart := SCENE_KART.instantiate() as Kart
	kart.transform = global_transform.affine_inverse() * depart.global_transform
	kart.commandes = PlayerKartInput.new()
	kart.add_child(kart.commandes)
	add_child(kart)

	var camera := KartCamera.new()
	camera.cible = kart
	kart.add_child(camera)
	camera.make_current()
