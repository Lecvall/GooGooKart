## Bandeau de la revue d'une course de référence : chrono, positions des trois
## bots, choix du bot suivi par la caméra, puis bilan à l'arrivée.
## Ne pilote rien : la course est simulée par la partie solo, comme en Speedrun.
extends Control

const Fantomes := preload("res://partie/fantomes.gd")
const Affichage := preload("res://modes/course/affichage.gd")
const PISTES := preload("res://ui/grille_depart.gd").PISTES
const SAPIN := Color("#173934")
const CREME := Color("#fff4d7")
const CITRON := Color("#d6ff4b")
const TITRE := preload("res://ui/polices/titre.tres")
const TEXTE := preload("res://ui/polices/texte.tres")
## Puissances de deux : le pas physique reste exactement 1/60 s à toute vitesse.
const VITESSES := [0.25, 0.5, 1.0, 2.0, 4.0]
## Vitesse choisie, gardée d'une revue à l'autre pendant la session.
static var indice_vitesse := 2

var hud: CanvasLayer
var suivi := "or"
var chrono := Label.new()
var sous_titre := Label.new()
var annonce := Label.new()
var lignes := VBoxContainer.new()
var nom_suivi := Label.new()
var bilan := PanelContainer.new()
var lignes_bilan := VBoxContainer.new()
var bouton_revoir: Button
var termine := false
## Pas physiques écoulés depuis le départ, et temps cumulés à chaque tour.
var pas := 0
var passages := {}
var stick := Vector2i.ZERO
var commandes := preload("res://ui/hud/revue_commandes.gd").new()
var etiquette_vitesse := Label.new()
## Pas physiques par seconde du projet, base du chrono et des vitesses.
var hz_base: int = ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60)

func _ready() -> void:
	# Le HUD continue pendant la pause ; la revue, elle, se fige avec la course.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var partie: Node = hud.partie
	var entete := _boite(self, Control.PRESET_TOP_LEFT, Vector2(16, 16))
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 0)
	entete.add_child(pile)
	pile.add_child(_label("REVUE", 30, CITRON, true))
	pile.add_child(_label(PISTES.get(partie.revue, partie.revue), 20, CREME, true))
	pile.add_child(_label("Speedrun 1000 cc · bots de référence", 15, CREME))

	var centre := _boite(self, Control.PRESET_CENTER_TOP, Vector2(0, 16))
	var pile_centre := VBoxContainer.new()
	pile_centre.add_theme_constant_override("separation", -4)
	centre.add_child(pile_centre)
	chrono.add_theme_font_override("font", TITRE)
	chrono.add_theme_font_size_override("font_size", 38)
	chrono.add_theme_color_override("font_color", CREME)
	chrono.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chrono.custom_minimum_size.x = 230
	pile_centre.add_child(chrono)
	sous_titre.add_theme_font_override("font", TEXTE)
	sous_titre.add_theme_font_size_override("font_size", 17)
	sous_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pile_centre.add_child(sous_titre)

	var droite := _boite(self, Control.PRESET_TOP_RIGHT, Vector2(-16, 16))
	lignes.add_theme_constant_override("separation", 2)
	lignes.custom_minimum_size.x = 250
	droite.add_child(lignes)

	annonce.add_theme_font_override("font", TITRE)
	annonce.add_theme_font_size_override("font_size", 92)
	annonce.add_theme_color_override("font_color", CITRON)
	annonce.add_theme_color_override("font_outline_color", SAPIN)
	annonce.add_theme_constant_override("outline_size", 18)
	annonce.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	annonce.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	annonce.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(annonce)
	annonce.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	annonce.offset_bottom = -120

	var bas := _boite(self, Control.PRESET_CENTER_BOTTOM, Vector2(0, -16))
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 10)
	bas.add_child(rangee)
	rangee.add_child(_bouton("◀", changer.bind(-1)))
	nom_suivi.add_theme_font_override("font", TITRE)
	nom_suivi.add_theme_font_size_override("font_size", 22)
	nom_suivi.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nom_suivi.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nom_suivi.custom_minimum_size.x = 170
	rangee.add_child(nom_suivi)
	rangee.add_child(_bouton("▶", changer.bind(1)))
	rangee.add_child(VSeparator.new())
	rangee.add_child(_bouton("−", accelerer.bind(-1)))
	etiquette_vitesse.add_theme_font_override("font", TITRE)
	etiquette_vitesse.add_theme_font_size_override("font_size", 22)
	etiquette_vitesse.add_theme_color_override("font_color", CREME)
	etiquette_vitesse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiquette_vitesse.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiquette_vitesse.custom_minimum_size.x = 64
	rangee.add_child(etiquette_vitesse)
	rangee.add_child(_bouton("+", accelerer.bind(1)))
	rangee.add_child(VSeparator.new())
	rangee.add_child(_bouton("Menu", func(): hud.pause_menu.basculer(true)))

	# Au-dessus de la barre du bas, qui occupe le centre jusqu'à 640 px de large.
	_boite(self, Control.PRESET_BOTTOM_LEFT, Vector2(16, -96)).add_child(commandes)
	_appliquer_vitesse()

	# Bilan affiché quand les trois bots ont franchi la ligne.
	bilan.add_theme_stylebox_override("panel", _style(Color(SAPIN, 0.94), 18, 22))
	bilan.hide()
	add_child(bilan)
	bilan.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	bilan.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bilan.grow_vertical = Control.GROW_DIRECTION_BOTH
	var pile_bilan := VBoxContainer.new()
	pile_bilan.add_theme_constant_override("separation", 8)
	bilan.add_child(pile_bilan)
	var titre_bilan := _label("Course terminée", 32, CITRON, true)
	titre_bilan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pile_bilan.add_child(titre_bilan)
	lignes_bilan.add_theme_constant_override("separation", 2)
	pile_bilan.add_child(lignes_bilan)
	var boutons := HBoxContainer.new()
	boutons.alignment = BoxContainer.ALIGNMENT_CENTER
	boutons.add_theme_constant_override("separation", 12)
	pile_bilan.add_child(boutons)
	bouton_revoir = _bouton("Revoir", func(): partie.revoir.emit())
	boutons.add_child(bouton_revoir)
	boutons.add_child(_bouton("Classements", func(): hud.quitter.emit()))
	_suivre(partie.revue_medaille if partie.revue_medaille in Fantomes.MEDAILLES else "or")

