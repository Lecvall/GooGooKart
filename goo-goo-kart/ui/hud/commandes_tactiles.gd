## Le joystick garde son doigt jusqu’au relâchement, même hors du disque.
extends Control

signal menu_bascule(ouvert: bool)
signal quitter

const POLICE := preload("res://ui/polices/titre.tres")
const CITRON := Color("#d6ff4b")
const RAYON_SOCLE := 54.0
const COURSE_LEVIER := 35.0
const ZONE_MORTE := 0.13
const NOMS := {
	"p1_deraper": "Déraper", "p1_objet": "Objet", "googoo_time": "Pouvoir",
	"p1_tableau_scores": "Scores", "menu": "Pause", "reprendre": "Reprendre",
	"p1_venerarbre": "Vénérarbre", "tir": "Tirer", "vise": "Viser", "saut": "Sauter", "course": "Courir",
	"replacer": "Replacer le kart", "quitter": "Quitter la partie"
}

var a_pied := false
var charge_arbre := false
var marche := Vector2.ZERO
var regard := Vector2.ZERO
var doigt_visee := -1
var zones := {}
var doigts := {}
var centre_joystick := Vector2.ZERO
var levier := Vector2.ZERO
var doigt_joystick := -1
var direction_tenue: StringName
var traction_tenue: StringName
var echelle := 1.0
var menu_ouvert := false
var solo := false
var fin := false
var replacement_en_cours := false
var visee_aerienne := false
var habillage_refonte := true

static func disponible() -> bool:
	if OS.has_feature("web"):
		return JavaScriptBridge.eval("navigator.maxTouchPoints > 0 && matchMedia('(pointer: coarse)').matches")
	return DisplayServer.is_touchscreen_available()

## Les marges du navigateur sont des fractions du canevas, indépendantes du DPR.
static func zone_sure(taille: Vector2) -> Rect2:
	if OS.has_feature("web"):
		var marges = JavaScriptBridge.eval("window.ggkMarges?.() || '0,0,0,0'")
		var m := str(marges).split_floats(",")
		if m.size() == 4:
			return Rect2(taille * Vector2(m[0], m[1]), taille * Vector2(1-m[0]-m[2], 1-m[1]-m[3]))
	return Rect2(Vector2.ZERO, taille)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	focus_mode = Control.FOCUS_NONE
	resized.connect(_adapter)
	_adapter()

func _adapter() -> void:
	_relacher()
	zones.clear()
	echelle = minf(size.x / 760.0, size.y / 390.0)
	if echelle <= 0:
		return
	var cadre := size / echelle
	var x := cadre.x
	var y := cadre.y
	if menu_ouvert:
		zones.reprendre = Rect2(x/2-110, y/2-42, 220, 48)
		if not fin:
			zones.replacer = Rect2(x/2-110, y/2+12, 220, 48)
		zones.quitter = Rect2(x/2-110, y/2+(66 if not fin else 12), 220, 48)
	else:
		zones.menu = Rect2(x-58, 12, 46, 44)
		if not visee_aerienne:
			zones.p1_tableau_scores = Rect2(x-145, 12, 78, 44)
		if not fin and not visee_aerienne:
			centre_joystick = Vector2(70, y-68)
			zones.googoo_time = Rect2(x-222, y-94, 92, 78)
			zones.p1_objet = Rect2(x-116, y-116, 104, 100)
			zones.p1_deraper = Rect2(x-116, y-208, 104, 78)
			if a_pied:
				zones.erase("p1_objet")
				zones.erase("p1_deraper")
				zones.erase("googoo_time")
				zones.tir = Rect2(x-116, y-116, 104, 100)
				zones.vise = Rect2(x-116, y-208, 104, 78)
				zones.saut = Rect2(x-222, y-94, 92, 78)
				zones.course = Rect2(138, y-145, 78, 70)
			if charge_arbre:
				zones.p1_venerarbre = Rect2(x-330, y-94, 100, 78)
	queue_redraw()

func afficher_fin(valeur: bool) -> void:
	if fin != valeur:
		fin = valeur
		_adapter()

func afficher_visee(valeur: bool) -> void:
	if visee_aerienne != valeur:
		visee_aerienne = valeur
		_adapter()

