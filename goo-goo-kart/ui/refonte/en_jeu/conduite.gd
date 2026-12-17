extends Control
## Contrôles natifs. Le HUD conserve le calcul des données et ses effets.
const S := preload("res://ui/refonte/en_jeu/style.gd")
const OBJETS := {"Knacki froide":"knacki", "Eau gazeuse à prouts":"eau", "Salve de pop-ups":"popups", "Bouclier":"bouclier", "Mine glitch":"mine", "Confiture de fraises":"fraises", "Confiture de pommes":"pommes", "Crâne FAAAH":"crane", "Sauce Lawin":"lawin", "Caca boudin":"caca", "Drone de combat":"drone"}
const FOND := Color("082e2bf2")
const BLEU := Color("afe5f6")
const ROUGE := Color("ff8689")
var tactile := false
var panneaux := {}
var donnees := {}
var cadre := Control.new()
var cartes := {}
var textes := {}
var images := {}
var lignes: VBoxContainer
var fil: VBoxContainer
var barre: ProgressBar
var recharge: ProgressBar
var dernieres_lignes: Array = []
var dernier_fil: Array = []
var salon: Control
var hud: CanvasLayer

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	cadre.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(cadre)
	for nom in ["classement", "horloge", "record", "tour", "vie", "objet", "pouvoir", "alerte", "resume"]:
		cartes[nom] = S.panneau(cadre, FOND, 16)
	var tour := S.boite(FOND, 16)
	tour.shadow_color = Color("007a68c0")
	tour.shadow_offset = Vector2(0, 5)
	tour.shadow_size = 3
	cartes.tour.add_theme_stylebox_override("panel", tour)
	var bataille := tour.duplicate() as StyleBoxFlat
	bataille.border_color = S.VERT
	bataille.set_border_width_all(3)
	cartes.horloge.set_meta("bataille", bataille)
	cartes.horloge.set_meta("course", S.boite(FOND, 16))
	var bandeau := S.panneau(cartes.classement, S.VERT, 11)
	S.placer(bandeau, 7, 7, 356, 46)
	_drapeau(bandeau, 12, 9, 30)
	_drapeau(cartes.tour, 18, 13, 36)
	lignes = VBoxContainer.new()
	lignes.add_theme_constant_override("separation", 3)
	cartes.classement.add_child(lignes)
	S.placer(lignes, 7, 56, 356, 156)
	var parents := {"titre":bandeau, "colonne":bandeau, "chrono":cartes.horloge, "categorie":cartes.horloge,
		"meilleur":cartes.record, "valeur":cartes.record, "position":cadre, "suffixe":cadre, "total":cadre, "tour":cartes.tour,
		"pv":cartes.vie, "pv_max":cartes.vie, "vie":cartes.vie, "resume":cartes.resume,
		"objet":cartes.objet, "pouvoir":cartes.pouvoir, "statut":cartes.pouvoir, "alerte":cartes.alerte, "sous":cartes.alerte, "ecart":cadre}
	for nom in parents:
		var l := S.texte(parents[nom], 28)
		textes[nom] = l
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for nom in ["titre", "categorie", "vie", "pv_max"]:
		textes[nom].horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for nom in ["colonne", "pouvoir", "statut", "pv", "chrono"]:
		textes[nom].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	textes.categorie.add_theme_color_override("font_color", BLEU)
	textes.meilleur.add_theme_color_override("font_color", BLEU)
	textes.titre.text = "Classement"
	textes.pv_max.text = "/ 100 PV"
	textes.statut.add_theme_color_override("font_color", S.CITRON)
	textes.resume.add_theme_color_override("font_color", S.CITRON)
	for nom in ["position", "suffixe", "total"]:
		var l: Label = textes[nom]
		l.add_theme_color_override("font_color", S.CREME if nom == "total" else S.CITRON)
		l.add_theme_color_override("font_outline_color", Color("052622"))
		l.add_theme_constant_override("outline_size", 20 if nom == "position" else 13)
		l.add_theme_color_override("font_shadow_color", Color("021a17aa"))
		l.add_theme_constant_override("shadow_offset_y", 6)
		l.add_theme_constant_override("shadow_outline_size", 10)
	for nom in ["objet", "pouvoir"]:
		var touche := S.texte(cartes[nom], 27, S.SOMBRE)
		textes["touche_" + nom] = touche
		touche.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		touche.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		touche.add_theme_stylebox_override("normal", S.boite(S.CITRON if nom == "pouvoir" else S.CREME, 10))
		var disque := Control.new()
		disque.mouse_filter = MOUSE_FILTER_IGNORE
		cartes[nom].add_child(disque)
		cartes["disque_" + nom] = disque
		disque.draw.connect(_disque.bind(disque, nom))
		images[nom] = S.image(disque, "")
	barre = ProgressBar.new()
	recharge = ProgressBar.new()
	for b in [barre, recharge]:
		b.show_percentage = false
		b.add_theme_stylebox_override("background", S.boite(Color("#516867"), 5))
		b.add_theme_stylebox_override("fill", S.boite(S.CITRON, 5))
	cartes.vie.add_child(barre)
	cartes.pouvoir.add_child(recharge)
	recharge.hide()
	barre.modulate.a = 0

	cartes.vie.draw.connect(_segments)
	fil = VBoxContainer.new()
	fil.mouse_filter = MOUSE_FILTER_IGNORE
	fil.add_theme_constant_override("separation", 6)
	cadre.add_child(fil)
	resized.connect(_adapter)
	if get_parent() and get_parent().get_parent() is CanvasLayer:
		hud = get_parent().get_parent()
		salon = preload("res://ui/refonte/en_jeu/salon.gd").new()
		salon.hud = hud
		add_child(salon)
		salon.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_adapter()

