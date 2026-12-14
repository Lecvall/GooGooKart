## Présentation locale uniquement : le gestionnaire reste autoritaire.
extends Node

const CommandesTactiles := preload("res://ui/hud/commandes_tactiles.gd")
const Venerarbre := preload("res://partie/venerarbre.gd")
const EffetTir := preload("res://effets/tir_venerarbre.gd")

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
var lacet := 0.0
var tangage := 0.0
var age_tir := 0.0
var dernier_rendu_tir_usec := 0
var rafale := false
var clic_avant_image := false
var clic_avant_physique := false
var tir_manette_tactile := false
var suspendu := false
var silhouette: Node3D
var silhouette_visible := true
## Banc navigateur : journalise la visée image par image (--mesure-visee).
var mesure_visee := "--mesure-visee" in OS.get_cmdline_user_args()
@onready var reglages := get_node_or_null("/root/Commandes")
var souris_web: JavaScriptObject
var rappel_clavier_web: JavaScriptObject

var reticule: Reticule
var survol := 0
var angles_precedents := Vector2.ZERO
var suivi := Vector2.ZERO

class Reticule extends Control:
	var cible := false
	var marqueur := 0.0

	func _process(delta: float) -> void:
		if marqueur > 0:
			marqueur -= delta
			queue_redraw()

	func _draw() -> void:
		var couleur := Color("#ff644c") if cible else Color.IVORY
		var contour := Color("#20333d")
		for sens: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
			draw_line(sens * 4, sens * 9, contour, 3, true)
			draw_line(sens * 4, sens * 8, couleur, 1, true)
		draw_circle(Vector2.ZERO, 1.4, contour, true, -1, true)
		draw_circle(Vector2.ZERO, .8, couleur, true, -1, true)
		if marqueur > 0:
			for i in 4:
				var axe := Vector2.RIGHT.rotated(PI / 4 + i * PI / 2)
				var rayon := 10.0 + 24.0 * marqueur
				draw_line(axe * rayon, axe * (rayon + 6), contour, 4, true)
				draw_line(axe * rayon, axe * (rayon + 6), Color("#ffef68"), 2, true)


func marquer_touche() -> void:
	if is_instance_valid(reticule):
		reticule.marqueur = .14
		reticule.queue_redraw()
		get_node("/root/Sons").jouer("tic", -2, 1.6)

func actualiser_survol() -> void:
	if not gestionnaire is Venerarbre:
		return
	var rayon: Dictionary = gestionnaire.tracer(multiplayer.get_unique_id(), camera.global_position, -camera.global_basis.z, false, false)
	suivi = Vector2.ZERO
	if rayon.id != 0:
		var vers: Vector3 = gestionnaire.cible(rayon.id) + Vector3.UP * .85 - camera.global_position
		var angles := Vector2(atan2(-vers.x, -vers.z), atan2(vers.y, Vector2(vers.x, vers.z).length()))
		if rayon.id == survol:
			suivi = Vector2(angle_difference(angles_precedents.x, angles.x), angles.y - angles_precedents.y)
		angles_precedents = angles
	survol = rayon.id
	if reticule.cible != (survol != 0):
		reticule.cible = survol != 0
		reticule.queue_redraw()

func viser_stick(stick: Vector2, delta: float) -> void:
	if stick.length() <= .2:
		return
	var mouvement := -stick * delta * 2.4
	if survol and reglages.aide_visee:
		mouvement = mouvement * .72 + (suivi * .18).limit_length(delta * .18)
	lacet += mouvement.x
	tangage += mouvement.y


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not gestionnaire:
		gestionnaire = get_parent()
	if OS.has_feature("web"):
		souris_web = JavaScriptBridge.get_interface("ggkVisee")
		if souris_web:
			rappel_clavier_web = JavaScriptBridge.create_callback(_traiter_touche_web)
			souris_web.clavier(rappel_clavier_web)
			mesure_visee = mesure_visee or souris_web.mesure
	if mesure_visee:
		RenderingServer.frame_pre_draw.connect(_mesurer_image)
		gestionnaire.tir_effectue.connect(func(id: int):
			if id == multiplayer.get_unique_id():
				print("Visée coup"))

func _traiter_touche_web(_arguments: Array) -> void:
	if gestionnaire.possede(multiplayer.get_unique_id()):
		DisplayServer.process_events()

func _mesurer_image() -> void:
	if not is_instance_valid(camera):
		return
	var vue := get_viewport().get_camera_3d()
	var pose := vue.get_camera_transform()
	var angles := pose.basis.get_euler()
	var commande: Dictionary = gestionnaire.commande_locale
	print("Visée image %d %.8f %.8f %d %d %.2f %d %d %.4f %.4f %.4f %d" % [Engine.get_process_frames(),
		angles.x, angles.y, int(commande.tir), int(commande.vise), vue.fov, int(vue == camera),
		int(suspendu), pose.origin.x, pose.origin.y, pose.origin.z, int(is_instance_valid(fusil) and fusil._eclair.is_visible_in_tree())])

