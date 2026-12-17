extends Control
const S := preload("res://ui/refonte/en_jeu/style.gd")
var menu: Control
var cadre := Control.new()
var contexte: Label
var statut: Label
var temps: Label
var aide := HBoxContainer.new()
var voile := TextureRect.new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(cadre)
	cadre.mouse_filter = MOUSE_FILTER_IGNORE
	preload("res://ui/refonte/depart/fond.gd").installer(self, false)
	get_node("FondRefonte").hide()
	var degrade := GradientTexture2D.new()
	degrade.width = 512
	degrade.height = 4
	degrade.gradient = Gradient.new()
	degrade.gradient.offsets = PackedFloat32Array([0, .25, .48, .7, 1])
	degrade.gradient.colors = PackedColorArray([Color("005048"), Color("073e39f5"), Color("001e1b45"), Color("001e1b33"), Color("001e1b4a")])
	voile.texture = degrade
	voile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	voile.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(voile)
	move_child(voile, cadre.get_index())
	voile.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	cadre.draw.connect(_damier)
	contexte = S.texte(cadre, 30, S.CITRON)
	contexte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var timer := S.panneau(cadre, Color("082e2bf5"), 18)
	var separateur := S.panneau(timer, Color("c1e6ce75"), 0)
	separateur.name = "Separateur"
	statut = S.texte(timer, 27)
	temps = S.texte(timer, 34, S.CITRON)
	for l in [statut, temps]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cadre.add_child(aide)
	aide.add_theme_constant_override("separation", 14)
	for t in ["Échap", "Reprendre     ", "Entrée", "Valider"]:
		var touche: bool = t in ["Échap", "Entrée"]
		var l := S.texte(aide, 24 if touche else 26, S.SOMBRE if touche else S.CREME)
		l.text = t
		l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if touche:
			var fond := S.boite(S.CREME, 10)
			fond.content_margin_left = 10
			fond.content_margin_right = 10
			l.add_theme_stylebox_override("normal", fond)
	menu.titre_page.add_theme_font_override("font", S.POLICE)
	menu.titre_page.add_theme_color_override("font_color", S.CREME)
	menu.titre_page.add_theme_color_override("font_outline_color", Color("042723"))
	menu.titre_page.add_theme_constant_override("outline_size", 9)
	menu.titre_page.add_theme_color_override("font_shadow_color", Color("021a17d9"))
	menu.titre_page.add_theme_constant_override("shadow_offset_y", 8)
	menu.titre_page.add_theme_constant_override("shadow_outline_size", 7)
	menu.titre_page.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cadre.add_child(menu.titre_page)
	cadre.add_child(menu.vue)
	menu.vue.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu.vue.follow_focus = true
	menu.liste = VBoxContainer.new()
	menu.liste.size_flags_horizontal = SIZE_EXPAND_FILL
	menu.liste.add_theme_constant_override("separation", 14)
	menu.vue.add_child(menu.liste)
	resized.connect(adapter)
	adapter.call_deferred()

func _damier() -> void:
	cadre.draw_set_transform(Vector2.ZERO, 0)
	for j in 17:
		for i in 10:
			if (i+j)%2: continue
			var x := i*68-j*16
			if x < -68: continue
			var a := Vector2(x, j*68)
			cadre.draw_colored_polygon(PackedVector2Array([a,a+Vector2(68,0),a+Vector2(52,68),a+Vector2(-16,68)]), Color(1,1,1,.045*(1-x/680.0)))
	for j in 3:
		for i in 4:
			if (i+j)%2 == 0:
				cadre.draw_rect(Rect2(contexte.position+Vector2(-47+i*10-j*3,15+j*10), Vector2(10,10)), S.CITRON)

