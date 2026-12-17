extends RefCounted

const UI := preload("res://ui/refonte/depart/ecrans.gd")

static func ouvrir(m) -> void:
	UI.entete(m, "Bots et règles")
	var onglets := UI.panneau(m.page, Rect2(775, 39, 330, 53), Color("092e29"))
	UI.ancrer(onglets, "droite")
	onglets.add_theme_stylebox_override("panel", UI.style(Color("092e29"), 27, false, false))
	var cle: String = "Speedrun" if m.mode == "Course" and m.speedrun else m.mode
	var x := 4
	for nom in ["Course", "Bataille", "Speedrun"]:
		var changer := func():
			m.mode = "Bataille" if nom == "Bataille" else "Course"
			m.speedrun = nom == "Speedrun"
			m.choix_regles()
		var largeur := 96 if nom == "Course" else 104 if nom == "Bataille" else 122
		var b := UI.bouton(m, onglets, nom, Rect2(x, 4, largeur, 45), changer, 18, true)
		if nom == cle:
			UI.teinter(b, UI.CITRON, UI.SOMBRE, 24)
			b.get_theme_stylebox("normal").shadow_size = 0
			b.get_theme_stylebox("normal").shadow_color = Color.TRANSPARENT
		x += largeur
	var gauche := UI.panneau(m.page, Rect2(46, 130, 538, 410))
	UI.ancrer(gauche, "etirer")
	var droite := UI.panneau(m.page, Rect2(609, 130, 496, 410))
	UI.ancrer(droite, "etirer")
	var decalage := 15 if cle == "Course" else 93
	var bots := ligne(gauche, "Bots", decalage)
	UI.selecteur(m, bots, func(): return str(m.bots_par_mode[cle]), func(delta):
		m.bots_par_mode[cle] = clampi(m.bots_par_mode[cle] + delta, 0, 7)
		actualiser(m), 514)
	var niveau := ligne(gauche, "Niveau des bots", decalage + 76)
	UI.selecteur(m, niveau, func(): return m.NIVEAUX[m.niveau].capitalize(), func(delta):
		m.niveau = posmod(m.niveau + delta, m.NIVEAUX.size()), 514)
	niveau.set_meta("niveau_bots", true)
	if cle == "Course":
		var fantomes := ligne(gauche, "4 fantômes", decalage + 152)
		UI.selecteur(m, fantomes, func(): return oui_non(m.fantomes), func(_delta): m.fantomes = not m.fantomes, 514)
		m.bouton_fantomes = fantomes.get_child(2)
		var rattrapage := ligne(gauche, "Objets de rattrapage", decalage + 228)
		UI.selecteur(m, rattrapage, func(): return oui_non(m.rattrapage), func(_delta): m.rattrapage = not m.rattrapage, 514)
	if cle == "Speedrun":
		var imposes := ligne(gauche, "4 fantômes", decalage + 152)
		imposes.add_theme_stylebox_override("panel", UI.style(Color("ffffff0b"), 15))
		var valeur := UI.panneau(imposes, Rect2(314, 14, 186, 46), Color("082c2a"))
		valeur.add_theme_stylebox_override("panel", UI.style(Color("082c2a"), 24))
		UI.texte(valeur, "Imposés", Rect2(0, 0, 186, 46), 22, UI.CITRON).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		var uniques := ligne(gauche, "Pilotes uniques", decalage + (304 if cle == "Course" else 152))
		UI.selecteur(m, uniques, func(): return oui_non(m.pilotes_uniques), func(_delta): m._changer_uniques(), 514)
		m.bouton_uniques = uniques.get_child(2)
	m.aide_regles = UI.texte(m.page, "", Rect2(46, 541, 1058, 30), 18)
	var valider = m.creation.bind("regles")
	var actions := [["B   Retour", valider]]
	if cle == "Bataille":
		var premier := objets(m, droite)
		actions.append(["Y   Objets", premier.grab_focus, "depart_y"])
	else:
		information_course(m, droite)
	var remettre := func():
		m.bots_par_mode[cle] = 0 if cle != "Course" else 1
		m.niveau = 1
		m.pilotes_uniques = false
		m.rattrapage = true
		m.fantomes = false
		m.objets.assign(m.COMBAT.IDS)
		m.choix_regles()
	actions.append(["X   Réinitialiser", remettre, "depart_x"])
	actions.append(["Start   Valider", valider, "depart_start"])
	UI.pied(m, actions)
	actualiser(m)
	bots.get_child(2).grab_focus()

static func oui_non(valeur: bool) -> String:
	return "Oui" if valeur else "Non"

static func ligne(parent: Control, titre: String, y: float) -> Panel:
	var p := UI.panneau(parent, Rect2(12, y, 514, 74))
	p.set_meta("regle", true)
	UI.texte(p, titre, Rect2(14, 0, 298, 74), 23)
	return p

