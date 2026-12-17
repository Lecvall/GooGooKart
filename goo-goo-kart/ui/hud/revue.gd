## Bandeau de la revue d'une course de référence : chrono, positions des quatre
## bots (et du record humain rejoué), choix du kart suivi par la caméra, puis
## bilan à l'arrivée. Ne pilote rien : la course est simulée par la partie solo,
## comme en Speedrun, et le record suit sa trace (voir trace_course.gd).
##
## Marche arrière : la simulation ne se déroule pas à l'envers. La course se
## fige (comme en pause) et la revue rembobine sa bande, où chaque pas physique
## a laissé la pose de chaque concurrent. Repartie en avant, la bande rattrape
## l'instant figé, puis la simulation reprend telle qu'elle s'était arrêtée.
extends Control

const Fantomes := preload("res://partie/fantomes.gd")
const Affichage := preload("res://modes/course/affichage.gd")
const PISTES := preload("res://ui/grille_depart.gd").PISTES
const SAPIN := Color("#173934")
const CREME := Color("#fff4d7")
const CITRON := Color("#d6ff4b")
## Couleur du record humain, distincte des quatre médailles.
const HUMAIN := Color("#bca7ff")
const TITRE := preload("res://ui/polices/titre.tres")
const TEXTE := preload("res://ui/polices/texte.tres")
## Puissances de deux : le pas physique reste exactement 1/60 s à toute vitesse.
const VITESSES := [0.25, 0.5, 1.0, 2.0, 4.0]
## Vitesse choisie, gardée d'une revue à l'autre pendant la session.
static var indice_vitesse := 2
## Valeurs par concurrent et par pas sur la bande (voir _enregistrer).
const CHAMPS := 26
## Indices : 0 à 14 base, origine et vitesse ; puis les nombres seuls.
const NOMBRES := 15
const VOL := 23
const TOUR := 24
const RANG := 25
## Dix minutes à 60 pas par seconde, quelques dizaines de Mo au plus.
const MAXIMUM_BANDE := 36000
## Ce que la bande modifie sur un kart figé, rendu tel quel à la reprise.
const ETAT := {"": ["global_transform", "velocity", "vitesse_avant", "sens_derapage", "turbo_restant"],
	"commandes": ["direction", "gaz", "frein", "derapage", "derapage_appui"], "aura": ["en_vol", "figure"]}

var hud: CanvasLayer
var suivi := "or"
## Concurrents suivis : « humain » pour le record rejoué, puis les médailles.
var ordre: Array = Fantomes.MEDAILLES.duplicate()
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
var bouton_sens: Button
## Marche arrière demandée, et pas affiché : égal à « pas » hors de la bande.
var arriere := false
var curseur := 0
## Pas après pas, CHAMPS valeurs pour chaque concurrent de « ordre ».
var bande := PackedFloat32Array()
## État exact de chaque kart au moment de figer la course.
var tete := {}
## Pas physiques par seconde du projet, base du chrono et des vitesses.
var hz_base: int = ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60)

