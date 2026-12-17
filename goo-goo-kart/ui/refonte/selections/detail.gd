## Modal textuel accessible : les chiffres viennent exclusivement de la fiche du pilote.
extends Control

var menu
var titre := ""
var contenu := ""
var fermer: Button
var defilement: ScrollContainer

func _ready() -> void:
	var voile := ColorRect.new()
	voile.color = Color("#041d19bb")
	preload("res://ui/refonte/depart/rappel.gd").flouter(voile)
	add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panneau := PanelContainer.new()
	add_child(panneau)
	panneau.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panneau.anchor_left = 0.17
	panneau.anchor_right = 0.83
	panneau.anchor_top = 0.09
	panneau.anchor_bottom = 0.91
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color("#173934")
	fond.border_color = Color("#d6ff4b")
	fond.set_border_width_all(2)
	fond.set_corner_radius_all(18)
	fond.set_content_margin_all(18)
	panneau.add_theme_stylebox_override("panel", fond)
	var colonne := VBoxContainer.new()
	panneau.add_child(colonne)
	var nom := Label.new()
	nom.text = titre
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nom.add_theme_font_override("font", preload("res://ui/polices/titre.tres"))
	nom.add_theme_font_size_override("font_size", 28)
	nom.add_theme_color_override("font_color", Color("#d6ff4b"))
	colonne.add_child(nom)
	defilement = ScrollContainer.new()
	defilement.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonne.add_child(defilement)
	var texte := Label.new()
	texte.text = contenu
	texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texte.add_theme_font_override("font", preload("res://ui/polices/titre.tres"))
	texte.add_theme_font_size_override("font_size", 24 if menu.tactile else 20)
	texte.add_theme_color_override("font_color", Color("#fff4d7"))
	defilement.add_child(texte)
	fermer = Button.new()
	fermer.text = "Fermer"
	fermer.custom_minimum_size.y = 80 if menu.tactile else 48
	fermer.add_theme_font_override("font", preload("res://ui/polices/titre.tres"))
	fermer.add_theme_font_size_override("font_size", 24)
	fermer.pressed.connect(menu._fermer_modal)
	colonne.add_child(fermer)
	fermer.grab_focus()

func traiter(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept") or (event is InputEventKey and event.keycode == KEY_X) or (event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X]):
		menu._fermer_modal()
		return true
	if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up"):
		defilement.scroll_vertical += 56 if event.is_action_pressed("ui_down") else -56
		return true
	return menu.navigation.traiter(self, event)
