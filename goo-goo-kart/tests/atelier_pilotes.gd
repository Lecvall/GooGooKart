## Entrée commune des ateliers autonomes. Un seul atelier actif et une seule caméra.
extends Control

const PILOTES := preload("res://karts/pilotes.gd")
const MENTHE := Color("78f3ba")
const NUIT := Color("122235")

@onready var grille: GridContainer = $Galerie/Contenu/Grille
var atelier: Control
var selection := 0


func _ready() -> void:
	for i in PILOTES.FICHES.size():
		var fiche: Dictionary = PILOTES.FICHES[i]
		var carte := Button.new()
		carte.name = fiche.id
		carte.text = fiche.get("nom_court", fiche.nom)
		carte.icon = load(PILOTES.portrait(i))
		carte.expand_icon = true
		carte.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		carte.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		carte.add_theme_font_override("font", preload("res://ui/polices/gras.tres"))
		carte.add_theme_font_size_override("font_size", 17)
		carte.add_theme_constant_override("h_separation", 6)
		carte.add_theme_constant_override("align_to_largest_stylebox", 1)
		if fiche.id == &"aleatoire":
			carte.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_styler(carte)
		carte.pressed.connect(ouvrir.bind(i))
		grille.add_child(carte)
	_styler($Retour)
	resized.connect(_dimensionner)
	_dimensionner()
	grille.get_child(0).grab_focus()


func _styler(bouton: Button) -> void:
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for etat in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("203650") if etat == "normal" else MENTHE
		style.set_corner_radius_all(12)
		style.content_margin_top = 10
		style.content_margin_bottom = 10
		style.content_margin_left = 10
		style.content_margin_right = 10
		if etat == "focus":
			style.draw_center = false
			style.set_border_width_all(3)
			style.border_color = MENTHE
		bouton.add_theme_stylebox_override(etat, style)
		var suffixe: String = "" if etat == "normal" else "_" + etat
		bouton.add_theme_color_override("font%s_color" % suffixe,
				NUIT if etat in ["hover", "pressed"] else Color.WHITE)


func _dimensionner() -> void:
	var largeur := clampf(minf((size.x - 112) / 4, (size.y - 246) / 2), 164, 262)
	for carte: Button in grille.get_children():
		carte.custom_minimum_size = Vector2(largeur, largeur + 28)


func ouvrir(indice: int) -> void:
	if atelier:
		return
	var id := PILOTES.id(indice)
	var chemin := "res://tests/atelier_%s_rig.tscn" % id
	if id == &"googoo":
		chemin = "res://tests/atelier_googoo.tscn"
	selection = indice
	atelier = load(chemin).instantiate()
	$Galerie.hide()
	add_child(atelier)
	move_child($Retour, -1)
	$Retour.show()


func retour() -> void:
	if not atelier:
		return
	remove_child(atelier)
	atelier.queue_free()
	atelier = null
	$Retour.hide()
	$Galerie.show()
	grille.get_child(selection).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if atelier and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		retour()
