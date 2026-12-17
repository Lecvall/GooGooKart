## Studio de Rémy et de DJ Alpinus. Même clavier que l'atelier GooGoo.
extends Control

const MODES := ["T-pose", "Marche", "Conduite", "Gauche", "Droite"]
const MENTHE := Color("78f3ba")
const NUIT := Color("122235")
const JAUNE := Color("ffce56")

var titre: String
var cadrage: float
var taille_tete: float

@onready var camera: Camera3D = $Camera
@onready var lecteur: AnimationPlayer = $Pilote/AnimationPlayer
@onready var pilote: Skeleton3D = $Pilote.find_child("Skeleton3D", true, false)
@onready var conducteur: Node3D = $Kart/Body/Driver
@onready var commandes: VBoxContainer = $Outils

var mode := 0
var angle := 0.0
var hauteur := 0.06
var zoom := 1.0
var virage := 0.0
var boutons: Array[Button] = []
var squelette: Button
var carrosserie: Button


func _ready() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	_texte(titre, 26, Color.WHITE)
	_texte("ATELIER  3D", 13, MENTHE)
	_espace()
	for i in MODES.size():
		var bouton := _bouton("  %d    %s" % [i+1, MODES[i]])
		bouton.pressed.connect(choisir.bind(i))
		boutons.append(bouton)
	_espace()
	squelette = _bouton("  S    Squelette")
	squelette.toggled.connect(func(_actif): queue_redraw())
	carrosserie = _bouton("  K    Kart")
	carrosserie.button_pressed = true
	carrosserie.toggled.connect(_montrer_kart)
	_espace()
	_texte("Glisser pour tourner", 14)
	_texte("Molette pour zoomer", 14)
	_texte("Espace pour figer", 14)
	_texte("R pour recadrer", 14)
	resized.connect(_cadrer)
	choisir(0)


func _texte(texte: String, taille: int, couleur := Color("aec5dc")) -> void:
	var label := Label.new()
	label.text = texte
	label.add_theme_font_override("font", preload("res://ui/polices/gras.tres"))
	label.add_theme_font_size_override("font_size", taille)
	label.add_theme_color_override("font_color", couleur)
	commandes.add_child(label)


func _espace() -> void:
	var vide := Control.new()
	vide.custom_minimum_size.y = 5
	commandes.add_child(vide)


func _bouton(texte: String) -> Button:
	var b := Button.new()
	b.text = texte
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(156, 35)
	b.add_theme_font_override("font", preload("res://ui/polices/gras.tres"))
	b.add_theme_font_size_override("font_size", 16)
	for etat in ["normal", "hover", "pressed", "hover_pressed"]:
		var actif: bool = etat.ends_with("pressed")
		var style := StyleBoxFlat.new()
		style.bg_color = MENTHE if actif else (Color("345068") if etat == "hover" else Color("21364a"))
		style.set_corner_radius_all(7)
		b.add_theme_stylebox_override(etat, style)
		var suffixe: String = "" if etat == "normal" else "_" + etat
		b.add_theme_color_override("font%s_color" % suffixe, NUIT if actif else Color.WHITE)
	commandes.add_child(b)
	return b


func choisir(indice: int) -> void:
	mode = indice
	for i in boutons.size():
		boutons[i].button_pressed = i == mode
	$Pilote.visible = mode < 2
	$Kart.visible = mode >= 2
	carrosserie.visible = mode >= 2
	$Sol.mesh.material.set_shader_parameter("rayon", 1.2 if mode >= 2 else .5)
	lecteur.speed_scale = 1
	conducteur.set_process(true)
	lecteur.stop()
	pilote.reset_bone_poses()
	if mode == 1:
		lecteur.play(&"Marche")
	virage = 0
	_orienter()
	_recadrer()


func _montrer_kart(oui: bool) -> void:
	$Kart/Body/Carrosserie.visible = oui
	$Kart/Body/ReposePieds.visible = oui
	if $Kart/Body.has_node("Medaillon"):
		$Kart/Body/Medaillon.visible = oui
	for roue in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		$Kart.get_node(roue).visible = oui
	_cadrer()