func _draw() -> void:
	if echelle <= 0:
		return
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * echelle)
	if menu_ouvert:
		draw_rect(Rect2(Vector2.ZERO, size/echelle), Color("#09251fea"))
		var titre := "Pause" if solo else "Menu de partie"
		draw_string(POLICE, Vector2(0, size.y/echelle/2-60), titre, HORIZONTAL_ALIGNMENT_CENTER, size.x/echelle, 28, CITRON)
	elif not fin and not visee_aerienne:
		_dessiner_joystick()
	for action: String in zones:
		if habillage_refonte and not a_pied and not visee_aerienne and action in ["p1_objet", "googoo_time"]:
			continue
		var rect: Rect2 = zones[action]
		var actif := action in doigts.values()
		var couleur := CITRON if actif else Color("#163f38c9")
		var bord := CITRON if action == "p1_objet" or actif else Color("#b2e0caba")
		var style := StyleBoxFlat.new()
		style.bg_color = couleur
		style.border_color = bord
		style.set_border_width_all(2)
		style.set_corner_radius_all(48)
		draw_style_box(style, rect)
		if action == "menu":
			for dx in [-5, 3]:
				draw_rect(Rect2(rect.get_center() + Vector2(dx, -6), Vector2(3, 12)), Color("#fff4d7"))
			continue
		var taille := 20 if action == "p1_objet" or menu_ouvert else 15
		var ligne := rect.get_center().y + (POLICE.get_ascent(taille)-POLICE.get_descent(taille))/2
		draw_string(POLICE, Vector2(rect.position.x, ligne), NOMS[action], HORIZONTAL_ALIGNMENT_CENTER,
			rect.size.x, taille, Color("#173934") if actif else Color("#fff4d7"))

func _dessiner_joystick() -> void:
	var bord := Color("#b2e0caba")
	draw_circle(centre_joystick, RAYON_SOCLE, Color("#163f38af"), true, -1, true)
	draw_arc(centre_joystick, RAYON_SOCLE, 0, TAU, 72, bord, 2, true)
	draw_line(centre_joystick-Vector2(45, 0), centre_joystick+Vector2(45, 0), Color("#b2e0ca73"), 3, true)
	draw_line(centre_joystick-Vector2(0, 45), centre_joystick+Vector2(0, 45), Color("#b2e0ca73"), 3, true)
	var poignee := centre_joystick + levier * COURSE_LEVIER
	var couleur := CITRON if doigt_joystick >= 0 else Color("#c8e7dd")
	draw_circle(poignee, 21, Color("#163f38"), true, -1, true)
	draw_circle(poignee, 18, couleur, true, -1, true)
	draw_circle(poignee, 6, Color("#397260"), true, -1, true)

func _orienter(deplacement: Vector2) -> void:
	if a_pied:
		levier = (deplacement / COURSE_LEVIER).limit_length()
		marche = levier
		queue_redraw()
		return
	levier = (deplacement / COURSE_LEVIER).limit_length(1.0)
	var force := clampf(inverse_lerp(ZONE_MORTE, 1, absf(levier.x)), 0, 1)
	var action: StringName = &""
	if force > 0:
		action = &"p1_gauche" if levier.x < 0 else &"p1_droite"
	if direction_tenue != action and not direction_tenue.is_empty():
		Input.action_release(direction_tenue)
	direction_tenue = action
	if not action.is_empty():
		Input.action_press(action, force)
	# La physique existante freine puis recule avec p1_freiner.
	var traction := clampf(inverse_lerp(ZONE_MORTE, 1, absf(levier.y)), 0, 1)
	var action_traction: StringName = &""
	if traction > 0:
		action_traction = &"p1_accelerer" if levier.y < 0 else &"p1_freiner"
	if traction_tenue != action_traction and not traction_tenue.is_empty():
		Input.action_release(traction_tenue)
		# Sans stick droit, tirer le levier vers soi vise aussi derrière.
		if traction_tenue == &"p1_freiner":
			Input.action_release(&"p1_viser_arriere")
	traction_tenue = action_traction
	if not action_traction.is_empty():
		Input.action_press(action_traction, traction)
	if action_traction == &"p1_freiner":
		Input.action_press(&"p1_viser_arriere")
	queue_redraw()

func _zone(point: Vector2) -> String:
	for action: String in zones:
		if zones[action].has_point(point):
			return action
	return ""

