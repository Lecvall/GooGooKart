extends Control
## Aucun appel réseau ni sauvegarde : notifications de résultats confirmés.
const S := preload("res://ui/refonte/en_jeu/style.gd")
const A := preload("res://modes/course/affichage.gd")
const MEDAILLES := preload("res://karts/livrees/joueur.gd").MEDAILLES
var hud: CanvasLayer
var cadre := Control.new()
var carte: Panel
var titre: Label
var contexte: Label
var valeur: Label
var details: Label
var illustration: TextureRect
var continuer: Button
var vus := {}
var file: Array[Dictionary] = []
var precedente := ""
var type := ""
var focus_precedent: Control
var rayons: Control
var confettis := Control.new()
var tour: Label
var rang: Label
var classement: Label
var animation := 0.0
var ombre := ColorRect.new()
var flou := ShaderMaterial.new()
const OR := Color("ffe264")
var progression := PanelContainer.new()
var libelles_progression: Array[Label] = []

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	flou.shader = preload("res://ui/refonte/en_jeu/voile_or.gdshader")
	ombre.color = Color("#042622be")
	ombre.mouse_filter = MOUSE_FILTER_STOP
	add_child(ombre)
	ombre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(cadre)
	cadre.mouse_filter = MOUSE_FILTER_IGNORE
	rayons = S.rayons(cadre, .33)
	confettis.mouse_filter = MOUSE_FILTER_IGNORE
	cadre.add_child(confettis)
	confettis.draw.connect(_pluie)
	carte = S.panneau(cadre, S.SOMBRE, 36, S.PALE)
	carte.draw.connect(_degrade)
	titre = S.texte(carte, 58, S.CITRON)
	contexte = S.texte(carte, 30)
	valeur = S.texte(carte, 100)
	details = S.texte(carte, 30)
	tour = S.texte(carte, 29, S.CITRON)
	classement = S.texte(carte, 29)
	rang = S.texte(carte, 30, S.CITRON)
	for l in [titre, contexte, valeur, details, tour, classement, rang]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		S.ombrer(l, 0, 3)
	S.ombrer(valeur, 5, 6)
	S.ombrer(titre, 3, 4)
	illustration = S.image(carte, "res://ui/refonte/en_jeu/kart-or.png")
	carte.add_child(progression)
	var bulle := S.boite(Color("052926f2"), 45)
	bulle.content_margin_left = 34
	bulle.content_margin_right = 34
	progression.add_theme_stylebox_override("panel", bulle)
	var ligne := HBoxContainer.new()
	ligne.alignment = BoxContainer.ALIGNMENT_CENTER
	ligne.add_theme_constant_override("separation", 9)
	progression.add_child(ligne)
	for i in 3:
		var mot := S.texte(ligne, 31, OR if i == 1 else S.CREME)
		libelles_progression.append(mot)
		mot.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		mot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		S.ombrer(mot, 0, 3)
	continuer = S.bouton(cadre, "Continuer", fermer)
	for etat in ["normal", "hover", "pressed", "focus"]:
		continuer.add_theme_stylebox_override(etat, S.boite(S.CITRON if etat != "pressed" else S.CREME, 50))
		continuer.add_theme_color_override("font_color" if etat == "normal" else "font_" + etat + "_color", S.SOMBRE)
	resized.connect(_adapter)
	hide()

func _pluie() -> void:
	var couleurs := [S.CITRON, S.CREME, Color("7dfbe3"), Color("ffd451")]
	for i in (76 if type == "record" else 52):
		var x := fposmod(i*719.0 + 34*sin(animation*1.6+i), cadre.size.x)
		var y := fposmod(i*379.0 + animation*(80+i%5*21), cadre.size.y)
		confettis.draw_set_transform(Vector2(x,y), animation*1.9+i)
		confettis.draw_rect(Rect2(-3, -9, 3+absf(sin(i+animation*3))*5, 18), couleurs[i%4])

func _degrade() -> void:
	if type != "record": return
	var w := carte.size.x
	var h := carte.size.y
	if w < 72 or h < 72: return
	var coins := [Vector2(w-36, 36), Vector2(w-36, h-36), Vector2(36, h-36), Vector2(36, 36)]
	var points := PackedVector2Array()
	var couleurs := PackedColorArray()
	for i in 4:
		for j in 11:
			var point: Vector2 = coins[i] + Vector2.from_angle((i-1+j*.1)*PI/2)*33
			points.append(point)
			couleurs.append(Color("00685b").lerp(Color("092e29"), (point.x/w + point.y/h)*.5))
	carte.draw_polygon(points, couleurs)
	carte.draw_line(Vector2(50,350), Vector2(carte.size.x-50,350), Color("bdecd740"), 2)

func _process(_delta: float) -> void:
	if visible:
		animation += _delta
		confettis.queue_redraw()
	var phase: String = hud.partie.phase
	if phase != "scores":
		if precedente == "scores":
			vus.clear()
			file.clear()
			hide()
		precedente = phase
		return
	precedente = phase
	var course = hud.partie.course
	if course == null: return
	var r: Dictionary = course.recompense
	if r.get("enregistree") == true and not r.get("session_invalide", false):
		for medaille: String in r.get("nouveaux_deblocages", []):
			if medaille in MEDAILLES and not vus.has(medaille):
				vus[medaille] = true
				file.append({"type":medaille, "total":r.total})
	var bilan: Dictionary = course.bilan
	if course.speedrun and not vus.has("record") and record_confirme(bilan):
		vus.record = true
		file.append({"type":"record", "bilan":bilan.duplicate(true)})
	if not visible and not file.is_empty() and not hud.pause_menu.visible:
		_afficher(file.pop_front())