func _ready() -> void:
	# La marche arrière fige la course : la revue, elle, continue pour rembobiner.
	# Elle s'arrête seulement quand le menu est ouvert (voir _menu_ouvert).
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Après le pas des karts : la bande garde la pose qu'ils viennent de prendre.
	process_physics_priority = 1000
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var partie: Node = hud.partie
	if not partie.revue_trace.is_empty():
		ordre.push_front("humain")
	var entete := _boite(self, Control.PRESET_TOP_LEFT, Vector2(16, 16))
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 0)
	entete.add_child(pile)
	pile.add_child(_label("REVUE", 30, CITRON, true))
	pile.add_child(_label(PISTES.get(partie.revue, partie.revue), 20, CREME, true))
	var cc: int = partie.course.cylindree if partie.course else 1000
	pile.add_child(_label("Speedrun %d cc · %s" % [cc, "record de " + _nom("humain") if ordre.has("humain") else "bots de référence"], 15, CREME))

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
	bouton_sens = _bouton("◀◀", inverser)
	bouton_sens.tooltip_text = "Marche arrière (R, Ⓧ)"
	rangee.add_child(bouton_sens)
	rangee.add_child(_bouton("−", accelerer.bind(-1)))
	etiquette_vitesse.add_theme_font_override("font", TITRE)
	etiquette_vitesse.add_theme_font_size_override("font_size", 22)
	etiquette_vitesse.add_theme_color_override("font_color", CREME)
	etiquette_vitesse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiquette_vitesse.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiquette_vitesse.custom_minimum_size.x = 84
	rangee.add_child(etiquette_vitesse)
	rangee.add_child(_bouton("+", accelerer.bind(1)))
	rangee.add_child(VSeparator.new())
	rangee.add_child(_bouton("Menu", func(): hud.pause_menu.basculer(true)))

	# Au-dessus de la barre du bas, qui occupe le centre jusqu'à 640 px de large.
	_boite(self, Control.PRESET_BOTTOM_LEFT, Vector2(16, -96)).add_child(commandes)
	_appliquer_vitesse()

	# Bilan affiché quand tous les concurrents ont franchi la ligne.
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
	_suivre(partie.revue_medaille if partie.revue_medaille in ordre else ordre[0])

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

func _menu_ouvert() -> bool:
	return hud.pause_menu.visible

func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_echo() or _menu_ouvert():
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
	elif (ev is InputEventKey and ev.is_action_pressed("p1_retour")) \
			or (ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_X):
		inverser()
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
	etiquette_vitesse.text = ("◀ " if arriere else "") + {0.25: "×¼", 0.5: "×½"}.get(vitesse, "×%d" % roundi(vitesse))
	etiquette_vitesse.add_theme_color_override("font_color", CITRON if arriere else CREME)
	if bouton_sens:
		bouton_sens.text = "▶▶" if arriere else "◀◀"
		bouton_sens.tooltip_text = ("Marche avant" if arriere else "Marche arrière") + " (R, Ⓧ)"

func _exit_tree() -> void:
	Engine.physics_ticks_per_second = hz_base
	Engine.time_scale = 1.0
	# Quitter ou revoir pendant la marche arrière : ne pas laisser l'arbre en pause.
	if hud and is_instance_valid(hud.partie) and hud.partie.revue_figee:
		hud.partie.figer_revue(false)

## Marche arrière ou avant, à la vitesse choisie. Seulement pendant la course :
## la bande commence à « Partez ! ».
func inverser() -> void:
	var partie: Node = hud.partie
	if partie.course == null or partie.phase != "en_cours" or _nombre() == 0:
		return
	arriere = not arriere
	if arriere and not partie.revue_figee:
		_figer()
	_appliquer_vitesse()

func changer(sens: int) -> void:
	_suivre(ordre[wrapi(ordre.find(suivi) + sens, 0, ordre.size())])

## Identifiant du kart d'un concurrent : le kart local rejoue le record.
func _id(cle: String) -> int:
	return multiplayer.get_unique_id() if cle == "humain" else hud.partie.ids_bots_medailles.get(cle, 0)

func _kart(cle: String) -> Kart:
	var id := _id(cle)
	return hud.partie.get_node_or_null("Karts/" + str(id)) as Kart if id else null

func _cle(e: Dictionary) -> String:
	var medaille: String = e.get("bot_medaille", "")
	return medaille if not medaille.is_empty() else "humain"

func _nom(cle: String) -> String:
	return str(hud.partie.revue_trace.get("pseudo", "Record")) if cle == "humain" else "Bot " + cle

func _couleur(cle: String) -> Color:
	return HUMAIN if cle == "humain" else Fantomes.COULEURS.get(cle, CREME)

