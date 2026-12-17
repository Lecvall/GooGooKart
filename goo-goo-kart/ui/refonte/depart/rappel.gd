## Raccourcis des dialogues. La dernière entrée volontaire prime sur le matériel connecté.
extends Control

const UI := preload("res://ui/refonte/depart/ecrans.gd")
static var dernier := ""
var validation := false
var clair := false
var adaptatif := false
var bouton: Button
var touche := ""

static func observer(ev: InputEvent) -> void:
	if (ev is InputEventJoypadButton and ev.pressed) or (ev is InputEventJoypadMotion and absf(ev.axis_value) > .55):
		dernier = "manette"
	elif (ev is InputEventKey and ev.pressed) or (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventMouseMotion and ev.relative.length_squared() > 2):
		dernier = "clavier"

static func flouter(voile: ColorRect) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/refonte/en_jeu/voile_or.gdshader")
	voile.material = mat

func _init(valider: bool, lumineux: bool, selon_focus := false) -> void:
	validation = valider
	clair = lumineux
	adaptatif = selon_focus
	mouse_filter = MOUSE_FILTER_IGNORE
	name = "Raccourci"

func _ready() -> void:
	bouton = get_parent()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for etat in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		bouton.add_theme_color_override(etat, Color.TRANSPARENT)
	bouton.focus_entered.connect(queue_redraw)
	bouton.focus_exited.connect(queue_redraw)
	bouton.mouse_entered.connect(queue_redraw)
	bouton.mouse_exited.connect(queue_redraw)
	_actualiser()

func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree(): return
	observer(ev)
	_actualiser()

func _actualiser() -> void:
	var pad := dernier == "manette" or (dernier.is_empty() and not Input.get_connected_joypads().is_empty())
	var valeur := ("A" if validation else "B") if pad else ("Entrée" if validation else "Échap")
	if touche != valeur:
		touche = valeur
		queue_redraw()

func _draw() -> void:
	var actif := (bouton.has_focus() or bouton.is_hovered()) if adaptatif else clair
	var encre := UI.SOMBRE if actif else UI.CREME
	var police := UI.POLICE
	var taille := bouton.get_theme_font_size("font_size")
	var hauteur := roundf(size.y * .52)
	var corps := roundi(hauteur * (.67 if touche.length() == 1 else .49))
	var largeur := maxf(hauteur, police.get_string_size(touche, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x + hauteur*.43)
	var gap := roundf(hauteur * .32)
	var texte := police.get_string_size(bouton.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	while taille > 15 and largeur + gap + texte > size.x - 20:
		taille -= 1
		texte = police.get_string_size(bouton.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var x := roundf((size.x - largeur - gap - texte)/2)
	var pastille := UI.style(encre, roundi(hauteur/2) if touche.length() == 1 else 8, false, false)
	draw_style_box(pastille, Rect2(x, (size.y-hauteur)/2, largeur, hauteur))
	draw_string(police, Vector2(x, (size.y+police.get_ascent(corps)-police.get_descent(corps))/2), touche, HORIZONTAL_ALIGNMENT_CENTER, largeur, corps, UI.CITRON if actif else UI.SOMBRE)
	draw_string(police, Vector2(x+largeur+gap, (size.y+police.get_ascent(taille)-police.get_descent(taille))/2), bouton.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, encre)
