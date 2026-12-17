extends Control
## Le tableau source conserve ses règles de classement et les retours du serveur.
const S := preload("res://ui/refonte/en_jeu/style.gd")
const UI := preload("res://ui/refonte/depart/ecrans.gd")
const A := preload("res://modes/course/affichage.gd")
const PODIUM := preload("res://ui/refonte/en_jeu/podium.gd")
const SOMBRE := Color("082e2b")
const MEDAILLES := [Color("ffcf47"), Color("dce5ed"), Color("ee945f")]
var hud: CanvasLayer
var cadre := Control.new()
var titre: Label
var contexte: Label
var illustration := PODIUM.new()
var second := PODIUM.new()
var soleil: Control
var ombres := Control.new()
var vainqueur: Label
var mention: Label
var marque: Label
var precision: Label
var resume: Label
var suite: Label
var tableau: Panel
var defile := ScrollContainer.new()
var lignes := VBoxContainer.new()
var pied: Panel
var jauge: Panel
var quitter: Button
var dernier := []
var final := false
var gagnants: Array = []
var notifications: Control
var duree := 1
var donnees: Array = []
var colonnes := 0

func _label(parent: Control, taille: int, couleur := S.CREME) -> Label:
	var l := S.texte(parent, taille, couleur)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(cadre)
	cadre.mouse_filter = MOUSE_FILTER_IGNORE
	preload("res://ui/refonte/depart/fond.gd").installer(self, false)
	var logo := Control.new()
	logo.name = "Logo"
	logo.mouse_filter = MOUSE_FILTER_IGNORE
	cadre.add_child(logo)
	UI.logo_ombre(logo, Rect2(0,0,240,115))
	titre = _label(cadre, 68)
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	S.ombrer(titre, 10, 7)
	contexte = _label(S.panneau(cadre, SOMBRE, 40), 28)
	_drapeau(contexte.get_parent())
	soleil = S.rayons(cadre, .23, Color("fff6b8"))
	ombres.mouse_filter = MOUSE_FILTER_IGNORE
	cadre.add_child(ombres)
	ombres.draw.connect(_ombres)
	cadre.add_child(illustration)
	second.miroir = true
	cadre.add_child(second)
	var plaque := S.panneau(cadre, Color("ffdb58"), 15, SOMBRE)
	var fond_plaque := plaque.get_theme_stylebox("panel") as StyleBoxFlat
	fond_plaque.shadow_color = Color("04262390")
	fond_plaque.shadow_size = 4
	fond_plaque.shadow_offset = Vector2(0, 7)
	plaque.rotation_degrees = -4
	mention = _label(plaque, 34, SOMBRE)
	UI.icone(plaque, "Classements", Rect2(20, 10, 46, 46), SOMBRE)
	vainqueur = _label(cadre, 68)
	S.ombrer(vainqueur, 11, 6)
	marque = _label(cadre, 31, S.CITRON)
	marque.add_theme_stylebox_override("normal", S.boite(SOMBRE, 30))
	tableau = S.panneau(cadre, SOMBRE, 29, Color("9cdcc8"))
	tableau.add_child(defile)
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.follow_focus = true
	defile.add_child(lignes)
	lignes.size_flags_horizontal = SIZE_EXPAND_FILL
	lignes.add_theme_constant_override("separation", 4)
	pied = S.panneau(cadre, SOMBRE, 0)
	jauge = S.panneau(pied, S.CITRON, 0)
	precision = _label(pied, 21, S.PALE)
	resume = _label(pied, 31)
	suite = _label(pied, 32, S.CITRON)
	suite.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	quitter = S.bouton(pied, "Quitter", confirmer_sortie)
	var touche := _label(quitter, 25, SOMBRE)
	touche.text = "Échap"
	touche.add_theme_stylebox_override("normal", S.boite(S.CREME, 9))
	S.placer(touche, 5, 14, 99, 42)
	notifications = preload("res://ui/refonte/en_jeu/notifications.gd").new()
	notifications.hud = hud
	add_child(notifications)
	notifications.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_adapter)
	hide()

func _ombres() -> void:
	for kart in [illustration, second]:
		if not kart.visible: continue
		var point: Vector2 = kart.position + kart.size * Vector2(.5,.82)
		ombres.draw_set_transform(point, .13, Vector2(1,.24))
		for i in 12:
			ombres.draw_circle(Vector2.ZERO, kart.size.x * (.47-i*.018), Color("001b1b16"))

