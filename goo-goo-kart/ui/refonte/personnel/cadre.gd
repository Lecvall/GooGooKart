extends Control
## Cadre en vrais conteneurs. Le menu fournit la transformation vers la zone sûre.
const CITRON := Color("#d6ff4b")
const SOMBRE := Color("#173934")
const CREME := Color("#fff4d7")
const VERT := Color("#007a68")
const UI := preload("res://ui/refonte/depart/ecrans.gd")
var socle: PanelContainer
var entete: HBoxContainer
var onglets: HBoxContainer
var contenu: HBoxContainer
var pied: HBoxContainer
var mobile := false
var marge: MarginContainer

func _process(_delta: float) -> void:
	if not is_instance_valid(marge):
		return
	var facteur := maxf(get_global_transform_with_canvas().get_scale().x, 0.1)
	var ecran := get_viewport_rect().size
	var disponible := Rect2(Vector2.ZERO, ecran)
	if mobile:
		disponible = preload("res://ui/hud/commandes_tactiles.gd").zone_sure(ecran)
	var supplement := maxf(0, disponible.size.x / facteur - size.x) / 2
	marge.offset_left = -supplement
	marge.offset_right = supplement
	# Le fond de la barre touche les bords de l'écran ; ses boutons restent dans la zone sûre.
	var gauche := disponible.position.x / facteur
	var droite := (ecran.x - disponible.end.x) / facteur
	socle.offset_left = -supplement - gauche
	socle.offset_right = supplement + droite
	var fond := socle.get_theme_stylebox("panel") as StyleBoxFlat
	if not is_equal_approx(fond.content_margin_left, 48 + gauche) or not is_equal_approx(fond.content_margin_right, 48 + droite):
		fond.content_margin_left = 48 + gauche
		fond.content_margin_right = 48 + droite

static func style(couleur: Color, rayon := 20, marge := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = couleur
	s.set_corner_radius_all(rayon)
	s.set_content_margin_all(marge)
	return s

func construire(titre: String, tactile := false) -> void:
	mobile = tactile
	size = Vector2(1152, 648)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Theme.new()
	theme.default_font = load("res://ui/polices/titre.tres")
	theme.default_font_size = 26 if mobile else 22
	theme.set_color("font_color", "Label", CREME)
	for type in ["Button", "LineEdit"]:
		theme.set_color("font_color", type, CREME)
		theme.set_stylebox("normal", type, style(Color("#204d46"), 22))
		theme.set_stylebox("focus", type, _focus())
	theme.set_color("font_hover_color", "Button", SOMBRE)
	theme.set_color("font_pressed_color", "Button", SOMBRE)
	theme.set_color("font_focus_color", "Button", CREME)
	theme.set_stylebox("hover", "Button", style(CITRON, 22))
	theme.set_stylebox("pressed", "Button", style(CITRON, 22))
	theme.set_color("font_placeholder_color", "LineEdit", Color("#b4d4c9"))
	marge = MarginContainer.new()
	add_child(marge)
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for cote in ["left", "right"]:
		marge.add_theme_constant_override("margin_" + cote, 58 if mobile else 48)
	marge.add_theme_constant_override("margin_top", 15)
	marge.add_theme_constant_override("margin_bottom", 106 if mobile else 94)
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 10 if mobile else 14)
	marge.add_child(colonne)
	entete = HBoxContainer.new()
	entete.custom_minimum_size.y = 80 if mobile else 96
	entete.add_theme_constant_override("separation", 20)
	colonne.add_child(entete)
	var logo := image(entete, "res://ui/refonte/depart/logo-01.png" if ResourceLoader.exists("res://ui/refonte/depart/logo-01.png") else "res://ui/theme/logo.svg", Vector2(170, 80))
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ombre := image(logo, "res://ui/refonte/depart/logo-01.png", Vector2.ZERO)
	ombre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ombre.position = Vector2(1, 3)
	ombre.show_behind_parent = true
	ombre.modulate = Color("06191b78")
	var nom := texte(entete, titre, 46)
	ombrer(nom, 3)
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.add_theme_color_override("font_outline_color", SOMBRE)
	nom.add_theme_constant_override("outline_size", 11)
	onglets = HBoxContainer.new()
	onglets.alignment = BoxContainer.ALIGNMENT_END
	var groupe := PanelContainer.new()
	groupe.add_theme_stylebox_override("panel", style(Color("082e2b"), 34, 5))
	groupe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	entete.add_child(groupe)
	groupe.add_child(onglets)
	onglets.add_theme_constant_override("separation", 2)
	contenu = HBoxContainer.new()
	contenu.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenu.add_theme_constant_override("separation", 22)
	colonne.add_child(contenu)
	socle = PanelContainer.new()
	add_child(socle)
	socle.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	socle.offset_top = -80 if mobile else -70
	var fond := style(Color("092e29f5"), 0, 0)
	fond.border_color = Color("a6e5ca")
	fond.border_width_top = 2
	fond.content_margin_left = 48
	fond.content_margin_right = 48
	socle.add_theme_stylebox_override("panel", fond)
	pied = HBoxContainer.new()
	pied.custom_minimum_size.y = 80 if mobile else 70
	socle.add_child(pied)

func ombrer(l: Label, profondeur := 4) -> void:
	l.add_theme_color_override("font_shadow_color", Color("021b19eb"))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", profondeur)