static func coins(b: Button) -> void:
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var cadre := preload("res://ui/refonte/selections/crochets.gd").new()
	b.add_child(cadre)
	cadre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cadre.visible = false
	cadre.z_index = 1
	b.focus_entered.connect(cadre.show)
	b.focus_exited.connect(cadre.hide)

static func objets(m, parent: Control) -> Button:
	var titre := UI.texte(parent, "Objets dans les cubes ·", Rect2(18, 8, 312, 48), 23)
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var compteur := UI.texte(parent, "", Rect2(338, 8, 137, 48), 23, UI.CITRON)
	compteur.set_meta("compteur_objets", true)
	var grille := GridContainer.new()
	grille.columns = 4
	grille.add_theme_constant_override("h_separation", 10)
	grille.add_theme_constant_override("v_separation", 10)
	UI.placer(grille, parent, Rect2(18, 66, 460, 276))
	var hint := UI.texte(parent, "Choisissez les objets dans les cubes", Rect2(12, 351, 472, 48), 22, UI.CITRON)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var premier: Button
	for i in m.COMBAT.IDS.size():
		var id: String = m.COMBAT.IDS[i]
		var b := UI.bouton(m, grille, "", Rect2(0, 0, 107, 86), m._basculer_objet.bind(id))
		b.custom_minimum_size = Vector2(107, 86 * m.page.get_meta("depart_vertical", 1.0))
		b.set_meta("depart_min_y", 86.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("objet", id)
		b.tooltip_text = m.COMBAT.ARMES[i]
		var icone := TextureRect.new()
		icone.texture = load("res://ui/hud/%s.webp" % id)
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(icone)
		icone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icone.offset_left = 5
		icone.offset_right = -5
		icone.offset_top = 3
		icone.offset_bottom = -3
		var barre := ColorRect.new()
		barre.color = UI.CREME
		barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.placer(barre, b, Rect2(7, 62, 100, 5))
		barre.rotation = -.52
		coins(b)
		b.focus_entered.connect(func(): hint.text = m.COMBAT.ARMES[i])
		if premier == null:
			premier = b
	var tous := UI.bouton(m, grille, "Tout\nactiver", Rect2(0, 0, 107, 86), func():
		m.objets.assign(m.COMBAT.IDS)
		actualiser(m), 20)
	tous.custom_minimum_size = Vector2(107, 86 * m.page.get_meta("depart_vertical", 1.0))
	tous.set_meta("depart_min_y", 86.0)
	for etat in ["normal", "hover", "pressed"]:
		tous.add_theme_stylebox_override(etat, UI.style(UI.CREME, 12))
	tous.add_theme_color_override("font_color", UI.SOMBRE)
	tous.add_theme_color_override("font_focus_color", UI.SOMBRE)
	tous.add_theme_color_override("font_hover_color", UI.SOMBRE)
	tous.add_theme_color_override("font_pressed_color", UI.SOMBRE)
	coins(tous)
	tous.focus_entered.connect(func(): hint.text = "Tout activer")
	return premier

static func information_course(m, parent: Control) -> void:
	var image := UI.image(parent, Rect2(1, 1, 494, 408), true)
	image.texture = m._vignette(m.piste_id)
	var titre: String = "Speedrun" if m.speedrun else "Objets de rattrapage"
	var entete := UI.texte(parent, titre, Rect2(28, 254, 440, 42), 27, UI.CITRON)
	entete.add_theme_color_override("font_shadow_color", Color("052522"))
	entete.add_theme_constant_override("shadow_offset_y", 3)
	var description := "Diamant, Or, Argent et Bronze ne prennent aucune place. Sans objets ni pouvoirs." if m.speedrun else "Plus vous êtes loin du premier, plus les cubes vous aident avec le turbo, le triple turbo et l’aspiration."
	var texte := UI.texte(parent, description, Rect2(28, 302, 440, 99), 18 if m.tactile else 19)
	texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texte.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	texte.add_theme_constant_override("line_spacing", -2)

static func actualiser(m) -> void:
	for n in m.page.find_children("*", "Control", true, false):
		if n.has_meta("compteur_objets"):
			n.text = "%d / %d" % [m.objets.size(), m.COMBAT.IDS.size()]
		elif n.has_meta("objet"):
			var actif: bool = n.get_meta("objet") in m.objets
			for etat in ["normal", "hover", "pressed"]:
				n.add_theme_stylebox_override(etat, UI.style(UI.CREME if actif else Color("365653"), 12))
			n.get_child(0).modulate.a = 1.0 if actif else .35
			n.get_child(1).visible = not actif
		elif n.has_meta("niveau_bots"):
			var cle: String = "Speedrun" if m.mode == "Course" and m.speedrun else m.mode
			var disponible: bool = m.bots_par_mode[cle] > 0
			n.get_child(1).text = m.NIVEAUX[m.niveau].capitalize() if disponible else "–"
			n.modulate.a = 1.0 if disponible else .52
			for enfant in n.get_children():
				if enfant is Button:
					enfant.disabled = not disponible