func decorer(b: Button, nom: String) -> void:
	if nom == "Recommencer la course":
		b.tooltip_text = "Maintenir la croix gauche 0,4 s pour relancer"
	b.draw.connect(func():
		var actif := b.has_focus() or b.is_hovered()
		var c := S.SOMBRE if actif else S.CREME
		b.draw_set_transform(Vector2(55, b.size.y/2), 0, Vector2.ONE * 1.65)
		if nom == "Replacer le kart":
			b.draw_polyline(PackedVector2Array([Vector2(-9,6), Vector2(-9,0),Vector2(-6,-7),Vector2(6,-7),Vector2(9,0),Vector2(9,6),Vector2(-9,6)]), c, 2.4, true)
			b.draw_line(Vector2(-9,0),Vector2(9,0),c,2,true)
			for x in [-6,6]:
				b.draw_circle(Vector2(x,3),1.3,c)
				b.draw_line(Vector2(x,6),Vector2(x,10),c,3,true)
		else:
			var index: int = {"Reprendre":0, "Paramètres":1, "Annuler":5, "Se déconnecter":3, "Quitter la revue":3}.get(nom,2)
			b.draw_texture_rect_region(preload("res://ui/theme/pictos_pause.svg"), Rect2(-12,-12,24,24), Rect2(index*24,0,24,24), c)
		if actif:
			b.draw_set_transform(Vector2(b.size.x-36,b.size.y/2),0)
			b.draw_polyline(PackedVector2Array([Vector2(-6,-10),Vector2(4,0),Vector2(-6,10)]),c,5,true))

func adapter() -> void:
	if not is_node_ready(): return
	var mobile := menu.hud.touches != null
	var e := minf(size.x / (1688.0 if mobile else 1920.0), size.y / (780.0 if mobile else 1080.0))
	if e <= 0: return
	cadre.scale = Vector2.ONE * e
	cadre.size = size / e
	var h := cadre.size.y
	var gauche := 100
	var extra: bool = menu.liste.get_child_count() > 4
	var debut := (234 if mobile else 366) - (46 if extra else 0)
	S.placer(contexte, gauche+56, debut-185, 810, 60)
	S.placer(menu.titre_page, gauche, debut-140, 950, 116)
	menu.titre_page.add_theme_font_size_override("font_size", 79 if not mobile else 68)
	var hauteur := (82 if extra else 100) if not mobile else (80 if extra else 101)
	for n in menu.liste.get_children():
		if n is Button:
			n.custom_minimum_size.y = hauteur
			n.add_theme_font_size_override("font_size", 37)
		elif n is Label:
			n.add_theme_font_size_override("font_size", 32)
	S.placer(menu.vue, gauche, debut, 640, hauteur * menu.liste.get_child_count() + 14 * (menu.liste.get_child_count()-1) + 10)
	S.placer(aide, gauche, debut + menu.vue.size.y + 26, 620, 40)
	aide.visible = not mobile
	var largeur := 360 if menu.hud.partie.solo else 474
	S.placer(statut.get_parent(), cadre.size.x - largeur - 54, 46, largeur, 72)
	S.placer(statut.get_parent().get_node("Separateur"), largeur-147, 17, 1.5, 38)
	S.placer(statut, 6, 0, largeur-150, 72)
	S.placer(temps, largeur-149, 0, 142, 72)
	cadre.queue_redraw()

func _process(_delta: float) -> void:
	if not is_visible_in_tree() or not cadre.visible: return
	var partie: Node = menu.hud.partie
	var course = partie.course
	var lieu: String = course.piste.get_meta("nom", "Course") if course else preload("res://arenes/catalogue.gd").nom(partie.arene_id)
	var mode := "Course" if course else "Bataille"
	if course and course.speedrun: mode = "Speedrun"
	elif partie.solo and course: mode = "Solo"
	contexte.text = ("Revue" if not partie.revue.is_empty() else mode) + " · " + lieu
	var instant: int = partie.debut_pause if partie.solo and partie.debut_pause else Time.get_ticks_msec()
	var sec: int = ceili(maxi(0, partie.fin_ms - instant) / 1000.0)
	if course:
		sec = maxi(0, course.chrono + instant - course.reception) / 1000 if partie.phase == "en_cours" else 0
	temps.text = "%02d:%02d" % [sec / 60, sec % 60]
	statut.text = "Jeu en pause" if partie.solo else "La partie continue"