func propriete(objet: Object, nom: String, defaut: Variant = null) -> Variant:
	if not is_instance_valid(objet):
		return defaut
	for fiche in objet.get_property_list():
		if fiche.name == nom:
			return objet.get(nom)
	return defaut

func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and OS.has_feature("web"):
		return
	if bloque():
		return
	if ev.is_action_pressed("p1_venerarbre") and not ev.is_echo():
		# Le navigateur exige une demande de capture pendant le geste utilisateur.
		if gestionnaire.has_method("possede") and gestionnaire.possede(multiplayer.get_unique_id()):
			if souris_web and ev is InputEventKey:
				if not reglages.souris_sans_verrou:
					souris_web.capturer()
			elif not OS.has_feature("web") and not CommandesTactiles.disponible():
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		gestionnaire.demander_activation()
		get_viewport().set_input_as_handled()
	if not camera or (ev is InputEventMouse and ev.device == InputEvent.DEVICE_ID_EMULATION):
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		clic_avant_image = souris_active()
		clic_avant_physique = clic_avant_image
	# Recapture après Échap ; un pointeur déjà verrouillé n'est jamais redemandé.
	if ev is InputEventMouseButton and not OS.has_feature("web") and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		viser_souris(ev.screen_relative)
	if ev.is_action("p1_objet") or ev.is_action("p1_retour"):
		Input.action_release("p1_objet")
		Input.action_release("p1_retour")
		get_viewport().set_input_as_handled()

## Applique tout de suite un mouvement de souris, sans lissage ni attente du tick.
func viser_souris(ecran: Vector2) -> void:
	viser_pixels(ecran / maxf(DisplayServer.screen_get_scale(), 1.0))

func viser_pixels(pixels: Vector2) -> void:
	var gain := SENSIBILITE * (float(reglages.sensibilite_souris) if reglages else 1.0)
	lacet -= pixels.x * gain
	tangage -= pixels.y * gain

func bloque() -> bool:
	var partie := gestionnaire.get_parent() if is_instance_valid(gestionnaire) else null
	return get_tree().paused or (is_instance_valid(partie) and (partie.get("commandes_locales_suspendues") or (partie.get("phase") == "scores" and not partie.get_node("Admin").valide)))

func suspendre() -> void:
	if suspendu:
		return
	clic_avant_image = false
	clic_avant_physique = false
	tir_manette_tactile = false
	rafale = false
	gestionnaire.commander_local(Vector2.ZERO, lacet, tangage, false, false)
	liberer_souris()
	if is_instance_valid(tactile):
		tactile._relacher()
	suspendu = true

