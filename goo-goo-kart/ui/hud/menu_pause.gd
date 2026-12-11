## Menu commun aux commandes tactiles, au clavier et à la manette.
extends Control

var hud: CanvasLayer
var liste: VBoxContainer
var capture := ""
var bouton_capture: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var fond := ColorRect.new()
	fond.color = Color("#09251fea")
	add_child(fond)
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panneau := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#173934")
	style.border_color = Color("#d6ff4b")
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	panneau.add_theme_stylebox_override("panel", style)
	centre.add_child(panneau)
	var vue := ScrollContainer.new()
	vue.custom_minimum_size = Vector2(480, 330)
	vue.follow_focus = true
	panneau.add_child(vue)
	liste = VBoxContainer.new()
	liste.size_flags_horizontal = SIZE_EXPAND_FILL
	liste.add_theme_constant_override("separation", 10)
	vue.add_child(liste)
	hide()

func vider(titre: String) -> void:
	capture = ""
	for enfant in liste.get_children():
		liste.remove_child(enfant)
		enfant.queue_free()
	var label := Label.new()
	label.text = titre
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color("#d6ff4b"))
	label.add_theme_font_size_override("font_size", 26)
	liste.add_child(label)

func bouton(texte: String, rappel: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.custom_minimum_size.y = 42
	liste.add_child(b)
	b.pressed.connect(rappel)
	return b

func basculer(ouvert: bool) -> void:
	visible = ouvert
	hud.partie.menu_tactile(ouvert)
	if hud.touches:
		hud.touches.visible = not ouvert
	if ouvert:
		move_to_front()
		accueil()

func accueil() -> void:
	vider("Pause" if hud.partie.solo else "Menu de partie")
	bouton("Reprendre", basculer.bind(false)).grab_focus()
	bouton("Paramètres", options)
	bouton("Replacer le kart", func():
		basculer(false)
		Input.action_press("p1_retour")
		await get_tree().physics_frame
		await get_tree().physics_frame
		Input.action_release("p1_retour"))
	bouton("Se déconnecter", confirmer)

func confirmer() -> void:
	vider("Se déconnecter de la partie ?")
	bouton("Annuler", accueil).grab_focus()
	bouton("Se déconnecter", func():
		basculer(false)
		hud.quitter.emit())

func options() -> void:
	vider("Paramètres")
	bouton("Retour", accueil).grab_focus()
	for bus in ["Master", "Sons", "Musique"]:
		var label := Label.new()
		label.text = {"Master": "Volume général", "Sons": "Bruitages", "Musique": "Musique"}[bus]
		liste.add_child(label)
		var curseur := HSlider.new()
		curseur.max_value = 1.0
		curseur.step = .05
		var index := AudioServer.get_bus_index(bus)
		curseur.value = AudioServer.get_bus_volume_linear(index)
		curseur.custom_minimum_size = Vector2(400, 30)
		liste.add_child(curseur)
		curseur.value_changed.connect(func(valeur):
			AudioServer.set_bus_volume_linear(index, valeur)
			Commandes.sauver_reglages())
	for action: String in preload("res://ui/grille_depart.gd").ACTIONS:
		var b := bouton(preload("res://ui/grille_depart.gd").ACTIONS[action] + " : " + Commandes.texte(action), func(): pass)
		b.pressed.connect(func():
			capture = action
			bouton_capture = b
			b.text = "Appuyez sur une touche…")

func _input(ev: InputEvent) -> void:
	if not visible or capture.is_empty() or not ev.is_pressed() or ev.is_echo():
		return
	if ev.is_action("p1_quitter"):
		capture = ""
		options()
	elif ev is InputEventKey or ev is InputEventJoypadButton or (ev is InputEventJoypadMotion and absf(ev.axis_value) > .7):
		Commandes.changer(capture, ev)
		capture = ""
		options()
	get_viewport().set_input_as_handled()
