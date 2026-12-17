## Cadre adaptatif propre aux sélections. Le décor commun reste celui du menu.
extends Control

const UI := preload("res://ui/refonte/depart/ecrans.gd")
const CITRON := Color("#d6ff4b")
const VERT := Color("#007a68")
const SOMBRE := Color("#173934")
const CREME := Color("#fff4d7")
const POLICE := preload("res://ui/polices/titre.tres")
var menu
var boutons: Array[Button] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.resized.connect(_adapter)
	_adapter()

func _adapter() -> void:
	if not is_instance_valid(menu):
		return
	var rect: Rect2 = menu.TACTILE.zone_sure(menu.size) if menu.tactile else Rect2(Vector2.ZERO, menu.size)
	var facteur: float = menu.cadre.scale.x
	size = rect.size / facteur
	position = (rect.position - menu.cadre.position) / facteur
	_disposer()

func _disposer() -> void:
	pass

func poser(n: Control, rect: Rect2) -> void:
	n.position = rect.position * size
	n.size = rect.size * size

func style(couleur: Color, bord := Color.TRANSPARENT, rayon := 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = couleur
	s.set_corner_radius_all(rayon)
	s.border_color = bord
	s.set_border_width_all(1 if bord.a > 0 else 0)
	return s

func texte(valeur: String, taille := 24, couleur := CREME) -> Label:
	var n := Label.new()
	n.text = valeur
	n.add_theme_font_override("font", POLICE)
	n.add_theme_font_size_override("font_size", taille)
	n.add_theme_color_override("font_color", couleur)
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(n)
	return n

func bouton(valeur: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = valeur
	b.add_theme_font_override("font", POLICE)
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", CREME)
	b.add_theme_color_override("font_hover_color", SOMBRE)
	b.add_theme_color_override("font_focus_color", SOMBRE)
	b.add_theme_color_override("font_pressed_color", SOMBRE)
	b.add_theme_stylebox_override("normal", style(Color("#103c36"), Color("#80c4ab"), 28))
	b.add_theme_stylebox_override("hover", style(CITRON, CREME, 28))
	b.add_theme_stylebox_override("pressed", style(CITRON, CREME, 28))
	b.add_theme_stylebox_override("focus", style(Color(CITRON, 0.94), CREME, 28))
	if valeur.ends_with("Valider"):
		b.add_theme_stylebox_override("normal", style(CITRON, CITRON, 28))
		b.add_theme_color_override("font_color", SOMBRE)
	b.pressed.connect(menu._son_bouton.bind("menu_valider"))
	b.pressed.connect(action)
	b.focus_entered.connect(menu._son_survol)
	add_child(b)
	return b

func image(texture: Texture2D, parent: Control = null) -> TextureRect:
	if parent == null:
		parent = self
	var n := TextureRect.new()
	n.texture = texture
	n.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	n.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(n)
	return n

func carte(action: Callable) -> Button:
	var b := bouton("", action)
	for etat in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	boutons.append(b)
	return b

func selectionner(indice: int) -> void:
	for i in boutons.size():
		var b := boutons[i]
		b.set_meta("choisi", i == indice)
		var crochet: Control = b.get_node_or_null("Crochets")
		if crochet:
			crochet.visible = i == indice

func crochets(b: Button, carte_lieu := false) -> void:
	var n := preload("res://ui/refonte/selections/crochets.gd").new()
	b.add_child(n)
	n.name = "Crochets"
	n.carre = not carte_lieu
	n.carte = carte_lieu
	n.visible = false
	n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func pied() -> ColorRect:
	var fond := ColorRect.new()
	fond.color = Color("092e29f5")
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fond)
	var ligne := ColorRect.new()
	ligne.color = Color("a6e5ca")
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(ligne)
	ligne.anchor_right = 1.0
	ligne.offset_bottom = 2
	return fond

func commande(touche: String, titre: String, action: Callable) -> Button:
	var b := bouton(titre, action)
	b.add_theme_font_size_override("font_size", 23)
	var valider := touche == "A"
	if menu.tactile:
		UI.teinter(b, CITRON if valider else Color("20554c"), SOMBRE if valider else CREME, 32)
	else:
		var couleur := CITRON if valider else CREME
		UI.teinter(b, Color.TRANSPARENT, couleur)
		UI.pastille(b, touche, couleur)
		var focus := style(Color.TRANSPARENT, CITRON, 20)
		focus.set_border_width_all(3)
		b.add_theme_stylebox_override("focus", focus)
		b.add_theme_color_override("font_focus_color", couleur)
	b.add_theme_color_override("font_disabled_color", Color("83a49b"))
	return b

func aide_navigation() -> Label:
	var aide := texte("Parcourir", 23)
	aide.visible = not menu.tactile
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var disque := UI.panneau(aide, Rect2(0, 0, 33, 33))
	disque.add_theme_stylebox_override("panel", UI.style(CREME, 17))
	disque.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	disque.offset_top = -16
	disque.offset_bottom = 17
	for rect in [Rect2(7, 14, 19, 5), Rect2(14, 7, 5, 19)]:
		var branche := ColorRect.new()
		branche.color = SOMBRE
		branche.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.placer(branche, disque, rect)
	return aide

func disposer_pied(fond: Control, retour: Button, confirmer: Button, centre: Control = null) -> void:
	var h := 74.0 if menu.tactile else 64.0
	fond.position = Vector2(0, size.y - h)
	fond.size = Vector2(size.x, h)
	for b: Control in [retour, confirmer, centre]:
		if not b:
			continue
		var texte_largeur := POLICE.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		b.size = Vector2(ceilf(texte_largeur) + (56 if menu.tactile else 48), h - 12)
		b.position.y = size.y - h + 7
		if b == retour:
			b.position.x = 48
		elif b == confirmer:
			b.position.x = size.x - 48 - b.size.x
		else:
			b.position.x = (size.x - b.size.x) / 2
		if b.has_node("Pastille"):
			b.get_node("Pastille").position.y = (b.size.y - 33) / 2

func disposer_vitrine(verre: Panel, plateau: Control, nom: Label, statut: Label) -> void:
	poser(verre, Rect2(0.035, 0.137, 0.55, 0.60))
	poser(plateau, Rect2(0.58, 0.046, 0.41, 0.76))
	poser(nom, Rect2(0.585, 0.762, 0.40, 0.11))
	poser(statut, Rect2(0.04, 0.027, 0.92, 0.06))
	var pas := minf(size.x * .129, size.y * .265)
	var centre := verre.position + verre.size * .5
	for i in boutons.size():
		var b := boutons[i]
		b.size = Vector2.ONE * (pas - 4)
		b.position = centre + Vector2((i % 4) - 1.5, floori(i / 4.0) - .5) * pas - b.size * .5

func ombre(n: Label, force := 4) -> void:
	n.add_theme_color_override("font_shadow_color", Color("041d19ed"))
	n.add_theme_constant_override("shadow_offset_y", force)
	n.add_theme_constant_override("shadow_offset_x", 1)