func _suivre(cle: String) -> void:
	suivi = cle
	hud.partie.revue_medaille = cle
	nom_suivi.text = _nom(cle)
	nom_suivi.add_theme_color_override("font_color", _couleur(cle))
	for autre: String in ordre:
		var kart := _kart(autre)
		if kart:
			# Le pseudo du kart suivi masquerait la route devant la caméra.
			kart.get_node("Pseudo").visible = autre != cle
	var kart := _kart(cle)
	commandes.kart = kart
	commandes.couleur = _couleur(cle)
	var camera := get_viewport().get_camera_3d() as KartCamera
	if kart and camera:
		camera.cible = kart
		# Portée par le kart local, elle doit suivre la bande malgré la course figée.
		camera.process_mode = Node.PROCESS_MODE_ALWAYS

## Chrono en pas de simulation, comme les références du classement : un à-coup
## d'affichage ralentit la course rejouée sans fausser ses temps.
func _physics_process(_delta: float) -> void:
	var partie: Node = hud.partie
	if _menu_ouvert() or partie.course == null or partie.phase != "en_cours":
		return
	if partie.revue_figee:
		_derouler()
		return
	if get_tree().paused:
		return
	pas += 1
	curseur = pas
	for cle: String in ordre:
		var e: Dictionary = partie.course.pilotes.get(_id(cle), {})
		if e.is_empty():
			continue
		var tours: Array = passages.get_or_add(cle, [])
		if e.passages.size() > tours.size():
			tours.append(_ms(pas))
	_enregistrer()

## Pas enregistrés sur la bande.
func _nombre() -> int:
	return bande.size() / (CHAMPS * ordre.size())

## Une ligne de bande par pas : pose, vitesse et ce que lisent la caméra
## (turbo, dérapage) et le panneau des commandes, puis tour et rang affichés.
func _enregistrer() -> void:
	if pas > MAXIMUM_BANDE:
		return
	var classement := {}
	var lignes_course: Array = hud.partie.course.lignes
	for i in lignes_course.size():
		classement[int(lignes_course[i].id)] = [lignes_course[i].tour, i]
	var debut := bande.size()
	bande.resize(debut + CHAMPS * ordre.size())
	for j in ordre.size():
		var kart := _kart(ordre[j])
		if not kart:
			continue
		var i := debut + j * CHAMPS
		var t := kart.global_transform
		var valeurs := [t.basis.x, t.basis.y, t.basis.z, t.origin, kart.velocity]
		for k in valeurs.size():
			for axe in 3:
				bande[i + k * 3 + axe] = valeurs[k][axe]
		var c := kart.commandes
		var reste := [kart.vitesse_avant, kart.sens_derapage, kart.turbo_restant,
			c.direction if c else 0.0, c.gaz if c else 0.0, c.frein if c else 0.0,
			float(c and c.derapage), float(c and c.derapage_appui),
			float(kart.aura.en_vol) + 2.0 * float(kart.aura.figure)]
		reste.append_array(classement.get(_id(ordre[j]), [1, j]))
		for k in reste.size():
			bande[i + NOMBRES + k] = reste[k]

func _lire(n: int, j: int, champ: int) -> float:
	return bande[((n - 1) * ordre.size() + j) * CHAMPS + champ]