func _recadrer() -> void:
	angle = [0.0, 0.72, -0.85, 0.63, -0.63][mode]
	hauteur = 0.28 if mode >= 2 else 0.10
	zoom = 1
	_cadrer()


func _cadrer() -> void:
	var cible := Vector3(0, .73 if mode < 2 else .70, 0)
	var distance := 2.1 if mode >= 2 else cadrage
	if mode >= 2 and not carrosserie.button_pressed:
		cible = Vector3(0, .885, .025)
		distance = 1.34
	var direction := Vector3.FORWARD.rotated(Vector3.RIGHT, hauteur).rotated(Vector3.UP, angle)
	camera.position = cible + direction*4.0
	camera.look_at(cible)
	camera.size = distance * zoom * maxf(1, 1.25 * size.y / maxf(size.x, 1))
	camera.h_offset = -camera.size * 90 / maxf(size.y, 1)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
		angle -= ev.relative.x * .01
		hauteur = clampf(hauteur + ev.relative.y * .008, -.02, 1.45)
		_cadrer()
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(zoom * (.9 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.11), .4, 1.7)
			_cadrer()


func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.is_pressed() or ev.is_echo():
		return
	match ev.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			choisir(ev.keycode - KEY_1)
		KEY_S:
			squelette.button_pressed = not squelette.button_pressed
		KEY_K:
			carrosserie.button_pressed = not carrosserie.button_pressed
		KEY_SPACE:
			lecteur.speed_scale = 1.0 - lecteur.speed_scale
			conducteur.set_process(lecteur.speed_scale > 0)
		KEY_R:
			_recadrer()


func _process(delta: float) -> void:
	if mode >= 2:
		var cible := 1.0 if mode == 3 else (-1.0 if mode == 4 else 0.0)
		virage = move_toward(virage, cible, delta * lecteur.speed_scale * 1.8)
		_orienter()
	if squelette.button_pressed:
		queue_redraw()


func _orienter() -> void:
	conducteur.rotation.z = deg_to_rad(10) * virage
	$Kart/Body/Driver/Head.rotation.y = deg_to_rad(35) * virage
	$Kart/WheelFL.rotation.y = deg_to_rad(22) * virage
	$Kart/WheelFR.rotation.y = deg_to_rad(22) * virage


func _draw() -> void:
	# Projection des articulations réelles, sans les os auxiliaires superposés.
	if not squelette or not squelette.button_pressed:
		return
	var rig: Skeleton3D = pilote if mode < 2 else conducteur.squelette
	var points := {}
	for i in rig.get_bone_count():
		var pose := rig.global_transform * rig.get_bone_global_pose(i)
		var nom := String(rig.get_bone_name(i))
		points[nom] = camera.unproject_position(pose.origin)
		var longueur := .0
		if nom == "Tete":
			longueur = taille_tete
		elif nom.begins_with("Main"):
			longueur = .09
		elif nom.begins_with("Pied"):
			longueur = .16
		if longueur:
			points[nom+"Fin"] = camera.unproject_position(pose.origin + pose.basis.y*longueur)
	_chaine(points, ["Bassin","Cou","Tete","TeteFin"], MENTHE)
	if points.has("Queue1"):
		_chaine(points, ["Bassin","Queue1","Queue2","Queue3"], JAUNE)
	for cote in [".L", ".R"]:
		var couleur := JAUNE if cote == ".L" else MENTHE
		_chaine(points, ["Cou","Bras"+cote,"AvantBras"+cote,"Main"+cote,"Main"+cote+"Fin"], couleur)
		_chaine(points, ["Bassin","Cuisse"+cote,"Tibia"+cote,"Pied"+cote,"Pied"+cote+"Fin"], couleur)


func _chaine(points: Dictionary, noms: Array, couleur: Color) -> void:
	var ligne := PackedVector2Array()
	for nom in noms:
		ligne.append(points[nom])
	draw_polyline(ligne, NUIT, 8, true)
	draw_polyline(ligne, couleur, 4, true)
	for p in ligne:
		draw_circle(p, 7, NUIT, true, -1, true)
		draw_circle(p, 4, couleur, true, -1, true)