static func record_confirme(bilan: Dictionary) -> bool:
	return is_same(bilan.get("record"), true) and int(bilan.get("temps", 0)) > 0 and not bilan.get("invite", false) and not bilan.has("erreur") and not bilan.get("session_invalide", false)

func _afficher(donnees: Dictionary) -> void:
	type = donnees.type
	if type in MEDAILLES:
		var nom: String = MEDAILLES[type]
		titre.text = "Kart %s débloqué !" % nom
		contexte.text = ""
		valeur.text = ""
		libelles_progression[0].text = "Bot %s battu sur" % nom
		libelles_progression[1].text = "%d / %d circuits" % [donnees.total, donnees.total]
		libelles_progression[2].text = "à 1 000 cc"
		illustration.texture = load("res://ui/refonte/en_jeu/kart-or.png" if type == "or"
			else "res://ui/refonte/selections/apparences/%s.png" % type)
	else:
		var b: Dictionary = donnees.bilan
		titre.text = "Nouveau record personnel !"
		contexte.text = "%s · %d cc" % [hud.partie.course.piste.get_meta("nom", "Course"), hud.partie.course.cylindree]
		valeur.text = A.temps(b.temps)
		details.text = "Meilleur tour"
		tour.text = A.temps(b.meilleur) if b.get("meilleur", 0) else "Non classé"
		classement.text = "Classement"
		var place := int(b.get("rang", 0))
		rang.text = str(place) + ("ᵉʳ" if place == 1 else "ᵉ") if place else "—"
	illustration.visible = type in MEDAILLES
	ombre.material = flou if type in MEDAILLES else null
	rayons.modulate = Color(1, 1, 1, .78) if type in MEDAILLES else Color(.72, .82, 1, .58)
	focus_precedent = get_viewport().gui_get_focus_owner()
	show()
	_adapter()
	continuer.grab_focus()

func fermer() -> void:
	hide()
	if is_instance_valid(focus_precedent) and focus_precedent.is_visible_in_tree(): focus_precedent.grab_focus()

func traiter(ev: InputEvent) -> bool:
	if not is_visible_in_tree() or ev.is_echo(): return false
	if ev.is_action_pressed("ui_accept") or ev.is_action_pressed("p1_quitter") or (ev is InputEventJoypadButton and ev.pressed and ev.button_index in [JOY_BUTTON_A, JOY_BUTTON_B]):
		fermer()
		return true
	return false

func _adapter() -> void:
	if not is_node_ready(): return
	var mobile := hud.touches != null or size.y < 500 or size.x / maxf(1, size.y) > 1.95
	var e := minf(size.x / (1688.0 if mobile else 1920.0), size.y / (780.0 if mobile else 1080.0))
	if e <= 0: return
	cadre.scale = Vector2.ONE * e
	cadre.size = size / e
	var record := type == "record"
	for n in [contexte, details, tour, classement, rang]: n.visible = record
	progression.visible = not record
	titre.add_theme_color_override("font_color", S.CITRON if record else OR)
	titre.rotation_degrees = 0 if record else -3
	S.ombrer(titre, 3 if record else 11, 4 if record else 8)
	continuer.add_theme_font_size_override("font_size", 30 if record else 32)
	var rayon := maxf(1250, cadre.size.x*.65) if record else cadre.size.x*.55
	S.placer(rayons, cadre.size.x/2-rayon, cadre.size.y/2-rayon, rayon*2, rayon*2)
	S.placer(confettis, 0, 0, cadre.size.x, cadre.size.y)
	carte.queue_redraw()
	if record:
		var fond := S.boite(Color("092e29"), 36, S.PALE)
		fond.shadow_color = Color("001411bb")
		fond.shadow_size = 12
		fond.shadow_offset = Vector2(0,12)
		carte.add_theme_stylebox_override("panel", fond)
		S.placer(carte, cadre.size.x/2-470, cadre.size.y/2-238, 940, 476)
		S.placer(titre, 22, 38, 896, 84)
		titre.add_theme_font_size_override("font_size", 56)
		S.placer(contexte, 24, 126, 892, 56)
		S.placer(valeur, 20, 180, 900, 153)
		valeur.add_theme_font_size_override("font_size", 115)
		S.placer(details, 44, 366, 207, 63)
		S.placer(tour, 250, 366, 163, 63)
		S.placer(classement, 650, 366, 174, 63)
		S.placer(rang, 828, 366, 78, 63)
		S.placer(continuer, cadre.size.x-304, cadre.size.y-118, 230, 78)
	else:
		carte.add_theme_stylebox_override("panel", S.boite(Color.TRANSPARENT, 0))
		S.placer(carte, 0, 0, cadre.size.x, cadre.size.y)
		var centre := cadre.size / 2
		var cote := 464.0 if mobile else 708.0
		S.placer(titre, centre.x-650, centre.y-(304 if mobile else 422), 1300, 146)
		titre.pivot_offset = titre.size / 2
		titre.add_theme_font_size_override("font_size", 89 if mobile else 101)
		S.placer(illustration, centre.x-cote/2, centre.y-(210 if mobile else 333), cote, cote)
		S.placer(progression, centre.x-355, centre.y+(218 if mobile else 333), 710, 70)
		progression.position.x = centre.x - progression.size.x/2
		var bouton := Vector2(214, 88) if mobile else Vector2(222, 70)
		continuer.size = bouton
		continuer.position = cadre.size - bouton - Vector2(86, 34 if mobile else 42)