## Course figée : la bande recule ou avance d'un pas par pas physique, donc à
## la vitesse choisie. Revenue au bout, la simulation reprend.
func _derouler() -> void:
	var n := _nombre()
	curseur = clampi(curseur + (-1 if arriere else 1), 1, n)
	if not arriere and curseur >= n:
		_reprendre()
		return
	for j in ordre.size():
		var kart := _kart(ordre[j])
		if not kart:
			continue
		var v := func(champ: int) -> float: return _lire(curseur, j, champ)
		var vecteurs := []
		for k in 5:
			vecteurs.append(Vector3(v.call(k * 3), v.call(k * 3 + 1), v.call(k * 3 + 2)))
		kart.global_transform = Transform3D(Basis(vecteurs[0], vecteurs[1], vecteurs[2]), vecteurs[3])
		kart.velocity = vecteurs[4]
		kart.vitesse_avant = v.call(NOMBRES)
		kart.sens_derapage = roundi(v.call(NOMBRES + 1))
		kart.turbo_restant = v.call(NOMBRES + 2)
		var c := kart.commandes
		if c:
			c.direction = v.call(NOMBRES + 3)
			c.gaz = v.call(NOMBRES + 4)
			c.frein = v.call(NOMBRES + 5)
			c.derapage = v.call(NOMBRES + 6) > 0.5
			c.derapage_appui = v.call(NOMBRES + 7) > 0.5
		var vol := roundi(v.call(VOL))
		kart.aura.en_vol = vol & 1 != 0
		kart.aura.figure = vol & 2 != 0

func _figer() -> void:
	tete.clear()
	for cle: String in ordre:
		var kart := _kart(cle)
		if kart:
			var valeurs := []
			for chemin: String in ETAT:
				var objet: Object = kart if chemin.is_empty() else kart.get(chemin)
				for propriete: String in ETAT[chemin]:
					valeurs.append(objet.get(propriete) if objet else null)
			tete[cle] = valeurs
	curseur = _nombre()
	hud.partie.figer_revue(true)

## Les karts reprennent exactement l'état figé : les bots rouleront comme si
## la course ne s'était jamais arrêtée.
func _reprendre() -> void:
	for cle: String in tete:
		var kart := _kart(cle)
		if not kart:
			continue
		var i := 0
		for chemin: String in ETAT:
			var objet: Object = kart if chemin.is_empty() else kart.get(chemin)
			for propriete: String in ETAT[chemin]:
				if objet:
					objet.set(propriete, tete[cle][i])
				i += 1
	tete.clear()
	curseur = pas
	hud.partie.figer_revue(false)

func _ms(n: int) -> int:
	return roundi(n * 1000.0 / hz_base)

## Passages déjà franchis au pas affiché : tous, hors de la bande.
func _passages(cle: String) -> Array:
	var tours: Array = passages.get(cle, [])
	if curseur >= pas:
		return tours
	var maintenant := _ms(curseur)
	return tours.filter(func(t: int): return t <= maintenant)

## Temps total, 0 tant que le kart roule. Le record garde son temps officiel :
## la revue le rejoue à 20 images par seconde, à une étape près.
func _total(cle: String) -> int:
	var tours := _passages(cle)
	if tours.size() < hud.partie.course.tours:
		return 0
	return int(hud.partie.revue_trace.get("temps", tours[-1])) if cle == "humain" else tours[-1]

