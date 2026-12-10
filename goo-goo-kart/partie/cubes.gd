extends Node3D

const CUBE := preload("res://partie/cube_bonus.tscn")
const RAYON := 1.4
const RETOUR_MS := 10000

var cubes: Dictionary[StringName, Node3D] = {}
var retours: Dictionary[StringName, int] = {}
var journal := "--journal" in OS.get_cmdline_user_args()
@onready var combat := $"../Combat"
@onready var karts := $"../Karts"

func _ready() -> void:
	for point: Marker3D in get_tree().get_nodes_in_group("points_cubes"):
		var cube := CUBE.instantiate() as Node3D
		add_child(cube)
		cube.global_transform = point.global_transform
		cubes[point.name] = cube
	set_physics_process(multiplayer.is_server())

func synchroniser(id: int) -> void:
	for nom: StringName in retours:
		afficher.rpc_id(id, nom, false)

func _physics_process(_delta: float) -> void:
	var maintenant := Time.get_ticks_msec()
	for nom: StringName in cubes:
		if retours.has(nom):
			if maintenant < retours[nom]:
				continue
			retours.erase(nom)
			afficher.rpc(nom, true)
		for kart: Kart in karts.get_children():
			if kart.global_position.distance_squared_to(cubes[nom].global_position) > RAYON * RAYON:
				continue
			if combat.donner_arme(int(str(kart.name))):
				retours[nom] = maintenant + RETOUR_MS
				afficher.rpc(nom, false, true)
				break

@rpc("authority", "call_local", "reliable")
func afficher(nom: StringName, disponible: bool, animer := false) -> void:
	var cube := cubes[nom]
	if animer and not multiplayer.is_server():
		var tween := cube.create_tween()
		tween.tween_property(cube, "scale", Vector3.ONE * 0.05, 0.18)
		tween.tween_callback(_appliquer_visibilite.bind(nom, false))
		return
	_appliquer_visibilite(nom, disponible)

func _appliquer_visibilite(nom: StringName, disponible: bool) -> void:
	var cube := cubes[nom]
	cube.visible = disponible
	cube.scale = Vector3.ONE
	if journal:
		print("%s %s" % [nom, "disponible" if cube.visible else "ramassé"])