func prechauffer() -> Array[Texture2D]:
	var textures: Array[Texture2D] = []
	cadre.hide()
	custom_minimum_size = Vector2(64, 64)
	var index := 0
	var noms: Array = OBJETS.values()
	noms.append_array(["googoo", "hmigo", "remy", "carbo", "aleatoire", "dj_alpinus", "margeniol", "vinaigre"])
	for nom: String in noms:
		var chemin := S.portrait(nom) if nom in ["googoo", "hmigo", "remy", "carbo", "aleatoire", "dj_alpinus", "margeniol", "vinaigre"] else "res://ui/hud/%s.webp" % nom
		var icone := S.image(self, chemin)
		textures.append(icone.texture)
		S.placer(icone, (index % 8) * 8, (index / 8) * 8, 8, 8)
		index += 1
	for taille in [18, 22, 26, 30, 38, 42, 100]:
		var l := S.texte(self, taille)
		l.text = "Classement Écart Prêt Rémy 0123456789:./ᵉʳ"
		S.placer(l, 0, 0, 128, 96)
	return textures

func afficher(etat: Dictionary) -> void:
	donnees = etat
	if not is_node_ready(): return
	var course: bool = etat.get("course", false)
	var tableau: bool = etat.get("tableau", false)
	cartes.classement.visible = not tactile and not tableau
	var depart: bool = etat.get("depart", false)
	for cle in ["position", "suffixe", "total"]: textes[cle].visible = course
	cartes.tour.visible = course
	cartes.vie.visible = not course
	cartes.resume.visible = tactile and not course
	var equipement: bool = not depart and not etat.get("speedrun", false) and not (hud and hud.touches and (hud.touches.a_pied or hud.touches.visee_aerienne))
	cartes.objet.visible = equipement and etat.get("objets", true)
	cartes.pouvoir.visible = equipement
	textes.colonne.text = ("Grille" if depart else "Écart au 1ᵉʳ") if course else "Éliminations"
	if cartes.horloge.get_meta("mode_course", not course) != course:
		cartes.horloge.set_meta("mode_course", course)
		cartes.horloge.add_theme_stylebox_override("panel", cartes.horloge.get_meta("course" if course else "bataille"))
	textes.categorie.text = "%d cc" % etat.get("cylindree", 500) if course else "Temps restant"
	textes.chrono.text = etat.get("temps", "")
	cartes.record.visible = course and not depart and etat.get("record", "—") not in ["—", ""]
	textes.meilleur.text = "Meilleur tour"
	textes.valeur.text = etat.get("record", "")
	var rang := str(etat.get("rang", "")).to_int()
	textes.position.text = str(rang) if rang else "?"
	textes.suffixe.text = "er" if rang == 1 else "e"
	textes.total.text = "/ %d" % etat.get("total", 0)
	textes.tour.text = "Tour " + etat.get("tour", "")
	var pv: int = etat.get("pv", 100)
	textes.pv.text = str(pv)
	textes.vie.text = "Vie critique" if pv < 25 else "Vie"
	textes.pv.add_theme_color_override("font_color", ROUGE if pv < 25 else S.CITRON)
	if barre.value != pv or not cartes.vie.has_meta("pv"):
		cartes.vie.set_meta("pv", pv)
		barre.value = pv
		cartes.vie.add_theme_stylebox_override("panel", S.boite(Color("380f1bf5") if pv < 25 else FOND, 19, ROUGE if pv < 25 else S.PALE))
		cartes.vie.queue_redraw()
	var nom: String = etat.get("arme", "")
	textes.objet.text = ("Emplacement vide" if nom.is_empty() else nom) + (" × %d" % etat.get("charges", 0) if nom == "Triple turbo" else "")
	var texture: String = "res://ui/hud/%s.webp" % OBJETS.get(nom, "")
	images.objet.texture = load(texture) if ResourceLoader.exists(texture) else null
	textes.pouvoir.text = "GooGoo Time" if course else etat.get("pouvoir", "GooGoo Time")
	var pct: int = etat.get("pct", -1)
	textes.statut.text = "Prêt" if pct == 100 else ("%d s" % etat.get("sec", 0) if pct >= 0 else "Passif")
	textes.touche_objet.text = Commandes.texte("objet").get_slice("   ·   ", 0)
	textes.touche_pouvoir.text = Commandes.texte("googoo_time").get_slice("   ·   ", 0)
	texture = S.portrait(etat.get("pilote", "googoo"))
	images.pouvoir.texture = load(texture) if ResourceLoader.exists(texture) else null
	recharge.value = maxi(0, pct)
	var texte: String = etat.get("alerte", "")
	if texte.is_empty(): texte = etat.get("verrou", "")
	cartes.alerte.visible = not texte.is_empty() and not tableau
	textes.alerte.text = texte.get_slice("\n", 0)
	textes.sous.text = texte.get_slice("\n", 1) if "\n" in texte else ""
	textes.alerte.add_theme_color_override("font_color", S.SOMBRE)
	textes.sous.add_theme_color_override("font_color", S.SOMBRE)
	var danger := "MAUVAIS SENS" in texte or "ORDRE" in texte
	cartes.alerte.add_theme_stylebox_override("panel", S.boite(Color("#ff7f87") if danger else S.CITRON, 18))
	textes.ecart.text = etat.get("ecart_record", "")
	if not str(etat.get("tour_ecoule", "")).is_empty(): textes.ecart.text = "Tour en cours   " + etat.tour_ecoule
	textes.ecart.visible = not tableau and not textes.ecart.text.is_empty()
	_actualiser_lignes(etat.get("lignes", []))
	_actualiser_fil(etat.get("fil", []))
	fil.visible = not tableau
	_adapter()
	if salon:
		salon.actualiser()
		cadre.visible = not salon.visible and not hud.pause_menu.visible