func onglet_actif(b: Button, actif: bool) -> void:
	b.add_theme_stylebox_override("normal", style(CITRON if actif else Color.TRANSPARENT, 30, 0))
	b.add_theme_color_override("font_color", SOMBRE if actif else CREME)
	b.add_theme_color_override("font_focus_color", SOMBRE if actif else CREME)
	b.add_theme_stylebox_override("hover", style(CITRON if actif else Color("23564e"), 30, 0))
	b.add_theme_color_override("font_hover_color", SOMBRE if actif else CREME)

func commande(touche: String, titre: String, action: Callable, principal := false) -> Button:
	if pied.get_child_count():
		var espace := Control.new()
		espace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pied.add_child(espace)
	var b := bouton(pied, titre, action)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size.y = 66 if mobile else 52
	b.add_theme_font_size_override("font_size", 25 if mobile else 22)
	var couleur := CITRON if principal else CREME
	if mobile:
		UI.teinter(b, CITRON if principal else Color("20554c"), SOMBRE if principal else CREME, 32)
		for etat in ["normal", "hover", "pressed"]:
			b.get_theme_stylebox(etat).content_margin_left = 22
			b.get_theme_stylebox(etat).content_margin_right = 22
	else:
		UI.teinter(b, Color.TRANSPARENT, couleur)
		UI.pastille(b, touche, couleur)
		var pastille := b.get_node("Pastille") as Control
		pastille.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		pastille.offset_top = -16
		pastille.offset_bottom = 17
		if touche == "LB / RB":
			pastille.size.x = 86
			pastille.get_child(0).size.x = 86
			pastille.get_child(0).add_theme_font_size_override("font_size", 17)
			b.get_theme_stylebox("normal").content_margin_left = 98
	return b

func rail(scroll: ScrollContainer) -> void:
	var barre := scroll.get_v_scroll_bar()
	barre.custom_minimum_size.x = 9
	barre.add_theme_stylebox_override("scroll", style(Color("072b29"), 5, 0))
	for etat in ["grabber", "grabber_highlight", "grabber_pressed"]:
		barre.add_theme_stylebox_override(etat, style(Color("b4edcf"), 5, 0))

func marges_detail(colonne: VBoxContainer) -> void:
	var fond := colonne.get_parent().get_theme_stylebox("panel") as StyleBoxFlat
	fond.content_margin_left = 26
	fond.content_margin_right = 26

func couverture(colonne: VBoxContainer, fraction := 0.62) -> TextureRect:
	# La vignette reste solidaire de la carte, indépendamment de la longueur du texte.
	marges_detail(colonne)
	var zone := Control.new()
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_child(zone)
	var vue := UI.image(zone, Rect2(0, 0, 420, 270), true)
	var adapter := func():
		var dimensions: Vector2 = colonne.get_parent().size
		var hauteur := dimensions.y * fraction
		zone.custom_minimum_size.y = maxf(0, hauteur - 28)
		vue.position = -colonne.position + Vector2.ONE * 2
		vue.size = Vector2(dimensions.x - 4, hauteur)
		vue.material.set_shader_parameter("fondu", Vector2(.48, 1.0))
		vue.material.set_shader_parameter("rayon", 21.0)
	colonne.resized.connect(adapter)
	adapter.call_deferred()
	return vue

func _focus() -> StyleBoxFlat:
	var s := style(Color.TRANSPARENT, 22)
	s.set_border_width_all(3)
	s.border_color = CITRON
	return s

func texte(parent: Node, valeur: String, taille := 22, couleur := CREME) -> Label:
	var l := Label.new()
	l.text = valeur
	l.add_theme_font_size_override("font_size", maxi(taille, 24) if mobile else taille)
	l.add_theme_color_override("font_color", couleur)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func paragraphe(parent: Node, valeur: String, taille := 21, couleur := CREME) -> Label:
	var l := texte(parent, valeur, taille, couleur)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func bouton(parent: Node, valeur: String, action: Callable, actif := false) -> Button:
	var b := Button.new()
	b.text = valeur
	b.custom_minimum_size.y = 74 if mobile else 52
	parent.add_child(b)
	b.pressed.connect(action)
	if parent == onglets:
		b.custom_minimum_size.y = 61 if mobile else 45
		b.add_theme_font_size_override("font_size", 23 if mobile else 20)
		b.custom_minimum_size.x = UI.POLICE.get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, 23 if mobile else 20).x + 36
		onglet_actif(b, actif)
	elif actif:
		b.add_theme_stylebox_override("normal", style(CITRON, 26))
		b.add_theme_color_override("font_color", SOMBRE)
		b.add_theme_color_override("font_focus_color", SOMBRE)
	return b

func panneau(parent: Node, proportion := 1.0) -> VBoxContainer:
	var p := PanelContainer.new()
	var s := style(Color("#0a3431fa"), 23, 12)
	s.set_border_width_all(2)
	s.border_color = Color("#81b5a2")
	s.shadow_size = 1
	s.shadow_offset = Vector2(0, 5)
	s.shadow_color = Color("062420aa")
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = proportion
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6 if mobile else 10)
	p.add_child(v)
	return v

func image(parent: Node, chemin: String, minimum := Vector2(100, 100)) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(chemin) if ResourceLoader.exists(chemin) else null
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = minimum
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

func defilement(parent: Node) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail(s)
	s.follow_focus = true
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(s)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4 if mobile else 6)
	s.add_child(v)
	return v