func confirmer_sortie() -> void:
	hud.pause_menu.basculer(true)
	hud.pause_menu.confirmer()

func _drapeau(parent: Control) -> void:
	parent.draw.connect(func():
		for j in 3:
			for i in 4:
				if (i+j)%2 == 0:
					parent.draw_rect(Rect2(26+(3-i)*10+j*3, 19+j*10, 10, 10), S.CITRON))

func _process(_delta: float) -> void:
	var source: Control = hud.get_node("%Tableau")
	source.modulate.a = 0
	visible = source.visible and not hud.pause_menu.visible and hud.partie.revue.is_empty()
	if not visible:
		if hud.partie.phase != "scores": dernier.clear()
		return
	if hud.touches: hud.touches.hide()
	var partie: Node = hud.partie
	final = partie.phase == "scores"
	var grille: GridContainer = hud.get_node("%Lignes")
	var cellules: Array = []
	for cellule in grille.get_children(): cellules.append(cellule.text)
	var nom_titre: String = hud.get_node("%Titre").text
	var cle := [nom_titre, cellules, grille.columns, final]
	var restant: int = partie._temps_restant_ms()
	if cle != dernier:
		if dernier.is_empty() or not dernier[-1]: duree = maxi(1, restant)
		dernier = cle
		colonnes = grille.columns
		donnees = cellules
		_preparer(nom_titre)
		_adapter()
	if final:
		suite.text = "Suite dans %d s" % ceili(restant / 1000.0)
		jauge.size.x = cadre.size.x * clampf(float(restant)/duree, 0, 1)

func _preparer(source: String) -> void:
	var partie: Node = hud.partie
	var course = partie.course
	titre.text = "Résultats de la course" if course else "Résultats de la bataille"
	if not final: titre.text = source
	precision.text = ""
	if course:
		contexte.text = "%s · %d cc" % [course.piste.get_meta("nom", "Course"), course.cylindree]
		if course.speedrun:
			titre.text = "Résultats du Speedrun"
			precision.text = source.replace("\n","   ·   ")
		else:
			precision.text = source.trim_prefix(titre.text).trim_prefix(" • ").strip_edges()
	else:
		contexte.text = preload("res://arenes/catalogue.gd").nom(partie.arene_id)
	gagnants.clear()
	resume.text = ""
	marque.text = ""
	var resultats: Array = partie.resultat.get("lignes", []) if final else []
	var premier := 0
	var place := 0
	for i in resultats.size():
		var e: Dictionary = resultats[i]
		var gagne: bool = e.get("gagnant", false)
		if course:
			var temps := int(e.get("temps", 0))
			if temps > 0 and not premier: premier = temps
			gagne = temps > 0 and temps == premier
		if gagne: gagnants.append(e)
		if e.id == multiplayer.get_unique_id():
			place = i+1
			resume.text = "%d points" % e.get("points", 0) if course else _eliminations(e.eliminations)
	if place:
		var rang := "1ᵉʳ ex æquo" if place <= gagnants.size() and gagnants.size() > 1 else ("%d%s place" % [place, "ʳᵉ" if place == 1 else "ᵉ"])
		if course and not resultats[place-1].temps: rang = "Non classé"
		resume.text = rang + " · " + resume.text
	var noms := PackedStringArray()
	var karts: Array = [illustration, second]
	for i in 2:
		var skin: KartSkin
		if i < gagnants.size() and gagnants.size() <= 2:
			var e: Dictionary = gagnants[i]
			noms.append(hud.ligne_hud(e, "").nom)
			var kart := partie.get_node_or_null("Karts/" + str(e.id)) as Kart
			if kart: skin = kart.skin
		karts[i].afficher(skin)
		karts[i].visible = skin != null
	mention.text = "Victoire ex æquo" if gagnants.size() > 1 else "Vainqueur"
	vainqueur.text = " et ".join(noms) if gagnants.size() <= 2 else "%d vainqueurs" % gagnants.size()
	if gagnants.is_empty():
		vainqueur.text = "Aucun pilote classé"
		mention.text = "Course non terminée" if course else "Partie terminée"
	else:
		marque.text = A.temps(gagnants[0].temps) if course else _eliminations(gagnants[0].eliminations)

