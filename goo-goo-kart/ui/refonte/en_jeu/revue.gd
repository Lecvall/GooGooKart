extends Control
const S := preload("res://ui/refonte/en_jeu/style.gd")
var revue: Control
var cadre := Control.new()
var statut: Label
var entete: Panel
var horloge: Panel
var positions: Panel
var panneau_entrees: Panel
var barre: Panel
var boutons := HBoxContainer.new()
var lecture: Button
var legende: Button
var menu: Button
var timeline := ProgressBar.new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(cadre)
	cadre.mouse_filter = MOUSE_FILTER_IGNORE
	entete = S.panneau(cadre, Color("#092e2bf2"), 18)
	statut = S.texte(entete, 28, S.CITRON)
	statut.text = "Revue"
	var piste := S.texte(entete, 29)
	piste.text = revue.PISTES.get(revue.hud.partie.revue, revue.hud.partie.revue)
	piste.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	S.placer(piste, 123, 0, 298, 70)
	statut.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	horloge = S.panneau(cadre, Color("#092e2bf2"), 18)
	horloge.add_child(revue.chrono)
	horloge.add_child(revue.sous_titre)
	for l in [revue.chrono, revue.sous_titre]:
		l.add_theme_font_override("font", S.POLICE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	positions = S.panneau(cadre, Color("#092e2bf2"), 18)
	positions.add_child(revue.lignes)
	panneau_entrees = S.panneau(cadre, Color("#092e2bf2"), 18)
	panneau_entrees.add_child(revue.commandes)
	barre = S.panneau(cadre, Color("#092e2bf2"), 18)
	barre.add_child(boutons)
	boutons.add_theme_constant_override("separation", 10)
	boutons.add_child(revue._bouton("‹", revue.changer.bind(-1)))
	boutons.add_child(revue.nom_suivi)
	revue.nom_suivi.custom_minimum_size.x = 190
	revue.nom_suivi.add_theme_font_override("font", S.POLICE)
	revue.nom_suivi.add_theme_font_size_override("font_size", 26)
	revue.nom_suivi.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	revue.nom_suivi.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boutons.add_child(revue._bouton("›", revue.changer.bind(1)))
	revue.bouton_sens = revue._bouton("◀◀", revue.inverser)
	boutons.add_child(revue.bouton_sens)
	lecture = revue._bouton("Ⅱ", revue.basculer_lecture)
	boutons.add_child(lecture)
	boutons.add_child(revue._bouton("−", revue.accelerer.bind(-1)))
	boutons.add_child(revue.etiquette_vitesse)
	revue.etiquette_vitesse.custom_minimum_size.x = 84
	revue.etiquette_vitesse.add_theme_font_override("font", S.POLICE)
	revue.etiquette_vitesse.add_theme_font_size_override("font_size", 25)
	revue.etiquette_vitesse.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boutons.add_child(revue._bouton("+", revue.accelerer.bind(1)))
	legende = revue._bouton("Commandes", basculer_commandes)
	boutons.add_child(legende)
	boutons.add_child(revue._bouton("Début", func(): revue.hud.partie.revoir.emit()))
	menu = revue._bouton("Menu", func(): revue.hud.pause_menu.basculer(true))
	boutons.add_child(menu)
	boutons.alignment = BoxContainer.ALIGNMENT_CENTER
	for n in boutons.get_children():
		if n is Button:
			n.add_theme_font_size_override("font_size", 23)
			_teinter(n, n == lecture or n == legende)
			if n.text in ["‹", "›", "◀◀", "Ⅱ", "−", "+"]:
				for couleur in ["font_color", "font_hover_color", "font_pressed_color"]:
					n.add_theme_color_override(couleur, Color.TRANSPARENT)
				n.draw.connect(_dessiner.bind(n))
	revue.nom_suivi.clip_text = true
	revue.etiquette_vitesse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	revue.annonce.add_theme_font_override("font", S.POLICE)
	revue.annonce.add_theme_font_size_override("font_size", 92)
	revue.annonce.add_theme_color_override("font_color", S.CITRON)
	revue.annonce.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cadre.add_child(revue.annonce)
	cadre.add_child(revue.bilan)
	revue.bilan.add_theme_stylebox_override("panel", revue._style(S.SOMBRE, 24, 24))
	var pile := VBoxContainer.new()
	revue.bilan.add_child(pile)
	pile.add_child(revue._label("Course terminée", 34, S.CITRON, true))
	pile.add_child(revue.lignes_bilan)
	var actions := HBoxContainer.new()
	pile.add_child(actions)
	revue.bouton_revoir = revue._bouton("Revoir", func(): revue.hud.partie.revoir.emit())
	actions.add_child(revue.bouton_revoir)
	actions.add_child(revue._bouton("Classements", func(): revue.hud.quitter.emit()))
	revue.bilan.hide()
	timeline.show_percentage = false
	timeline.max_value = 1
	timeline.add_theme_stylebox_override("background", S.boite(S.SOMBRE, 0))
	timeline.add_theme_stylebox_override("fill", S.boite(S.CITRON, 0))
	cadre.add_child(timeline)
	resized.connect(_adapter)
	_adapter.call_deferred()

func _teinter(b: Button, actif: bool) -> void:
	for etat in ["normal", "hover", "pressed"]:
		var clair: bool = actif or etat != "normal"
		var style := S.boite(S.CITRON if clair else Color("23564e"), 48)
		style.content_margin_left = 15
		style.content_margin_right = 15
		b.add_theme_stylebox_override(etat, style)
		b.add_theme_color_override("font_color" if etat == "normal" else "font_" + etat + "_color", S.SOMBRE if clair else S.CREME)

func _dessiner(b: Button) -> void:
	var c := S.SOMBRE if b == lecture or b.is_hovered() else S.CREME
	b.draw_set_transform(b.size/2, 0)
	match b.text:
		"‹", "›":
			var x := 1 if b.text == "›" else -1
			b.draw_polyline(PackedVector2Array([Vector2(-6*x,-12), Vector2(6*x,0), Vector2(-6*x,12)]), c, 5, true)
		"Ⅱ":
			for x in [-10, 4]: b.draw_rect(Rect2(x,-15,7,30),c)
		"−", "+":
			b.draw_line(Vector2(-10,0),Vector2(10,0),c,5)
			if b.text == "+": b.draw_line(Vector2(0,-10),Vector2(0,10),c,5)
		_:
			var sens := -1 if b.text == "◀◀" else 1
			for i in (1 if b == lecture else 2):
				var x := -7 if b == lecture else -16+16*i
				b.draw_colored_polygon(PackedVector2Array([Vector2(x*sens,-14),Vector2((x+17)*sens,0),Vector2(x*sens,14)]),c)

func basculer_commandes() -> void:
	panneau_entrees.visible = not panneau_entrees.visible
	_teinter(legende, panneau_entrees.visible)

func afficher_lignes(bots: Array, _tours: int) -> void:
	while revue.lignes.get_child_count() < bots.size():
		var b := S.bouton(revue.lignes, "", func(): pass)
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(314, 49)
		b.add_theme_font_size_override("font_size", 23)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.pressed.connect(func(): revue._suivre(b.get_meta("pilote")))
		var rang := S.texte(b, 23)
		S.placer(rang, 14, 0, 30, 49)
		rang.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		S.placer(S.image(b, ""), 46, 3, 43, 43)
	for i in revue.lignes.get_child_count():
		var b: Button = revue.lignes.get_child(i)
		b.visible = i < bots.size()
		if not b.visible: continue
		var e: Dictionary = bots[i]
		var cle: String = revue._cle(e)
		var actif: bool = cle == revue.suivi
		var kart: Kart = revue._kart(cle)
		var skin := kart.skin.nom if kart and kart.skin else ""
		if b.get_meta("etat", []) == [cle, actif, skin]: continue
		b.set_meta("etat", [cle, actif, skin])
		b.set_meta("pilote", cle)
		b.text = revue._nom(cle)
		b.get_child(0).text = str(i+1)
		b.get_child(0).add_theme_color_override("font_color", S.SOMBRE if actif else S.CREME)
		var pilote: String = revue.hud.ligne_hud(e, "").pilote
		b.get_child(1).texture = load(S.portrait(pilote))
		for etat in ["normal", "hover", "pressed"]:
			var style := S.boite(S.CITRON if actif else Color("23564e") if etat != "normal" else Color.TRANSPARENT, 11)
			style.content_margin_left = 100
			b.add_theme_stylebox_override(etat, style)
			b.add_theme_color_override("font_color" if etat == "normal" else "font_" + etat + "_color", S.SOMBRE if actif else S.CREME)
	positions.size.y = bots.size()*53 + 15

func _adapter() -> void:
	if not is_node_ready(): return
	var mobile := preload("res://ui/hud/commandes_tactiles.gd").disponible() or size.y < 500 or size.x / maxf(1, size.y) > 1.95
	var e := minf(size.x / (1688.0 if mobile else 1920.0), size.y / (780.0 if mobile else 1080.0))
	if e <= 0: return
	cadre.scale = Vector2.ONE * e
	cadre.size = size / e
	var w := cadre.size.x
	var h := cadre.size.y
	S.placer(entete, 50, 40, 432, 70)
	S.placer(statut, 18, 0, 104, 70)
	S.placer(horloge, w / 2 - 180, 40, 360, 78)
	S.placer(revue.chrono, 12, 0, 203, 78)
	revue.chrono.add_theme_font_size_override("font_size", 36)
	S.placer(revue.sous_titre, 218, 0, 132, 78)
	revue.sous_titre.add_theme_font_size_override("font_size", 22)
	S.placer(positions, w - 386, 40, 336, maxi(1, revue.lignes.get_child_count())*53+15)
	S.placer(revue.lignes, 11, 9, 314, 0)
	S.placer(panneau_entrees, 50, h - 400, 330, 200)
	S.placer(revue.commandes, 15, 12, 300, 172)
	var largeur := 1320 if mobile else 1220
	var diametre := 88 if mobile else 70
	menu.visible = mobile
	S.placer(barre, (w - largeur) / 2, h - diametre - 61, largeur, diametre+24)
	S.placer(boutons, 12, 12, largeur - 24, diametre)
	for n in boutons.get_children():
		if n is Button: n.custom_minimum_size = Vector2(diametre, diametre)
	S.placer(revue.annonce, w / 2 - 250, h * .30, 500, 140)
	S.placer(revue.bilan, w / 2 - 430, h / 2 - 180, 860, 360)
	S.placer(timeline, 0, h - 8, w, 8)

func _process(_delta: float) -> void:
	lecture.text = "▶" if revue.lecture_suspendue else "Ⅱ"
	timeline.value = float(revue.curseur) / maxi(1, revue._nombre())