func _commande(action: String, appui: bool) -> void:
	if not InputMap.has_action(action):
		return
	if appui:
		Input.action_press(action)
	else:
		Input.action_release(action)
	# L'état reste pressé jusqu'au retrait du dernier doigt : le mortier charge aussi au tactile.
	# Le pouvoir écoute les événements, la conduite lit l'état dans PlayerKartInput.
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = appui
	get_viewport().push_input(ev, true)

func _affecter(index: int, action: String) -> void:
	var avant: String = doigts.get(index, "")
	if avant == action:
		return
	doigts.erase(index)
	if not avant.is_empty() and avant not in doigts.values():
		_commande(avant, false)
	if not action.is_empty():
		var deja := action in doigts.values()
		doigts[index] = action
		if not deja:
			_commande(action, true)
	queue_redraw()

func _relacher() -> void:
	marche = Vector2.ZERO
	regard = Vector2.ZERO
	doigt_visee = -1
	if doigt_joystick >= 0:
		doigt_joystick = -1
		_orienter(Vector2.ZERO)
	for index: int in doigts.keys():
		_affecter(index, "")

func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_APPLICATION_FOCUS_OUT or quoi == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_relacher()

func _exit_tree() -> void:
	_relacher()
	if replacement_en_cours:
		Input.action_release("p1_retour")

func _input(ev: InputEvent) -> void:
	if echelle <= 0 or not (ev is InputEventScreenTouch or ev is InputEventScreenDrag):
		return
	if not is_visible_in_tree():
		# Un écran ouvert sous un doigt déjà posé (Scores maintenu) ne doit pas bloquer la commande.
		if ev is InputEventScreenTouch and not ev.pressed:
			if ev.index == doigt_joystick:
				doigt_joystick = -1
				_orienter(Vector2.ZERO)
			elif ev.index == doigt_visee:
				doigt_visee = -1
			_affecter(ev.index, "")
		return
	var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * ev.position / echelle
	if ev.index == doigt_joystick:
		if ev is InputEventScreenDrag:
			_orienter(point - centre_joystick)
		else:
			doigt_joystick = -1
			_orienter(Vector2.ZERO)
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventScreenTouch and ev.pressed and not ev.canceled and not menu_ouvert and not fin and not visee_aerienne:
		if point.distance_to(centre_joystick) <= RAYON_SOCLE + 5:
			if doigt_joystick < 0:
				doigt_joystick = ev.index
				_orienter(point - centre_joystick)
			get_viewport().set_input_as_handled()
			return
	if ev.index == doigt_visee:
		if ev is InputEventScreenDrag:
			regard += ev.relative
		else:
			doigt_visee = -1
		get_viewport().set_input_as_handled()
		return
	var action := _zone(point)
	if a_pied and not fin and not menu_ouvert and action.is_empty() and ev is InputEventScreenTouch and ev.pressed and not ev.canceled:
		doigt_visee = ev.index
		get_viewport().set_input_as_handled()
		return
	var avant: String = doigts.get(ev.index, "")
	if ev is InputEventScreenDrag:
		if not avant.is_empty() and not zones[avant].grow(7).has_point(point):
			_affecter(ev.index, "")
	elif ev.pressed and not ev.canceled:
		_affecter(ev.index, action)
	elif not avant.is_empty():
		_affecter(ev.index, "")
		if not ev.canceled and avant == action:
			match action:
				"menu", "reprendre", "replacer":
					menu_ouvert = not menu_ouvert
					menu_bascule.emit(menu_ouvert)
					_adapter()
					if action == "replacer":
						_replacer()
				"quitter":
					menu_bascule.emit(false)
					quitter.emit()
	if not action.is_empty() or not avant.is_empty() or menu_ouvert:
		get_viewport().set_input_as_handled()

func _replacer() -> void:
	# La simulation reprend avant de lire l'appui au prochain tick.
	replacement_en_cours = true
	_commande("p1_retour", true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_commande("p1_retour", false)
	replacement_en_cours = false

func configurer_arbre(actif: bool, charge: bool) -> void:
	if a_pied != actif or charge_arbre != charge:
		_relacher()
		a_pied = actif
		charge_arbre = charge
		_adapter()

func _process(_delta: float) -> void:
	if not is_visible_in_tree() or get_tree().paused:
		_relacher()
