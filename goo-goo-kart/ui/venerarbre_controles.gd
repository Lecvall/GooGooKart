## Présentation locale uniquement : le gestionnaire reste autoritaire.
extends Node

var gestionnaire: Node
var camera: Camera3D
var precedente: Camera3D
var personnage: Node3D
var fusil: Node3D
var tactile: Control
## Radians par pixel CSS de souris, multiplié par le réglage du menu pause.
## Exprimé avant l'étirement du viewport : même vitesse quelle que soit la fenêtre.
const SENSIBILITE := 0.0025
const TANGAGE_MAX := 1.35
## Après un grand saut isolé, l'excès au-delà de la butée est gardé un instant : une
## paire de pics opposés (recentrage du curseur verrouillé par le navigateur, étalé
## sur deux images) revient alors exactement au point visé au lieu de laisser un
## décalage permanent vers le bas. Les gestes ordinaires restent bornés tout de suite.
const DUREE_EXCES := 0.2
const PIC_TANGAGE := 0.25
## Un seul événement plus grand que cette fraction de la fenêtre n'est pas un geste.
const PIC_FENETRE := 0.45
var lacet := 0.0
var tangage := 0.0
var tangage_libre := 0.0
var age_pic := 1.0
var capture_precedente := false
var age_capture := 0.0
var age_tir := 0.0
var suspendu := false
var silhouette: Node3D
var silhouette_visible := true
## Banc navigateur : journalise la visée image par image (--mesure-visee).
var mesure_visee := "--mesure-visee" in OS.get_cmdline_user_args()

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
	if mesure_visee and camera and (ev is InputEventMouseMotion or ev is InputEventMouseButton):
		print("Visée entrée %d %s %s" % [Engine.get_process_frames(), ev.get_class(), str(ev.relative) if ev is InputEventMouseMotion else str(ev.button_index) + ":" + str(ev.pressed)])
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
	# Recapture après Échap ; un pointeur déjà verrouillé n'est jamais redemandé.
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if ev is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
		viser_souris(ev.screen_relative)
	if ev.is_action("p1_objet") or ev.is_action("p1_retour"):
		Input.action_release("p1_objet")
		Input.action_release("p1_retour")
		get_viewport().set_input_as_handled()

## Applique tout de suite un mouvement de souris, sans lissage ni attente du tick.
func viser_souris(ecran: Vector2) -> void:
	# Pixels physiques -> pixels CSS (devicePixelRatio sur le web, 1 sur PC).
	var echelle := maxf(DisplayServer.screen_get_scale(), 1.0)
	var pixels := ecran / echelle
	# Le premier mouvement après le verrouillage porte le saut du curseur vers le centre.
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and age_capture < 0.1:
		return
	var fenetre := Vector2(DisplayServer.window_get_size()) / echelle
	if fenetre.x > 0 and fenetre.y > 0 and (absf(pixels.x) > fenetre.x * PIC_FENETRE or absf(pixels.y) > fenetre.y * PIC_FENETRE):
		return
	var reglages := get_node_or_null("/root/Commandes")
	var gain := SENSIBILITE * (float(reglages.sensibilite_souris) if reglages else 1.0)
	lacet = wrapf(lacet - pixels.x * gain, -PI, PI)
	tourner_tangage(-pixels.y * gain, absf(pixels.y * gain) > PIC_TANGAGE)

func tourner_tangage(angle: float, pic := false) -> void:
	if age_pic > DUREE_EXCES:
		tangage_libre = tangage
	if pic:
		age_pic = 0.0
	tangage_libre += angle
	if age_pic > DUREE_EXCES:
		tangage_libre = clampf(tangage_libre, -TANGAGE_MAX, TANGAGE_MAX)
	tangage = clampf(tangage_libre, -TANGAGE_MAX, TANGAGE_MAX)

func bloque() -> bool:
	var partie := gestionnaire.get_parent() if is_instance_valid(gestionnaire) else null
	var hud: Node = get_tree().get_first_node_in_group("hud_venerarbre")
	# get() direct : propriete() parcourt toute la liste des propriétés à chaque événement.
	var pause: Variant = hud.get("pause_menu") if is_instance_valid(hud) else null
	return get_tree().paused or (is_instance_valid(partie) and partie.get("phase") == "scores") or (is_instance_valid(pause) and pause.visible)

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
			tangage_libre = tangage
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
	var capture := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	age_capture = age_capture + delta if capture == capture_precedente else 0.0
	capture_precedente = capture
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
			tourner_tangage(-stick.y * delta * 2.4)
		var gauche := Vector2(Input.get_joy_axis(manette, JOY_AXIS_LEFT_X), Input.get_joy_axis(manette, JOY_AXIS_LEFT_Y))
		if gauche.length() > .2: marche = gauche
		tir = tir or Input.get_joy_axis(manette, JOY_AXIS_TRIGGER_RIGHT) > .3
		vise = vise or Input.get_joy_axis(manette, JOY_AXIS_TRIGGER_LEFT) > .3
	if is_instance_valid(tactile) and tactile.a_pied:
		marche += tactile.marche
		lacet -= tactile.regard.x * .003
		if tactile.regard.y: tourner_tangage(-tactile.regard.y * .003)
		tactile.regard = Vector2.ZERO
		tir = tir or "tir" in tactile.doigts.values()
		vise = vise or "vise" in tactile.doigts.values()
	# L'excès au-delà de la butée n'est gardé qu'un instant, puis oublié.
	age_pic += delta
	if age_pic > DUREE_EXCES:
		tangage_libre = tangage
	age_tir -= delta
	if tir and age_tir <= 0:
		age_tir = .1
		if is_instance_valid(fusil): fusil.tirer()
	actualiser_camera(delta)
	if mesure_visee:
		print("Visée image %d %.5f %.5f %.5f %.5f %d" % [Engine.get_process_frames(), camera.global_rotation.x, camera.global_rotation.y, tangage, lacet, int(tir)])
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
