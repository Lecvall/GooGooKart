extends RefCounted
## Habillage commun aux vrais contrôles de conduite, sans dépendance au menu.
const SOMBRE := Color("#173934")
const VERT := Color("#007a68")
const CITRON := Color("#d6ff4b")
const CREME := Color("#fff4d7")
const PALE := Color("#bee6dd")
const POLICE := preload("res://ui/polices/titre.tres")

static func boite(couleur := SOMBRE, rayon := 18, bord := Color.TRANSPARENT) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = couleur
	b.set_corner_radius_all(rayon)
	b.set_border_width_all(2 if bord.a > 0 else 0)
	b.border_color = bord
	return b

static func panneau(parent: Node, couleur := SOMBRE, rayon := 18, bord := Color.TRANSPARENT) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", boite(couleur, rayon, bord))
	parent.add_child(p)
	return p

static func texte(parent: Node, taille := 28, couleur := CREME) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", POLICE)
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(l)
	return l

static func image(parent: Node, chemin: String) -> TextureRect:
	var t := TextureRect.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(chemin): t.texture = load(chemin)
	parent.add_child(t)
	return t

static func portrait(id: String) -> String:
	var tete := "res://ui/refonte/selections/tetes/%s.png" % id
	if ResourceLoader.exists(tete): return tete
	tete = "res://ui/refonte/en_jeu/tetes/%s.png" % id
	if ResourceLoader.exists(tete): return tete
	return "res://ui/hud/%s.webp" % id

static func placer(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.position = Vector2(x, y)
	c.size = Vector2(maxf(w, 0), maxf(h, 0))

static func bouton(parent: Node, libelle: String, rappel: Callable) -> Button:
	var b := Button.new()
	b.text = libelle
	b.add_theme_font_override("font", POLICE)
	b.add_theme_font_size_override("font_size", 30)
	for etat in ["normal", "hover", "pressed", "focus"]:
		var actif: bool = etat != "normal"
		b.add_theme_stylebox_override(etat, boite(CITRON if actif else SOMBRE, 20, PALE if not actif else CITRON))
		b.add_theme_color_override("font_color" if not actif else "font_%s_color" % etat, SOMBRE if actif else CREME)
	parent.add_child(b)
	b.pressed.connect(rappel)
	return b

static func motif(parent: Control) -> TextureRect:
	var base := image(parent, "res://ui/refonte/en_jeu/fond-base.webp")
	base.stretch_mode = TextureRect.STRETCH_SCALE
	base.modulate.a = .5
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t := image(parent, "res://ui/refonte/en_jeu/fond-motif.png")
	t.stretch_mode = TextureRect.STRETCH_TILE
	t.modulate = Color(1, 1, 1, .10)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return t

static func ombrer(l: Label, contour := 0, profondeur := 5) -> void:
	l.add_theme_color_override("font_shadow_color", Color("021a17d9"))
	l.add_theme_constant_override("shadow_offset_y", profondeur)
	if contour:
		l.add_theme_color_override("font_outline_color", Color("042723"))
		l.add_theme_constant_override("outline_size", contour)
		l.add_theme_constant_override("shadow_outline_size", contour)

static func rayons(parent: Control, intensite: float, teinte := Color(1, .95, .38)) -> Control:
	var soleil := Control.new()
	soleil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(soleil)
	soleil.resized.connect(soleil.queue_redraw)
	soleil.draw.connect(func():
		var c := soleil.size / 2
		var rayon := maxf(c.x, c.y)
		for j in 18:
			var a := j * TAU / 18 + .12
			var points := PackedVector2Array([c, c + Vector2.from_angle(a)*rayon, c + Vector2.from_angle(a+.17)*rayon])
			soleil.draw_polygon(points, PackedColorArray([Color(teinte, intensite), Color(teinte, 0), Color(teinte, 0)]))
		for j in 20:
			soleil.draw_circle(c, rayon*(.68-j*.03), Color(teinte, intensite*.055)))
	return soleil