func _boite(parent: Control, ancre: int, decalage: Vector2) -> PanelContainer:
	var boite := PanelContainer.new()
	boite.add_theme_stylebox_override("panel", _style(Color(SAPIN, 0.86), 14, 12))
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(boite)
	# Taille nulle au départ : la boîte grandit depuis son ancre avec son contenu.
	boite.set_anchors_preset(ancre)
	boite.grow_horizontal = Control.GROW_DIRECTION_BOTH if ancre in [Control.PRESET_CENTER_TOP, Control.PRESET_CENTER_BOTTOM] \
		else (Control.GROW_DIRECTION_BEGIN if ancre == Control.PRESET_TOP_RIGHT else Control.GROW_DIRECTION_END)
	boite.grow_vertical = Control.GROW_DIRECTION_BEGIN if ancre in [Control.PRESET_CENTER_BOTTOM, Control.PRESET_BOTTOM_LEFT] \
		else Control.GROW_DIRECTION_END
	boite.offset_left = decalage.x
	boite.offset_right = decalage.x
	boite.offset_top = decalage.y
	boite.offset_bottom = decalage.y
	return boite

func _style(couleur: Color, rayon: int, marge: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = couleur
	style.set_corner_radius_all(rayon)
	style.set_content_margin_all(marge)
	return style

func _label(texte: String, taille: int, couleur: Color, gras := false) -> Label:
	var label := Label.new()
	label.text = texte
	label.add_theme_font_override("font", TITRE if gras else TEXTE)
	label.add_theme_font_size_override("font_size", taille)
	label.add_theme_color_override("font_color", couleur)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _bouton(texte: String, rappel: Callable) -> Button:
	var bouton := Button.new()
	bouton.text = texte
	bouton.focus_mode = Control.FOCUS_NONE
	bouton.custom_minimum_size = Vector2(54, 44)
	bouton.add_theme_font_override("font", TITRE)
	bouton.add_theme_font_size_override("font_size", 22)
	for etat in ["normal", "hover", "pressed"]:
		var style := _style(CITRON if etat != "normal" else Color("#007a68"), 12, 8)
		style.content_margin_left = 16
		style.content_margin_right = 16
		bouton.add_theme_stylebox_override(etat, style)
	bouton.add_theme_color_override("font_color", CREME)
	bouton.add_theme_color_override("font_hover_color", SAPIN)
	bouton.add_theme_color_override("font_pressed_color", SAPIN)
	bouton.pressed.connect(rappel)
	return bouton

func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_echo():
		return
	if ev is InputEventJoypadMotion:
		# Le stick envoie un flot d'événements : un seul changement par poussée.
		if ev.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return
		var sens := 0 if absf(ev.axis_value) < 0.5 else signi(roundi(signf(ev.axis_value)))
		var precedent := stick.x if ev.axis == JOY_AXIS_LEFT_X else stick.y
		if sens != precedent and sens != 0:
			if ev.axis == JOY_AXIS_LEFT_X:
				changer(sens)
			else:
				# Stick vers le haut (valeur négative) : plus vite.
				accelerer(-sens)
		if ev.axis == JOY_AXIS_LEFT_X:
			stick.x = sens
		else:
			stick.y = sens
		get_viewport().set_input_as_handled()
		return
	if ev.is_action_pressed("ui_left") or ev.is_action_pressed("p1_gauche"):
		changer(-1)
	elif ev.is_action_pressed("ui_right") or ev.is_action_pressed("p1_droite"):
		changer(1)
	elif ev.is_action_pressed("ui_up"):
		accelerer(1)
	elif ev.is_action_pressed("ui_down"):
		accelerer(-1)
	elif termine and ev.is_action_pressed("ui_accept"):
		hud.partie.revoir.emit()
	else:
		return
	get_viewport().set_input_as_handled()

## Plus ou moins vite : plus de pas physiques par seconde réelle, chacun
## toujours de 1/60 s. Les bots roulent donc exactement comme à vitesse normale.
func accelerer(sens: int) -> void:
	indice_vitesse = clampi(indice_vitesse + sens, 0, VITESSES.size() - 1)
	_appliquer_vitesse()

func _appliquer_vitesse() -> void:
	var vitesse: float = VITESSES[indice_vitesse]
	Engine.physics_ticks_per_second = roundi(hz_base * vitesse)
	Engine.time_scale = vitesse
	etiquette_vitesse.text = {0.25: "×¼", 0.5: "×½"}.get(vitesse, "×%d" % roundi(vitesse))

func _exit_tree() -> void:
	Engine.physics_ticks_per_second = hz_base
	Engine.time_scale = 1.0

func changer(sens: int) -> void:
	var medailles := Fantomes.MEDAILLES
	_suivre(medailles[wrapi(medailles.find(suivi) + sens, 0, medailles.size())])

func _kart(medaille: String) -> Kart:
	var id: int = hud.partie.ids_bots_medailles.get(medaille, 0)
	return hud.partie.get_node_or_null("Karts/" + str(id)) as Kart if id else null

func _suivre(medaille: String) -> void:
	suivi = medaille
	hud.partie.revue_medaille = medaille
	nom_suivi.text = "Bot " + medaille
	nom_suivi.add_theme_color_override("font_color", Fantomes.COULEURS[medaille])
	for autre: String in Fantomes.MEDAILLES:
		var kart := _kart(autre)
		if kart:
			# Le pseudo du bot suivi masquerait la route devant la caméra.
			kart.get_node("Pseudo").visible = autre != medaille
	var kart := _kart(medaille)
	commandes.kart = kart
	commandes.couleur = Fantomes.COULEURS[medaille]
	var camera := get_viewport().get_camera_3d() as KartCamera
	if kart and camera:
		camera.cible = kart

## Chrono en pas de simulation, comme les références du classement : un à-coup
## d'affichage ralentit la course rejouée sans fausser ses temps.
func _physics_process(_delta: float) -> void:
	var partie: Node = hud.partie
	if partie.course == null or partie.phase != "en_cours":
		return
	pas += 1
	for medaille: String in Fantomes.MEDAILLES:
		var e: Dictionary = partie.course.pilotes.get(partie.ids_bots_medailles.get(medaille, 0), {})
		if e.is_empty():
			continue
		var tours: Array = passages.get_or_add(medaille, [])
		if e.passages.size() > tours.size():
			tours.append(_ms(pas))

func _ms(n: int) -> int:
	return roundi(n * 1000.0 / hz_base)

## Temps total du bot, 0 tant qu'il roule.
func _total(medaille: String) -> int:
	var tours: Array = passages.get(medaille, [])
	return tours[-1] if tours.size() >= hud.partie.course.tours else 0

func _meilleur_tour(medaille: String) -> int:
	var meilleur := 0
	var precedent := 0
	for passage: int in passages.get(medaille, []):
		meilleur = passage - precedent if not meilleur else mini(meilleur, passage - precedent)
		precedent = passage
	return meilleur

func _process(_delta: float) -> void:
	var partie: Node = hud.partie
	var course = partie.course
	if course == null:
		return
	# Les bots apparaissent après le HUD : rebrancher la caméra dès qu'ils existent.
	var camera := get_viewport().get_camera_3d() as KartCamera
	var kart := _kart(suivi)
	if kart and camera and camera.cible != kart:
		_suivre(suivi)
	var maintenant := _ms(pas)
	annonce.text = ""
	if partie.phase == "depart":
		annonce.text = str(maxi(1, ceili(partie._temps_restant_ms() / 1000.0)))
	elif partie.phase == "en_cours" and maintenant < 900:
		annonce.text = "PARTEZ !"
	var bots: Array = course.lignes.filter(func(e: Dictionary): return partie.est_fantome(int(e.id)))
	if partie.phase != "en_cours":
		# Sur la grille, tous sont à égalité : garder l'ordre des médailles.
		bots.sort_custom(func(a: Dictionary, b: Dictionary):
			return Fantomes.MEDAILLES.find(a.get("bot_medaille", "")) < Fantomes.MEDAILLES.find(b.get("bot_medaille", "")))
	var ligne_suivie := {}
	for e: Dictionary in bots:
		if e.get("bot_medaille", "") == suivi:
			ligne_suivie = e
	var total := _total(suivi)
	chrono.text = Affichage.temps(total if total else maintenant)
	chrono.add_theme_color_override("font_color", CITRON if total else CREME)
	sous_titre.add_theme_color_override("font_color", Fantomes.COULEURS[suivi])
	if total:
		sous_titre.text = "Bot %s · arrivé" % suivi
	elif ligne_suivie.is_empty():
		sous_titre.text = "Bot " + suivi
	else:
		sous_titre.text = "Bot %s · tour %d / %d" % [suivi, ligne_suivie.tour, course.tours]
	_afficher_lignes(bots, course.tours)
	if not termine and bots.size() == Fantomes.MEDAILLES.size() and Fantomes.MEDAILLES.all(func(m: String): return _total(m) > 0):
		termine = true
		_afficher_bilan(bots)

func _afficher_lignes(bots: Array, tours: int) -> void:
	while lignes.get_child_count() < bots.size():
		var ligne := HBoxContainer.new()
		ligne.add_theme_constant_override("separation", 10)
		for largeur in [28, 110, 100]:
			var cellule := _label("", 18, CREME, true)
			cellule.custom_minimum_size.x = largeur
			ligne.add_child(cellule)
		ligne.get_child(2).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lignes.add_child(ligne)
	for i in bots.size():
		var e: Dictionary = bots[i]
		var medaille: String = e.get("bot_medaille", "")
		var cellules := lignes.get_child(i).get_children()
		var couleur: Color = Fantomes.COULEURS.get(medaille, CREME)
		var total := _total(medaille)
		cellules[0].text = ("▶" if medaille == suivi else "") + str(i + 1)
		cellules[1].text = "Bot " + medaille
		cellules[2].text = Affichage.temps(total) if total else "Tour %d/%d" % [e.tour, tours]
		for cellule: Label in cellules:
			cellule.add_theme_color_override("font_color", couleur)

func _afficher_bilan(bots: Array) -> void:
	for e: Dictionary in bots:
		var ligne := HBoxContainer.new()
		ligne.add_theme_constant_override("separation", 18)
		var medaille: String = e.get("bot_medaille", "")
		var nom := _label("Bot " + medaille, 22, Fantomes.COULEURS.get(medaille, CREME), true)
		nom.custom_minimum_size.x = 140
		ligne.add_child(nom)
		var temps := _label(Affichage.temps(_total(medaille)), 22, CREME, true)
		temps.custom_minimum_size.x = 130
		temps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ligne.add_child(temps)
		ligne.add_child(_label("meilleur tour " + Affichage.temps(_meilleur_tour(medaille)), 16, CREME))
		lignes_bilan.add_child(ligne)
	bilan.show()