func _actualiser_lignes(nouvelles: Array) -> void:
	if nouvelles == dernieres_lignes and lignes.get_meta("depart", false) == donnees.get("depart", false): return
	lignes.set_meta("depart", donnees.get("depart", false))
	dernieres_lignes = nouvelles.duplicate(true)
	for n in lignes.get_children(): lignes.remove_child(n); n.queue_free()
	var moi := 0
	for i in nouvelles.size():
		if nouvelles[i].get("moi", false): moi = i
	var debut := clampi(moi - 1, 0, maxi(0, nouvelles.size() - 3))
	for i in range(debut, mini(nouvelles.size(), debut + 3)):
		var e: Dictionary = nouvelles[i]
		var row := PanelContainer.new()
		row.custom_minimum_size = Vector2(356, 50)
		row.add_theme_stylebox_override("panel", S.boite(S.CITRON if e.moi else Color.TRANSPARENT, 12))
		lignes.add_child(row)
		var hbox := HBoxContainer.new()
		row.add_child(hbox)
		var couleur := S.SOMBRE if e.moi else S.CREME
		var rang := S.texte(hbox, 26, couleur)
		rang.text = str(i + 1)
		rang.custom_minimum_size.x = 48
		rang.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		S.image(hbox, S.portrait(e.pilote)).custom_minimum_size = Vector2(45, 45)
		var nom := S.texte(hbox, 26, couleur)
		nom.text = e.nom
		hbox.add_theme_constant_override("separation", 6)
		nom.size_flags_horizontal = SIZE_EXPAND_FILL
		var score := S.texte(hbox, 24, couleur if e.moi else BLEU)
		score.text = "" if e.score == "—" or donnees.get("depart", false) else (e.score + " s" if donnees.course else e.score)
		for label in [rang, nom, score]: label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if e.moi and not donnees.course:
			textes.resume.text = "%d%s · %s élimination%s" % [i+1, "er" if i == 0 else "e", e.score, "s" if int(e.score) > 1 else ""]
		var marge := Control.new()
		marge.custom_minimum_size.x = 8
		hbox.add_child(marge)
		score.custom_minimum_size.x = 96 if not score.text.is_empty() and donnees.course else 30
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _actualiser_fil(nouveau: Array) -> void:
	if nouveau == dernier_fil: return
	dernier_fil = nouveau.duplicate()
	for n in fil.get_children(): fil.remove_child(n); n.queue_free()
	for texte: String in nouveau:
		var ligne := HBoxContainer.new()
		ligne.alignment = BoxContainer.ALIGNMENT_END
		fil.add_child(ligne)
		var bulle := PanelContainer.new()
		ligne.add_child(bulle)
		var fond := S.boite(FOND, 13)
		fond.set_content_margin_all(10)
		bulle.add_theme_stylebox_override("panel", fond)
		var contenu := HBoxContainer.new()
		bulle.add_child(contenu)
		contenu.add_theme_constant_override("separation", 0)
		var fin := texte.find(" a ")
		if fin < 0: fin = texte.find(" s'est ")
		var largeur := 490.0
		if fin > 0:
			var pilote := S.texte(contenu, 22, S.CITRON)
			pilote.text = texte.left(fin)
			pilote.custom_minimum_size.x = minf(224, ceilf(S.POLICE.get_string_size(pilote.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x)+2)
			largeur -= pilote.custom_minimum_size.x
			texte = texte.substr(fin)
		var suite := S.texte(contenu, 22)
		suite.text = texte
		suite.custom_minimum_size.x = minf(largeur, ceilf(S.POLICE.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x)+3)


func _placer_texte(nom: String, x: float, y: float, w: float, h: float, taille: int) -> void:
	S.placer(textes[nom], x, y, w, h)
	while taille > 18 and S.POLICE.get_string_size(textes[nom].text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > w:
		taille -= 1
	textes[nom].add_theme_font_size_override("font_size", taille)

func _adapter() -> void:
	if not is_node_ready(): return
	var e := minf(size.x / (1688.0 if tactile else 1920.0), size.y / (780.0 if tactile else 1080.0))
	if e <= 0: return
	cadre.scale = Vector2.ONE * e
	cadre.size = size / e
	var w := cadre.size.x
	var h := cadre.size.y
	var bord := 80.0 if tactile else 48.0
	S.placer(cartes.classement, bord, 44, 370, 220)
	_placer_texte("titre", 52, 0, 170, 46, 26)
	_placer_texte("colonne", 216, 0, 126, 46, 19)
	var course: bool = donnees.get("course", true)
	var centre := tactile or not course
	var x := (w - 360) / 2 if centre else w - bord - 360
	var y := 32 if tactile else 44
	S.placer(cartes.horloge, x, y, 360, 70)
	_placer_texte("categorie", 20, 0, 90 if course else 178, 70, 23)
	_placer_texte("chrono", 104 if course else 193, 0, 237 if course else 146, 70, 45 if course else 49)
	S.placer(cartes.record, x + 24, y + 78, 336, 46)
	_placer_texte("meilleur", 10, 0, 167, 46, 23)
	_placer_texte("valeur", 180, 0, 145, 46, 23)
	var haut := 12.0 if tactile else h - 203.0
	_placer_texte("position", bord - 9, haut, 104, 165, 143)
	_placer_texte("suffixe", bord + 75, haut + 11, 64, 81, 65)
	_placer_texte("total", bord + 98, haut + 82, 78, 63, 48)
	S.placer(cartes.tour, bord + 186, 66 if tactile else h - 110, 235, 62)
	_placer_texte("tour", 61, 0, 163, 62, 33)
	S.placer(cartes.vie, bord, 32 if tactile else h - 217, 310, 170)
	S.placer(cartes.resume, bord, 211, 310, 42)
	_placer_texte("resume", 6, 0, 298, 42, 23)
	_placer_texte("vie", 23, 8, 260, 46, 29)
	_placer_texte("pv", 68, 42, 101, 91, 67)
	_placer_texte("pv_max", 179, 69, 118, 52, 24)
	S.placer(barre, 23, 135, 264, 17)
	for cle in ["objet", "pouvoir"]:
		var pouvoir: bool = cle == "pouvoir"
		var p: Panel = cartes[cle]
		var disque: Control = cartes["disque_" + cle]
		var touche: Label = textes["touche_" + cle]
		touche.visible = not tactile
		textes[cle].visible = not tactile
		var diametre := 112.0 if pouvoir else 98.0
		if tactile and hud and hud.touches:
			var touches: Control = hud.touches
			var zone: Rect2 = touches.zones.get("googoo_time" if pouvoir else "p1_objet", Rect2())
			diametre = minf(zone.size.x, zone.size.y) * touches.echelle / e
			p.position = zone.get_center() * touches.echelle / e - Vector2.ONE * diametre / 2
			p.size = Vector2.ONE * diametre
			disque.position = Vector2.ZERO
			if not p.has_meta("tactile"):
				p.set_meta("tactile", true)
				p.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		else:
			var largeur := 278.0 if pouvoir else clampf(126 + S.POLICE.get_string_size(textes.objet.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x, 258, 435)
			S.placer(p, w - bord - largeur - 54, h - 140 if pouvoir else h - 242, largeur, 101 if pouvoir else 84)
			disque.position = Vector2(largeur - diametre / 2, (p.size.y - diametre) / 2)
			_placer_texte("touche_" + cle, 17, (p.size.y - 42) / 2, 42, 42, 27)
			if not pouvoir: _placer_texte("objet", 65, 0, largeur - 120, 84, 28)
			_placer_texte("pouvoir", 61, 12, 144, 35, 21)
			_placer_texte("statut", 61, 45, 144, 43, 30)
		disque.size = Vector2.ONE * diametre
		var marge := diametre * (.16 if pouvoir else .11)
		S.placer(images[cle], marge, marge, diametre - 2*marge, diametre - 2*marge)
		disque.queue_redraw()
		if tactile and pouvoir:
			textes.statut.visible = recharge.value < 100
			images.pouvoir.visible = not textes.statut.visible
			_placer_texte("statut", 8, 0, diametre - 16, diametre, 38)
		elif tactile and not images.objet.texture and not donnees.get("arme", "").is_empty():
			textes.objet.visible = true
			_placer_texte("objet", 10, 0, diametre - 20, diametre, 28)
	var compte: bool = donnees.get("depart", false)
	var largeur := 86 if compte else 800
	S.placer(cartes.alerte, (w - largeur) / 2, h * (0.23 if tactile else 0.18), largeur, 81 if compte else (115 if not textes.sous.text.is_empty() else 70))
	_placer_texte("alerte", 4, 0, largeur - 8, 81 if compte else 70, 47 if compte else 38)
	_placer_texte("sous", 12, 67, 776, 42, 24)
	S.placer(fil, w - 548, 127 if tactile else 44, 500, 220)
	_placer_texte("ecart", w / 2 - 300, 160, 600, 48, 26)

func _drapeau(parent: Control, x: float, y: float, cote: float) -> void:
	var drapeau := Control.new()
	drapeau.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(drapeau)
	S.placer(drapeau, x, y, cote, cote)
	drapeau.draw.connect(func():
		for j in 3:
			for i in 4:
				if (i+j)%2 == 0:
					drapeau.draw_rect(Rect2((i+(2-j)*.3)*cote/4, (j+.25)*cote/4, cote/4, cote/4), S.CREME))

func _segments() -> void:
	var panneau: Panel = cartes.vie
	var teinte := ROUGE if barre.value < 25 else S.CITRON
	if barre.value < 25:
		panneau.draw_colored_polygon(PackedVector2Array([Vector2(22,114), Vector2(44,68), Vector2(66,114)]), teinte)
		panneau.draw_line(Vector2(44,85), Vector2(44,100), S.SOMBRE, 5)
		panneau.draw_circle(Vector2(44,107), 3, S.SOMBRE)
	var vide := S.boite(Color("506460"), 4)
	var plein := S.boite(teinte, 4)
	panneau.draw_set_transform_matrix(Transform2D(Vector2.RIGHT, Vector2(-.105, 1), Vector2(24, 132)))
	for i in 10:
		var r := Rect2(26.5*i, 0, 23, 19)
		panneau.draw_style_box(vide, r)
		r.size.x *= clampf(barre.value / 10 - i, 0, 1)
		if r.size.x > 0: panneau.draw_style_box(plein, r)
	panneau.draw_set_transform_matrix(Transform2D.IDENTITY)


func _disque(d: Control, cle: String) -> void:
	var c := d.size / 2
	var r := c.x
	if r < 8: return
	var pouvoir := cle == "pouvoir"
	var couleur := S.CITRON if pouvoir else Color("83ded2")
	d.draw_circle(c, r, Color("041d1b"), true, -1, true)
	d.draw_circle(c, r-7, FOND, true, -1, true)
	d.draw_arc(c, r-7, 0, TAU, 72, Color("46736a"), 4, true)
	var fraction := recharge.ratio if pouvoir else 1.0
	if fraction > 0 and (pouvoir or images.objet.texture):
		for largeur in [24, 17, 11]:
			d.draw_arc(c, r-7, -PI/2, TAU*fraction-PI/2, 72, Color(couleur, .12 if pouvoir else .08), largeur, true)
	d.draw_arc(c, r-7, -PI/2, TAU*fraction-PI/2, 72, couleur, 6 if pouvoir else 3, true)
	if not pouvoir and not images.objet.texture:
		if donnees.get("arme", "").is_empty():
			d.draw_arc(c, .32*r, 0, TAU, 30, Color("7baba2"), 4, true)
			d.draw_line(c-Vector2.ONE*.23*r, c+Vector2.ONE*.23*r, Color("7baba2"), 4, true)
			return
		if tactile: return
		for dx in [-.25,.04]:
			d.draw_polyline(PackedVector2Array([c+Vector2(dx-.08,-.24)*r,c+Vector2(dx+.13,0)*r,c+Vector2(dx-.08,.24)*r]), couleur, 5, true)
