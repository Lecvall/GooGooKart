## Présentation locale uniquement : le gestionnaire reste autoritaire.
extends Node

var gestionnaire: Node
var camera: Camera3D
var precedente: Camera3D
var personnage: Node3D
var fusil: Node3D
var tactile: Control
var lacet := 0.0
var tangage := 0.0
var age_tir := 0.0
var suspendu := false
var silhouette: Node3D
var silhouette_visible := true

class Reticule extends Control:
	func _draw() -> void:
		var contour := Color("#20333d")
		for sens: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
			draw_line(sens * 4, sens * 9, contour, 3, true)
			draw_line(sens * 4, sens * 8, Color.IVORY, 1, true)
		draw_circle(Vector2.ZERO, 1.4, contour, true, -1, true)
		draw_circle(Vector2.ZERO, .8, Color.IVORY, true, -1, true)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not gestionnaire:
		gestionnaire = get_parent()

func propriete(objet: Object, nom: String, defaut: Variant = null) -> Variant:
	if not is_instance_valid(objet):
		return defaut
	for fiche in objet.get_property_list():
		if fiche.name == nom:
			return objet.get(nom)
	return defaut

func _input(ev: InputEvent) -> void:
	if bloque():
		return
	if ev.is_action_pressed("p1_venerarbre") and not ev.is_echo():
		# Le navigateur exige une demande de capture pendant le geste utilisateur.
		if not preload("res://ui/hud/commandes_tactiles.gd").disponible() and gestionnaire.has_method("possede") and gestionnaire.possede(multiplayer.get_unique_id()):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		gestionnaire.demander_activation()
		get_viewport().set_input_as_handled()
	if not camera:
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if ev is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
		lacet -= ev.relative.x * .003
		tangage = clampf(tangage - ev.relative.y * .003, -1.35, 1.35)
	if ev.is_action("p1_objet") or ev.is_action("p1_retour"):
		Input.action_release("p1_objet")
		Input.action_release("p1_retour")
		get_viewport().set_input_as_handled()

func bloque() -> bool:
	var partie := gestionnaire.get_parent() if is_instance_valid(gestionnaire) else null
	var hud: Node = get_tree().get_first_node_in_group("hud_venerarbre")
	var pause: Variant = propriete(hud, "pause_menu")
	return get_tree().paused or propriete(partie, "phase", "") == "scores" or (is_instance_valid(pause) and pause.visible)

func _process(delta: float) -> void:
	if not is_instance_valid(gestionnaire) or not gestionnaire.has_method("est_actif"):
		return
	var id := multiplayer.get_unique_id()
	var persos: Dictionary = propriete(gestionnaire, "personnages", {})
	var local: Node3D = persos.get(id)
	if gestionnaire.est_actif(id) and is_instance_valid(local):
		if personnage != local:
			_sortir()
			personnage = local
			silhouette = propriete(personnage, "visuel") as Node3D
			if not is_instance_valid(silhouette):
				silhouette = personnage.get_node_or_null("Visuel") as Node3D
			if is_instance_valid(silhouette):
				silhouette_visible = silhouette.visible
				silhouette.hide()
			precedente = get_viewport().get_camera_3d()
			camera = Camera3D.new()
			personnage.add_child(camera)
			camera.top_level = true
			camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			camera.current = true
			var reticule := Reticule.new()
			camera.add_child(reticule)
			reticule.mouse_filter = Control.MOUSE_FILTER_IGNORE
			reticule.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
			lacet = float(propriete(personnage, "lacet", 0.0))
			tangage = float(propriete(personnage, "tangage", 0.0))
			var chemin := "res://effets/fusil_venerarbre.gd"
			if ResourceLoader.exists(chemin):
				fusil = load(chemin).new()
				camera.add_child(fusil)
				fusil.position = Vector3(.35, -.275, -.66)
				fusil.configurer(true)
			if not is_instance_valid(tactile) and not preload("res://ui/hud/commandes_tactiles.gd").disponible():
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif camera:
		_sortir()
		return
	if not camera:
		return
	if bloque():
		if not suspendu:
			gestionnaire.commander_local(Vector2.ZERO, lacet, tangage, false, false)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			if is_instance_valid(tactile): tactile._relacher()
			suspendu = true
		return
	suspendu = false
	Input.action_release("p1_objet")
	Input.action_release("p1_retour")
	var marche := Vector2(force_clavier("p1_droite") - force_clavier("p1_gauche"), force_clavier("p1_freiner") - force_clavier("p1_accelerer"))
	var tir := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var vise := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	for manette in manettes_connectees():
		var stick := Vector2(Input.get_joy_axis(manette, JOY_AXIS_RIGHT_X), Input.get_joy_axis(manette, JOY_AXIS_RIGHT_Y))
		if stick.length() > .2:
			lacet -= stick.x * delta * 2.4
			tangage -= stick.y * delta * 2.4
		var gauche := Vector2(Input.get_joy_axis(manette, JOY_AXIS_LEFT_X), Input.get_joy_axis(manette, JOY_AXIS_LEFT_Y))
		if gauche.length() > .2: marche = gauche
		tir = tir or Input.get_joy_axis(manette, JOY_AXIS_TRIGGER_RIGHT) > .3
		vise = vise or Input.get_joy_axis(manette, JOY_AXIS_TRIGGER_LEFT) > .3
	if is_instance_valid(tactile) and tactile.a_pied:
		marche += tactile.marche
		lacet -= tactile.regard.x * .003
		tangage -= tactile.regard.y * .003
		tactile.regard = Vector2.ZERO
		tir = tir or "tir" in tactile.doigts.values()
		vise = vise or "vise" in tactile.doigts.values()
	tangage = clampf(tangage, -1.35, 1.35)
	age_tir -= delta
	if tir and age_tir <= 0:
		age_tir = .1
		if is_instance_valid(fusil): fusil.tirer()
	actualiser_camera(delta)
	camera.fov = move_toward(camera.fov, 45.0 if vise else 75.0, delta * 180)
	if is_instance_valid(fusil):
		fusil.viser(vise)
		fusil.marcher(marche.limit_length().length(), delta)
	# Échantillonnage à chaque image ; le gestionnaire cadence seul le réseau.
	gestionnaire.commander_local(marche.limit_length(), lacet, tangage, tir, vise)

func manettes_connectees() -> PackedInt32Array:
	return Input.get_connected_joypads()

func actualiser_camera(delta: float, fraction := -1.0) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(personnage):
		return
	if personnage.has_method("position_vue"):
		camera.global_position = personnage.position_vue(delta, fraction)
	else:
		camera.global_position = personnage.global_position + Vector3.UP * float(propriete(personnage, "hauteur_vue", 1.55))
	# Le recul revient sur le fusil uniquement, jamais dans le tangage des entrées.
	camera.global_rotation = Vector3(tangage, lacet, 0)

func _sortir() -> void:
	if is_instance_valid(tactile): tactile._relacher()
	if is_instance_valid(camera):
		camera.queue_free()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(silhouette): silhouette.visible = silhouette_visible
	silhouette = null
	age_tir = 0.0
	camera = null
	personnage = null
	fusil = null
	if is_instance_valid(precedente): precedente.make_current()
	precedente = null

func force_clavier(action: String) -> float:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and Input.is_physical_key_pressed(ev.physical_keycode):
			return 1.0
	return 0.0

func _exit_tree() -> void:
	_sortir()