func _eliminations(n: int) -> String:
	return "%d élimination%s" % [n, "s" if n > 1 else ""]

func _ajuster(l: Label, taille: int, largeur: float) -> void:
	while taille > 18 and S.POLICE.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > largeur: taille -= 1
	l.add_theme_font_size_override("font_size", taille)

func _adapter() -> void:
	if not is_node_ready() or not colonnes: return
	var mobile := hud.touches != null or size.x / maxf(1, size.y) > 1.95
	var e := minf(size.x / (1688.0 if mobile else 1920.0), size.y / (780.0 if mobile else 1080.0))
	if e <= 0: return
	cadre.scale = Vector2.ONE * e
	cadre.size = size / e
	var w := cadre.size.x
	var h := cadre.size.y
	var haut := 124 if mobile else 184
	var bas := 96 if mobile else 126
	var l := roundf(w * .36)
	var milieu := l * .53
	var bas_carte := h - bas - 26
	var largeur := w - l - 69 if final else 1100.0
	get_node("FondRefonte").visible = final
	for n in [cadre.get_node("Logo"), soleil, mention.get_parent(), vainqueur, marque, contexte.get_parent(), pied, precision]:
		n.visible = final
	var logo := cadre.get_node("Logo") as Control
	logo.scale = Vector2.ONE * (.77 if mobile else 1.0)
	logo.position = Vector2(63, 16 if mobile else 31)
	var debut := 262 if mobile else 338
	S.placer(titre, debut if final else 66, 0, w - debut - 584, haut)
	_ajuster(titre, 68, titre.size.x)
	S.placer(contexte.get_parent(), w - 520, (haut-68)/2, 450, 68)
	S.placer(contexte, 78, 0, 350, 68)
	_ajuster(contexte, 28, 350)
	S.placer(tableau, l if final else (w-largeur)/2, haut, largeur, bas_carte-haut)
	S.placer(defile, 16, 12, largeur-32, tableau.size.y-24)
	S.placer(soleil, milieu - 540, (haut+bas_carte)/2 - 540, 1080, 1080)
	var plaque := mention.get_parent() as Control
	var longueur := S.POLICE.get_string_size(mention.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x + 98
	plaque.pivot_offset = Vector2(longueur/2, 33)
	S.placer(plaque, milieu-longueur/2, haut+6, longueur, 66)
	S.placer(mention, 72, 0, longueur-90, 66)
	var duo := gagnants.size() == 2
	var cote := minf(l*.92, (bas_carte-haut-150)*1.13)
	var centre := (haut + bas_carte - 51)/2
	ombres.queue_redraw()
	if duo:
		cote *= .70
		S.placer(illustration, milieu-cote*.76, centre-cote*.62, cote, cote)
		S.placer(second, milieu-cote*.24, centre-cote*.36, cote, cote)
	else:
		S.placer(illustration, milieu-cote/2, centre-cote/2, cote, cote)
	S.placer(vainqueur, 48, bas_carte-148 if illustration.visible else centre-40, l-64, 87)
	_ajuster(vainqueur, 67, l-68)
	var largeur_marque := S.POLICE.get_string_size(marque.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 31).x + 52
	S.placer(marque, milieu-largeur_marque/2, vainqueur.position.y+90, largeur_marque, 52)
	marque.visible = final and not marque.text.is_empty()
	S.placer(pied, 0, h-bas, w, bas)
	S.placer(jauge, 0, 0, w, 7)
	S.placer(quitter, 64, (bas-70)/2, 187 if mobile else 255, 70)
	quitter.get_child(0).visible = not mobile
	UI.teinter(quitter, Color("23564e") if mobile else Color.TRANSPARENT, S.CREME, 36)
	if not mobile: quitter.get_theme_stylebox("normal").content_margin_left = 102
	var note := not precision.text.is_empty()
	S.placer(resume, w/2-450, (bas-56)/2 - (14 if note else 0), 900, 56)
	S.placer(precision, w/2-500, bas/2+8, 1000, 35)
	_ajuster(precision, 21, 1000)
	S.placer(suite, w - 475, (bas-70)/2, 400, 70)
	_remplir()

func _remplir() -> void:
	for n in lignes.get_children():
		lignes.remove_child(n)
		n.queue_free()
	var course := colonnes == 5
	var top: bool = not donnees.is_empty() and donnees[0] == "Top 10"
	var source: Array = hud.partie.resultat.get("lignes", []) if final else hud.dernier_classement
	if top: source = hud.partie.course.bilan.get("top", [])
	var total := maxi(0, donnees.size()/colonnes - 1)
	var hauteur := floorf((defile.size.y-59)/maxi(8,total))-4
	var index := 0
	var largeur := defile.size.x
	for i in range(0, donnees.size(), colonnes):
		var valeurs := donnees.slice(i, i + colonnes)
		if not course: valeurs.push_front("Rang" if not i else str(index+1))
		var e := {}
		if i and valeurs[1].trim_prefix("★ ") != "Humpty Dumpty" and index < source.size():
			e = source[index]
			index += 1
			if not top and index <= gagnants.size(): valeurs[0] = "1"
		elif i: valeurs[0] = "—"
		var local: bool = (e.get("id",0) == multiplayer.get_unique_id()) if not top else (e.get("pseudo","") == hud.partie.course.bilan.get("personnel",{}).get("pseudo",""))
		var row := Panel.new()
		row.custom_minimum_size.y = hauteur if i else 49
		row.add_theme_stylebox_override("panel", S.boite(S.CITRON if local else Color("123e39") if i else Color.TRANSPARENT, 15))
		lignes.add_child(row)
		var couleur := S.SOMBRE if local else S.CREME if i else S.PALE
		var taille := 24 if not i else 30
		var rang := _label(row, taille, couleur)
		rang.text = valeurs[0]
		var medaille := rang.text.to_int()
		var cote := minf(51, row.custom_minimum_size.y-4)
		S.placer(rang, 46-cote/2, (row.custom_minimum_size.y-cote)/2, cote, cote)
		if not i: S.placer(rang, 2, 0, 94, 49)
		if medaille in [1,2,3]:
			rang.add_theme_color_override("font_color", S.SOMBRE)
			_medaille(rang, MEDAILLES[medaille-1])
		var nom := _label(row, taille, couleur)
		nom.text = str(valeurs[1]).trim_prefix("★ ") if i else "Pilote"
		if not e.is_empty():
			var pilote: String = e.get("pilote","googoo") if top else hud.ligne_hud(e,"").pilote
			if not top: nom.text = hud.ligne_hud(e,"").nom
			S.placer(S.image(row, S.portrait(pilote)), 96, 1, 60, row.custom_minimum_size.y-2)
		var fin := largeur * (.44 if course else .525)
		var x := 168 if i else 103
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		S.placer(nom, x, 0, fin-x, row.custom_minimum_size.y)
		_ajuster(nom, taille, fin-x-(95 if local else 0))
		if local:
			var vous := _label(row, 18)
			vous.text = "Vous"
			vous.add_theme_stylebox_override("normal", S.boite(SOMBRE, 18))
			var texte := S.POLICE.get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nom.get_theme_font_size("font_size")).x
			nom.size.x -= 93
			S.placer(vous, minf(fin-83, x+texte+14), (hauteur-31)/2, 73, 31)
		var fractions := [.4,.4,.2] if course else [.5,.5]
		var gauche := fin
		for j in fractions.size():
			var l := _label(row, taille, couleur)
			l.text = valeurs[j+2]
			var espace: float = (largeur-fin) * fractions[j]
			S.placer(l, gauche, 0, espace, row.custom_minimum_size.y)
			_ajuster(l, taille, espace-8)
			gauche += espace

func _medaille(rang: Label, teinte: Color) -> void:
	var disque := Control.new()
	disque.show_behind_parent = true
	disque.mouse_filter = MOUSE_FILTER_IGNORE
	rang.add_child(disque)
	disque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	disque.draw.connect(func():
		var c := disque.size/2
		var rayon := minf(c.x, c.y)-2
		if rayon <= 0: return
		disque.draw_circle(c+Vector2(0, 4), rayon+2, Color("001c1a8c"), true, -1, true)
		var points := PackedVector2Array()
		var couleurs := PackedColorArray()
		for i in 40:
			var v := Vector2.from_angle(i*TAU/40)
			points.append(c+v*rayon)
			couleurs.append(teinte.lightened(.42).lerp(teinte.darkened(.13), (v.y+1)/2))
		disque.draw_polygon(points, couleurs)
		disque.draw_arc(c, rayon, 0, TAU, 48, Color.WHITE, 2.5, true))
