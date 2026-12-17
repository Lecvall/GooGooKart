## Menu commun aux commandes tactiles, au clavier et à la manette.
extends Control

# Même catalogue de commandes que les paramètres de l’accueil.
const ACTIONS := preload("res://ui/grille_depart.gd").ACTIONS
const SAPIN := Color("#173934")
const CREME := Color("#fff4d7")
const CITRON := Color("#d6ff4b")
const POLICE := preload("res://ui/polices/titre.tres")
var vue := ScrollContainer.new()
var titre_page := Label.new()
var animation: Tween
var hud: CanvasLayer
var liste: VBoxContainer
var navigation := preload("res://ui/navigation_menu.gd").new()
var retour := ""
var capture := ""
var boutons_actions := {}

var habillage: Control
var page: Control
var boutons_onglets := {}
var onglet_options := ""
var modal: Control
var tactile := false
var manette := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	habillage = preload("res://ui/refonte/en_jeu/pause.gd").new()
	habillage.menu = self
	add_child(habillage)
	habillage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func boite(couleur: Color, rayon: int, marge := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = couleur
	style.set_corner_radius_all(rayon)
	for cote in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(cote, marge)
	return style

func vider(titre: String, hauteur: int, largeur := 536) -> void:
	capture = ""
	boutons_actions.clear()
	for enfant in liste.get_children():
		liste.remove_child(enfant)
		enfant.queue_free()
	if page:
		remove_child(page)
		page.queue_free()
		page = null
		boutons_onglets.clear()
	habillage.show()
	habillage.cadre.show()
	habillage.voile.show()
	habillage.get_node("FondRefonte").hide()
	titre_page.text = titre
	habillage.adapter.call_deferred()
	vue.scroll_vertical = 0

func bouton(texte: String, rappel: Callable, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = "Quitter la partie" if texte == "Se déconnecter" else texte
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 70
	b.add_theme_font_override("font", POLICE)
	b.add_theme_font_size_override("font_size", 28)
	for etat in ["normal", "hover", "pressed", "focus"]:
		var actif: bool = etat != "normal"
		var style := boite(CITRON if actif else Color("082e2bf5"), 23)
		style.content_margin_left = 103
		style.border_color = Color("99dfc6aa") if not actif else CITRON
		style.set_border_width_all(2)
		style.shadow_color = Color("00191999")
		style.shadow_offset = Vector2(0, 6)
		style.shadow_size = 4
		b.add_theme_stylebox_override(etat, style)
		var suffixe: String = "" if not actif else "_" + etat
		b.add_theme_color_override("font" + suffixe + "_color", SAPIN if actif else CREME)
		b.add_theme_color_override("icon" + ("_normal" if not actif else suffixe) + "_color", SAPIN if actif else CREME)
	habillage.decorer(b, texte)
	(parent if parent else liste).add_child(b)
	b.pressed.connect(rappel)
	return b

func basculer(ouvert: bool) -> void:
	_fermer_confirmation()
	visible = ouvert
	hud.get_node("Interface/Grille").visible = not ouvert and hud.partie.revue.is_empty()
	hud.panneau_arbre.visible = false
	hud.partie.basculer_pause(ouvert)
	if hud.touches:
		hud.touches.visible = not ouvert
	if ouvert:
		move_to_front()
		if animation:
			animation.kill()
		modulate.a = .4
		animation = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		animation.tween_property(self, "modulate:a", 1.0, .14)
		accueil()

func accueil(cible := "") -> void:
	retour = ""
	if not hud.partie.revue.is_empty():
		_accueil_revue(cible)
		return
	var redemarrage: bool = hud.partie.course != null and hud.partie.course.peut_recommencer()
	vider("Pause" if hud.partie.solo else "Menu de partie", 382 if redemarrage else 304)
	var reprendre := bouton("Reprendre", basculer.bind(false))
	var parametres := bouton("Paramètres", options)
	if redemarrage:
		bouton("Recommencer la course", hud.partie.recommencer_speedrun)
	bouton("Replacer le kart", func():
		basculer(false)
		Input.action_press("p1_retour")
		await get_tree().physics_frame
		await get_tree().physics_frame
		Input.action_release("p1_retour"))
	var quitter := bouton("Se déconnecter", confirmer)
	{"Paramètres":parametres, "Se déconnecter":quitter}.get(cible, reprendre).grab_focus()

## La revue n'a pas de kart à conduire : ni replacement, ni relance Speedrun.
func _accueil_revue(cible := "") -> void:
	vider("Revue", 304)
	var reprendre := bouton("Reprendre", basculer.bind(false))
	var parametres := bouton("Paramètres", options)
	bouton("Revoir depuis le départ", func():
		basculer(false)
		hud.partie.revoir.emit())
	var quitter := bouton("Quitter la revue", func():
		basculer(false)
		hud.quitter.emit())
	{"Paramètres":parametres, "Se déconnecter":quitter}.get(cible, reprendre).grab_focus()

func confirmer() -> void:
	if modal: return
	if page: accueil("Se déconnecter")
	var style := preload("res://ui/refonte/en_jeu/style.gd")
	modal = ColorRect.new()
	modal.color = Color("021b20ae")
	preload("res://ui/refonte/depart/rappel.gd").flouter(modal)
	add_child(modal)
	modal.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var carte := style.panneau(modal, Color("092e29"), 32, Color("a6ddc9"))
	carte.get_theme_stylebox("panel").set_border_width_all(4)
	var titre := style.texte(carte, 49)
	titre.text = "Quitter la partie ?"
	style.placer(titre, 42, 34, 810, 77)
	var info := style.texte(carte, 30)
	info.text = "Vous quitterez le serveur et reviendrez à l’accueil."
	style.placer(info, 42, 126, 815, 58)
	var annuler := style.bouton(carte, "Annuler", _fermer_confirmation)
	var quitter := style.bouton(carte, "Quitter", func():
		basculer(false)
		hud.quitter.emit())
	for b in [annuler, quitter]:
		b.add_theme_font_size_override("font_size", 32)
		b.add_theme_stylebox_override("normal", style.boite(Color("092e29"), 23, Color("497769")))
		if not hud.touches:
			b.add_child(preload("res://ui/refonte/depart/rappel.gd").new(b == quitter, false, true))
		b.mouse_entered.connect(b.grab_focus)
		style.placer(b, 42 if b == annuler else 458, 208, 394, 96)
	annuler.focus_next = annuler.get_path_to(quitter)
	annuler.focus_previous = annuler.focus_next
	quitter.focus_next = quitter.get_path_to(annuler)
	quitter.focus_previous = quitter.focus_next
	modal.resized.connect(_centrer_confirmation)
	_centrer_confirmation()
	annuler.grab_focus()

func _centrer_confirmation() -> void:
	if not modal: return
	var e := minf(size.x / 1688, size.y / 780) if hud.touches else minf(size.x / 1920, size.y / 1080)
	var carte := modal.get_child(0) as Control
	carte.size = Vector2(894, 348)
	carte.scale = Vector2.ONE * e
	carte.position = (size - carte.size * e) / 2

func _fermer_confirmation() -> void:
	if not modal: return
	remove_child(modal)
	modal.queue_free()
	modal = null
	if liste.get_child_count(): liste.get_child(-1).grab_focus()

## Le même écran et les mêmes réglages sont accessibles depuis l’accueil et la pause.
func options() -> void:
	vider("Paramètres", 0)
	retour = "Paramètres"
	habillage.cadre.hide()
	habillage.voile.hide()
	habillage.get_node("FondRefonte").show()
	tactile = hud.touches != null
	page = preload("res://ui/refonte/personnel/options.gd").new()
	add_child(page)
	page.installer(self, "commandes", true)
	_adapter_options()
	if not resized.is_connected(_adapter_options):
		resized.connect(_adapter_options)

func _adapter_options() -> void:
	if not page: return
	var zone := preload("res://ui/hud/commandes_tactiles.gd").zone_sure(size)
	var e := minf(zone.size.x / 1152, zone.size.y / 648)
	page.scale = Vector2.ONE * e
	page.size.y = maxf(648, zone.size.y / e)
	page.position = zone.get_center() - page.size * e / 2

func _capturer(action: String) -> void:
	capture = action
	boutons_actions[action].text = "Appuyez sur une touche…"

func _input(ev: InputEvent) -> void:
	preload("res://ui/refonte/depart/rappel.gd").observer(ev)
	if not is_visible_in_tree():
		return
	if ev is InputEventJoypadButton or ev is InputEventMouseButton or ev is InputEventKey:
		manette = ev is InputEventJoypadButton
	if modal and ev.is_pressed() and not ev.is_echo() and ((ev is InputEventKey and ev.is_action_pressed("p1_quitter")) or (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_B)):
		get_viewport().set_input_as_handled()
		_fermer_confirmation()
		return
	if page and capture.is_empty() and ev.is_action_pressed("p1_quitter") and ev is InputEventKey:
		get_viewport().set_input_as_handled()
		accueil("Paramètres")
		return
	if capture.is_empty() and navigation.traiter(modal if modal else (page if page else liste), ev):
		get_viewport().set_input_as_handled()
		return
	if not ev.is_pressed() or ev.is_echo():
		return
	if capture.is_empty():
		if ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_B:
			get_viewport().set_input_as_handled()
			if retour.is_empty():
				basculer(false)
			else:
				accueil(retour)
			return
		# Godot fournit les directions de manette dans ui_*, mais pas le bouton A.
		var focus := get_viewport().gui_get_focus_owner()
		if ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_A and focus is Button and is_ancestor_of(focus):
			get_viewport().set_input_as_handled()
			if not focus.disabled:
				if focus.toggle_mode:
					focus.button_pressed = not focus.button_pressed
				focus.pressed.emit()
		return
	if ev.is_action("p1_quitter") or ev is InputEventKey or ev is InputEventJoypadButton or (ev is InputEventJoypadMotion and absf(ev.axis_value) > .7):
		if not ev.is_action("p1_quitter"):
			Commandes.changer(capture, ev)
		for action: String in boutons_actions:
			boutons_actions[action].text = Commandes.texte(action)
		capture = ""
	get_viewport().set_input_as_handled()

func legende(texte: String, parent: Control) -> Label:
	var label := Label.new()
	label.text = texte
	label.add_theme_font_override("font", POLICE)
	label.add_theme_font_size_override("font_size", 21)
	label.add_theme_color_override("font_color", CREME)
	parent.add_child(label)
	return label