func _process(delta: float) -> void:
	if not is_instance_valid(gestionnaire) or not gestionnaire.has_method("est_actif"):
		return
	var id := multiplayer.get_unique_id()
	var local: Node3D = gestionnaire.personnages.get(id)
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
			reticule = Reticule.new()
			camera.add_child(reticule)
			reticule.mouse_filter = Control.MOUSE_FILTER_IGNORE
			reticule.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
			lacet = float(propriete(personnage, "lacet", 0.0))
			tangage = float(propriete(personnage, "tangage", 0.0))
			var chemin := "res://effets/fusil_venerarbre.gd"
			if ResourceLoader.exists(chemin):
				fusil = load(chemin).new()
				# Vieillir l'éclair précédent avant le tir de cette image, même à moins de 12 FPS.
				fusil.process_priority = process_priority - 1
				camera.add_child(fusil)
				fusil.position = Vector3(.35, -.275, -.66)
				fusil.configurer(true)
			if souris_web:
				souris_web.activer(true, not CommandesTactiles.disponible(), reglages.souris_sans_verrou)
			elif not OS.has_feature("web") and not is_instance_valid(tactile) and not CommandesTactiles.disponible():
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif camera:
		_sortir()
		return
	if not camera:
		return
	if bloque():
		suspendre()
		return
	var souris_capturee := not OS.has_feature("web")
	if souris_web:
		if suspendu:
			souris_web.activer(true, not CommandesTactiles.disponible(), reglages.souris_sans_verrou)
		var mouvement = souris_web.lire()
		souris_capturee = mouvement != null
		if souris_capturee:
			viser_pixels(Vector2(mouvement[0], mouvement[1]))
	suspendu = false
	Input.action_release("p1_objet")
	Input.action_release("p1_retour")
	var marche := Vector2(force_clavier("p1_droite") - force_clavier("p1_gauche"), force_clavier("p1_freiner") - force_clavier("p1_accelerer"))
	var saut := Input.is_physical_key_pressed(KEY_SPACE)
	var course := Input.is_physical_key_pressed(KEY_SHIFT)
	var tir := souris_capturee and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or clic_avant_image)
	clic_avant_image = false
	tir_manette_tactile = false
	var vise := souris_capturee and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	for manette in manettes_connectees():
		saut = saut or Input.is_joy_button_pressed(manette, JOY_BUTTON_A)
		course = course or Input.is_joy_button_pressed(manette, JOY_BUTTON_LEFT_STICK)
		var stick := Vector2(Input.get_joy_axis(manette, JOY_AXIS_RIGHT_X), Input.get_joy_axis(manette, JOY_AXIS_RIGHT_Y))
		viser_stick(stick, delta)
		var gauche := Vector2(Input.get_joy_axis(manette, JOY_AXIS_LEFT_X), Input.get_joy_axis(manette, JOY_AXIS_LEFT_Y))
		if gauche.length() > .2: marche = gauche
		tir_manette_tactile = tir_manette_tactile or Input.get_joy_axis(manette, JOY_AXIS_TRIGGER_RIGHT) > .3
		vise = vise or Input.get_joy_axis(manette, JOY_AXIS_TRIGGER_LEFT) > .3
	if is_instance_valid(tactile) and tactile.a_pied:
		marche += tactile.marche
		saut = saut or "saut" in tactile.doigts.values()
		course = course or "course" in tactile.doigts.values()
		lacet -= tactile.regard.x * .003
		tangage -= tactile.regard.y * .003
		tactile.regard = Vector2.ZERO
		tir_manette_tactile = tir_manette_tactile or "tir" in tactile.doigts.values()
		vise = vise or "vise" in tactile.doigts.values()
	tir = tir or tir_manette_tactile
	# Une seule butée par image, après toutes les entrées de regard.
	lacet = wrapf(lacet, -PI, PI)
	tangage = clampf(tangage, -TANGAGE_MAX, TANGAGE_MAX)
	actualiser_camera(delta)
	actualiser_survol()
	camera.fov = move_toward(camera.fov, 45.0 if vise else 75.0, delta * 180)
	if is_instance_valid(fusil):
		fusil.viser(vise)
		fusil.marcher(marche.limit_length().length(), delta)
	age_tir -= delai_rendu_tir(delta)
	if tir and age_tir <= 0.000001 and is_instance_valid(fusil):
		# Un nouvel appui part maintenant. Une rafale garde sa cadence entre deux rendus.
		if not rafale:
			age_tir = 0.0
		while age_tir <= 0.000001:
			presenter_tir()
			age_tir += Venerarbre.CADENCE
	rafale = tir
	# Échantillonnage à chaque image ; le gestionnaire cadence seul le réseau.
	gestionnaire.commander_local(marche.limit_length(), lacet, tangage, tir, vise, course, saut)

func delai_rendu_tir(delta: float) -> float:
	if not OS.has_feature("web"):
		return delta
	# Le delta de simulation Web est plafonné quand le rendu ralentit.
	var maintenant := Time.get_ticks_usec()
	if dernier_rendu_tir_usec:
		var ecoule := (maintenant - dernier_rendu_tir_usec) / 1000000.0
		if ecoule < Venerarbre.DUREE:
			delta = ecoule
	dernier_rendu_tir_usec = maintenant
	return delta

func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("web"):
		rafale = false
		clic_avant_image = false
		clic_avant_physique = false
		dernier_rendu_tir_usec = 0

func presenter_tir() -> void:
	fusil.tirer()
	if DisplayServer.get_name() != "headless":
		var effet := EffetTir.new()
		gestionnaire.add_child(effet)
		var fin := camera.global_position - camera.global_basis.z * Venerarbre.PORTEE
		effet.configurer(fusil.bouche(), fin, false, true)

func tir_au_pas() -> bool:
	# Plusieurs pas physiques peuvent précéder le prochain rendu. Consommer le clic bref
	# une fois et relire le bouton pour les rafales, y compris si le relâchement est déjà arrivé.
	var souris := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or clic_avant_physique
	clic_avant_physique = false
	return not bloque() and (tir_manette_tactile or (souris and souris_active()))

func souris_active() -> bool:
	return not OS.has_feature("web") or (souris_web and souris_web.active())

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

func liberer_souris() -> void:
	if souris_web:
		souris_web.activer(false, false)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _sortir() -> void:
	if is_instance_valid(tactile): tactile._relacher()
	if is_instance_valid(camera):
		camera.queue_free()
		liberer_souris()
	if is_instance_valid(silhouette): silhouette.visible = silhouette_visible
	silhouette = null
	age_tir = 0.0
	dernier_rendu_tir_usec = 0
	rafale = false
	clic_avant_image = false
	clic_avant_physique = false
	tir_manette_tactile = false
	if souris_web:
		suspendu = false
	survol = 0
	suivi = Vector2.ZERO
	reticule = null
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
	# La scène peut fermer pendant que le serveur traite la demande d'activation.
	if souris_web:
		souris_web.clavier(null)
		if not is_instance_valid(camera):
			souris_web.activer(false, false)
	_sortir()
