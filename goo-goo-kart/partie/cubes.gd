extends Node3D

const CUBE := preload("res://partie/cube_bonus.tscn")
const ECLAT := preload("res://effets/cube_eclat.tscn")
const RAYON := 1.4
# Au-delà, le kart a été replacé : ne pas ramasser les cubes du trajet.
const PAS_MAX := 6.0
# Deux joueurs : 10 s ; six : 3,33 s ; huit : 3 s.
static func delai_retour_ms(joueurs: int) -> int:
	return clampi(roundi(10000.0 * 2.0 / maxi(2, joueurs)), 3000, 10000)

var cubes: Dictionary[StringName, Node3D] = {}
var retours: Dictionary[StringName, int] = {}
var animations: Dictionary[StringName, Tween] = {}
var positions_precedentes: Dictionary[Kart, Vector3] = {}
var temps_course := 0.0
var journal := "--journal" in OS.get_cmdline_user_args()
@onready var combat := $"../Combat"
@onready var karts := $"../Karts"

func _ready() -> void:
	set_physics_process(get_parent().serveur)
	charger_points()

func charger_points() -> void:
	for cube: Node3D in cubes.values():
		cube.free()
	cubes.clear()
	if get_parent().course and not get_parent().course.objets:
		return
	for point: Marker3D in get_tree().get_nodes_in_group("points_cubes"):
		if not get_parent().is_ancestor_of(point):
			continue
		var cube := CUBE.instantiate() as Node3D
		add_child(cube)
		cube.global_transform = point.global_transform
		cubes[point.name] = cube


func reinitialiser() -> void:
	for nom: StringName in retours:
		afficher.rpc(nom, true)
	retours.clear()

func synchroniser(id: int) -> void:
	for nom: StringName in retours:
		afficher.rpc_id(id, nom, false)

func _physics_process(delta: float) -> void:
	var maintenant := Time.get_ticks_msec()
	if get_parent().course:
		temps_course += delta
		maintenant = roundi(temps_course * 1000)
	var pilotes := karts.get_children()
	# Tester tout le trajet du tick : à 500 cc et plus, un kart parcourt
	# plus d'un mètre entre deux ticks et passerait à travers le cube.
	var trajets: Dictionary[Kart, PackedVector3Array] = {}
	for kart: Kart in pilotes:
		var arrivee := kart.global_position
		var depart: Vector3 = positions_precedentes.get(kart, arrivee)
		if depart.distance_squared_to(arrivee) > PAS_MAX * PAS_MAX:
			depart = arrivee
		trajets[kart] = PackedVector3Array([depart, arrivee])
	positions_precedentes.clear()
	for kart: Kart in pilotes:
		positions_precedentes[kart] = kart.global_position
	for nom: StringName in cubes:
		if retours.has(nom):
			if maintenant < retours[nom]:
				continue
			retours.erase(nom)
			afficher.rpc(nom, true)
		var centre := cubes[nom].global_position
		for kart: Kart in pilotes:
			var trajet := trajets[kart]
			var proche := Geometry3D.get_closest_point_to_segment(centre, trajet[0], trajet[1])
			if proche.distance_squared_to(centre) > RAYON * RAYON:
				continue
			if combat.donner_arme(int(str(kart.name))):
				retours[nom] = maintenant + (350 if get_parent().course else delai_retour_ms(combat.etats.size()))
				afficher.rpc(nom, false, true)
				break

@rpc("authority", "call_local", "reliable")
func afficher(nom: StringName, disponible: bool, animer := false) -> void:
	var cube := cubes[nom]
	if animations.has(nom):
		animations[nom].kill()
		animations.erase(nom)
	if animer and not multiplayer.is_server():
		var eclat := ECLAT.instantiate() as CPUParticles3D
		add_child(eclat)
		eclat.global_position = cube.global_position
		eclat.finished.connect(eclat.queue_free)
		eclat.emitting = true
		var tween := cube.create_tween()
		tween.tween_property(cube, "scale", Vector3.ONE * 1.14, 0.045)
		animations[nom] = tween
		tween.tween_property(cube, "scale", Vector3.ONE * 0.05, 0.18)
		tween.tween_callback(_appliquer_visibilite.bind(nom, false))
		return
	_appliquer_visibilite(nom, disponible)

func _appliquer_visibilite(nom: StringName, disponible: bool) -> void:
	animations.erase(nom)
	var cube := cubes[nom]
	cube.visible = disponible
	cube.scale = Vector3.ONE
	if journal:
		print("%s %s" % [nom, "disponible" if cube.visible else "ramassé"])