func _meilleur_tour(cle: String) -> int:
	if cle == "humain" and hud.partie.revue_trace.has("meilleur"):
		return int(hud.partie.revue_trace.meilleur)
	var meilleur := 0
	var precedent := 0
	for passage: int in _passages(cle):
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
	var maintenant := _ms(curseur)
	annonce.text = ""
	if partie.phase == "depart":
		annonce.text = str(maxi(1, ceili(partie._temps_restant_ms() / 1000.0)))
	elif partie.phase == "en_cours" and maintenant < 900:
		annonce.text = "PARTEZ !"
	var humain := multiplayer.get_unique_id() if ordre.has("humain") else 0
	var bots: Array = course.lignes.filter(func(e: Dictionary): return partie.est_fantome(int(e.id)) or int(e.id) == humain)
	if partie.phase != "en_cours":
		# Sur la grille, tous sont à égalité : garder l'ordre du sélecteur.
		bots.sort_custom(func(a: Dictionary, b: Dictionary): return ordre.find(_cle(a)) < ordre.find(_cle(b)))
	else:
		# Les arrivés d'abord, par temps affiché : le classement de la course suit
		# l'horloge réelle, faussée par l'accéléré et par le temps officiel du record.
		var rang := {}
		for i in bots.size():
			rang[_cle(bots[i])] = i
		if partie.revue_figee:
			# Sur la bande, tours et rangs sont ceux du pas affiché.
			bots = bots.map(func(e: Dictionary):
				var j := ordre.find(_cle(e))
				var copie := e.duplicate()
				copie.tour = roundi(_lire(curseur, j, TOUR))
				rang[_cle(e)] = roundi(_lire(curseur, j, RANG))
				return copie)
		bots.sort_custom(func(a: Dictionary, b: Dictionary):
			var ta := _total(_cle(a))
			var tb := _total(_cle(b))
			if (ta > 0) != (tb > 0):
				return ta > 0
			if ta > 0 and ta != tb:
				return ta < tb
			return rang[_cle(a)] < rang[_cle(b)])
	var ligne_suivie := {}
	for e: Dictionary in bots:
		if _cle(e) == suivi:
			ligne_suivie = e
	var total := _total(suivi)
	chrono.text = Affichage.temps(total if total else maintenant)
	chrono.add_theme_color_override("font_color", CITRON if total else CREME)
	sous_titre.add_theme_color_override("font_color", _couleur(suivi))
	if total:
		sous_titre.text = "%s · arrivé" % _nom(suivi)
	elif ligne_suivie.is_empty():
		sous_titre.text = _nom(suivi)
	else:
		sous_titre.text = "%s · tour %d / %d" % [_nom(suivi), ligne_suivie.tour, course.tours]
	_afficher_lignes(bots, course.tours)
	# Rembobiner avant une arrivée retire le bilan, qui revient à la fin.
	var arrives := bots.size() == ordre.size() and ordre.all(func(c: String): return _total(c) > 0)
	if arrives != termine:
		termine = arrives
		if termine:
			_afficher_bilan(bots)
		else:
			bilan.hide()

func _afficher_lignes(bots: Array, tours: int) -> void:
	while lignes.get_child_count() < bots.size():
		var ligne := HBoxContainer.new()
		ligne.add_theme_constant_override("separation", 10)
		for largeur in [28, 110, 100]:
			var cellule := _label("", 18, CREME, true)
			cellule.custom_minimum_size.x = largeur
			cellule.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			cellule.clip_text = true
			ligne.add_child(cellule)
		ligne.get_child(2).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lignes.add_child(ligne)
	for i in bots.size():
		var e: Dictionary = bots[i]
		var cle := _cle(e)
		var cellules := lignes.get_child(i).get_children()
		var couleur := _couleur(cle)
		var total := _total(cle)
		cellules[0].text = ("▶" if cle == suivi else "") + str(i + 1)
		cellules[1].text = _nom(cle)
		cellules[2].text = Affichage.temps(total) if total else "Tour %d/%d" % [e.tour, tours]
		for cellule: Label in cellules:
			cellule.add_theme_color_override("font_color", couleur)

func _afficher_bilan(bots: Array) -> void:
	for ligne in lignes_bilan.get_children():
		ligne.free()
	# Déjà classés par temps d'arrivée, comme au classement.
	for e: Dictionary in bots:
		var ligne := HBoxContainer.new()
		ligne.add_theme_constant_override("separation", 18)
		var cle := _cle(e)
		var nom := _label(_nom(cle), 22, _couleur(cle), true)
		nom.custom_minimum_size.x = 140
		nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nom.clip_text = true
		ligne.add_child(nom)
		var temps := _label(Affichage.temps(_total(cle)), 22, CREME, true)
		temps.custom_minimum_size.x = 130
		temps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ligne.add_child(temps)
		ligne.add_child(_label("meilleur tour " + Affichage.temps(_meilleur_tour(cle)), 16, CREME))
		lignes_bilan.add_child(ligne)
	bilan.show()
