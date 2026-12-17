extends "res://ui/refonte/personnel/cadre.gd"
var menu: Control
var liste: VBoxContainer
var titre_detail: Label
var detail: Label
var apercu: TextureRect
var onglet := "general"
var principal: VBoxContainer
var fenetre: Control
const ONGLETS := {"general": "Son", "commandes": "Commandes", "graphismes": "Graphismes"}

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or menu.modal or not menu.capture.is_empty():
		return
	var pas := 0
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			pas = -1 if event.button_index == JOY_BUTTON_LEFT_SHOULDER else 1
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
			pas = -1 if event.keycode == KEY_PAGEUP else 1
	if pas:
		var ids := ONGLETS.keys()
		afficher(ids[posmod(ids.find(onglet) + pas, ids.size())])
		get_viewport().set_input_as_handled()

var en_pause := false

func installer(hote: Control, choix: String, pause := false) -> void:
	menu = hote
	en_pause = pause
	construire("Paramètres" if pause else "Options", menu.tactile)
	# Le fond commun reste fourni par la grille de départ.
	menu.boutons_onglets.clear()
	for id: String in ONGLETS:
		menu.boutons_onglets[id] = bouton(onglets, ONGLETS[id], afficher.bind(id))
	principal = panneau(contenu, 1.4)
	var aide := panneau(contenu)
	apercu = couverture(aide)
	aide.add_theme_constant_override("separation", 6)
	titre_detail = texte(aide, "", 26, CITRON)
	ombrer(titre_detail, 3)
	detail = paragraphe(aide, "", 19)
	detail.add_theme_font_size_override("font_size", 21 if mobile else 19)
	detail.add_theme_constant_override("line_spacing", -2)
	var revenir: Callable = menu.accueil.bind("Paramètres") if pause else menu.accueil
	var retour := commande("B", "Retour", revenir)
	if not mobile:
		commande("LB / RB", "Onglet", func(): afficher(ONGLETS.keys()[posmod(ONGLETS.keys().find(onglet) + 1, 3)]))
	commande("X", "Réinitialiser", reinitialiser)
	menu.page.set_meta("depart_x", reinitialiser)
	commande("A", "Valider", revenir, true)
	afficher(choix if choix in ONGLETS else "general")
	if pause and not mobile and menu.manette:
		retour.grab_focus()

func afficher(id: String) -> void:
	menu.capture = ""
	onglet = id
	menu.onglet_options = id
	for enfant in principal.get_children():
		principal.remove_child(enfant)
		enfant.queue_free()
	fenetre = null
	apercu.texture = load("res://ui/refonte/personnel/" + {"general":"son.webp", "commandes":"commandes.webp", "graphismes":"graphismes.png"}[id])
	if id == "commandes" and not mobile:
		fenetre = preload("res://ui/refonte/personnel/liste_cadencee.gd").new(7, 6)
		principal.add_child(fenetre)
		rail(fenetre.defilement)
		liste = fenetre.liste
	else:
		liste = defilement(principal)
		liste.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu.boutons_actions.clear()
	for cle: String in menu.boutons_onglets:
		var b: Button = menu.boutons_onglets[cle]
		UI.onglet_actif(b, cle == id)
	if id == "general":
		for bus: String in Commandes.VOLUMES:
			_volume(bus)
		_reglage("Voix enregistrées", Commandes.changer_voix_enregistrees, "Activez les voix enregistrées indépendamment de leur volume.")
		liste.get_child(2).find_children("*", "HSlider", true, false)[0].grab_focus()
	elif id == "commandes":
		_reglage("Aide à la visée", Commandes.changer_aide_visee, "Assistance à la visée du Vénérarbre.")
		liste.find_children("*", "Button", true, false)[0].grab_focus()
		if menu.tactile:
			if en_pause:
				liste.alignment = BoxContainer.ALIGNMENT_CENTER
				paragraphe(liste, "Les commandes tactiles apparaissent en piste.", 22)
			else:
				paragraphe(liste, "Les commandes tactiles apparaissent en piste. Accélérez et dirigez le kart avec les zones à l’écran.", 24)
		else:
			if en_pause:
				_reglage("Souris à pied", _sensibilite, "Réglez la sensibilité de la souris à pied.")
				if OS.has_feature("web"):
					_reglage("Visée sans verrou", _precision, "Maintenez la molette pour replacer le pointeur.")
			for action: String in menu.ACTIONS:
				_commande(action)
		if mobile and not en_pause:
			montrer_detail("Commandes tactiles", "En piste, utilisez les zones tactiles pour diriger le kart et les boutons affichés pour déraper, lancer un objet ou activer votre pouvoir.")
		else:
			montrer_detail("Aide à la visée", "Facilite la visée avec le Vénérarbre.")
	else:
		_reglage("Qualité", Commandes.changer_qualite, Commandes.DETAILS_QUALITES[Commandes.qualite + 1])
		_reglage("Particules", Commandes.changer_particules, Commandes.DETAILS_PARTICULES[Commandes.particules])
		_reglage("Effets de vitesse", Commandes.changer_effets_vitesse, "Réglez les traits à l’écran et les mouvements de la caméra liés à la vitesse et au turbo.")
		_reglage("Limite d’images", Commandes.changer_limite, "Limitez le nombre d’images par seconde pour adapter le jeu à votre appareil.")
		_reglage("Filtre", Commandes.changer_filtre, "Applique le filtre visuel choisi au jeu.")
		liste.find_children("*", "Button", true, false)[0].grab_focus()

func _sensibilite(pas: int) -> String:
	if pas:
		Commandes.sensibilite_souris = clampf(Commandes.sensibilite_souris + pas*.05, .25, 3.0)
		Commandes.sauver_reglages()
	return "%d %%" % roundi(Commandes.sensibilite_souris * 100)

func _precision(pas: int) -> String:
	if pas:
		Commandes.souris_sans_verrou = not Commandes.souris_sans_verrou
		Commandes.sauver_reglages()
	return "Activée" if Commandes.souris_sans_verrou else "Désactivée"

func montrer_detail(titre: String, explication: String) -> void:
	titre_detail.text = titre
	detail.text = explication

func _volume(bus: String) -> void:
	var fond := PanelContainer.new()
	fond.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fond.add_theme_stylebox_override("panel", style(Color("133f3a"), 14, 8))
	fond.custom_minimum_size.y = 74 if mobile else 64
	liste.add_child(fond)
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 12)
	fond.add_child(ligne)
	var dessin := preload("res://ui/refonte/personnel/audio.gd").new(bus)
	ligne.add_child(dessin)
	var titre := texte(ligne, Commandes.VOLUMES[bus], 22)
	titre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var curseur: HSlider = preload("res://ui/refonte/personnel/volume.gd").new()
	curseur.min_value = 0
	curseur.max_value = 100
	curseur.step = 10
	curseur.value = round(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(bus)) * 100)
	curseur.custom_minimum_size = Vector2(206, 44)
	curseur.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ligne.add_child(curseur)
	var valeur := texte(ligne, "%d %%" % curseur.value, 22)
	valeur.custom_minimum_size.x = 81
	valeur.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	curseur.value_changed.connect(func(v):
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), v / 100.0)
		Commandes.sauver_reglages()
		valeur.text = "%d %%" % v)
	var infos: String = {"Master":"Réglez le volume de tous les sons du jeu.", "Musique":"Réglez le volume de la musique dans les menus et en course.", "Sons":"Réglez le volume des moteurs et des effets sonores.", "Voix":"Réglez le volume des voix des pilotes."}[bus]
	_survol(curseur, ligne, titre, titre.text, infos, [valeur, dessin])

func _survol(cible: Control, ligne: HBoxContainer, libelle: Label, titre: String, infos: String, autres := []) -> void:
	var peindre := func(actif: bool):
		var boite := style(CITRON if actif else Color("133f3a"), 13, 6)
		boite.content_margin_left = 12
		boite.content_margin_right = 12
		ligne.get_parent().add_theme_stylebox_override("panel", boite)
		var teinte := SOMBRE if actif else CREME
		libelle.add_theme_color_override("font_color", teinte)
		for n in autres:
			if n is Label:
				n.add_theme_color_override("font_color", teinte)
			else:
				n.modulate = teinte
		if actif:
			if titre == "Qualité":
				montrer_detail(titre, Commandes.DETAILS_QUALITES[Commandes.qualite + 1])
			elif titre == "Particules":
				montrer_detail(titre, Commandes.DETAILS_PARTICULES[Commandes.particules])
			else:
				montrer_detail(titre, infos)
	cible.focus_entered.connect(peindre.bind(true))
	cible.focus_exited.connect(peindre.bind(false))
	cible.mouse_entered.connect(func():
		if not mobile and menu.capture.is_empty():
			cible.grab_focus())
	peindre.call(false)

func _reglage(titre: String, changer: Callable, explication: String) -> void:
	var ligne := _rangée(titre)
	var pastille := PanelContainer.new()
	pastille.add_theme_stylebox_override("panel", style(Color("#092e29"), 28, 0))
	pastille.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pastille.size_flags_stretch_ratio = 1.05
	pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(pastille)
	var etapes := HBoxContainer.new()
	etapes.add_theme_constant_override("separation", 0)
	pastille.add_child(etapes)
	var valeur := Label.new()
	valeur.text = changer.call(0)
	valeur.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	valeur.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	valeur.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	valeur.add_theme_font_size_override("font_size", 24 if mobile else 20)
	valeur.add_theme_color_override("font_color", CITRON)
	for pas in [-1, 1]:
		if pas == 1:
			etapes.add_child(valeur)
		var b := bouton(etapes, "‹" if pas == -1 else "›", func():
			valeur.text = changer.call(pas)
			var infos := explication
			if titre == "Qualité":
				infos = Commandes.DETAILS_QUALITES[Commandes.qualite + 1]
			elif titre == "Particules":
				infos = Commandes.DETAILS_PARTICULES[Commandes.particules]
			montrer_detail(titre, infos))
		var haut := 62 if mobile else 35 if onglet == "commandes" else 44
		b.custom_minimum_size = Vector2(68 if mobile else 47, haut)
		b.add_theme_font_size_override("font_size", 16)
		UI.teinter(b, Color.TRANSPARENT, Color.TRANSPARENT)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var ico := UI.icone(b, "gauche" if pas == -1 else "droite", Rect2(0, 0, 19, 19), CITRON)
		ico.set_anchors_preset(Control.PRESET_CENTER)
		ico.position = (b.size - ico.size) * .5
		_survol(b, ligne, ligne.get_child(0), titre, explication)

func _rangée(titre: String) -> HBoxContainer:
	var fond := PanelContainer.new()
	if onglet != "commandes":
		fond.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var s := style(Color("#204d46"), 14, 4)
	s.content_margin_left = 12
	s.content_margin_right = 12
	fond.add_theme_stylebox_override("panel", s)
	liste.add_child(fond)
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 10)
	fond.add_child(ligne)
	var libelle := texte(ligne, titre, 20)
	libelle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	libelle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return ligne

func _commande(action: String) -> void:
	var ligne := _rangée(String(menu.ACTIONS[action]).replace(" (maintenir)", ""))
	var b := preload("res://ui/refonte/personnel/raccourci.gd").new()
	b.text = Commandes.texte(action)
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 16)
	b.custom_minimum_size = Vector2(0, 35)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = 1.05
	ligne.add_child(b)
	b.pressed.connect(menu._capturer.bind(action))
	_survol(b, ligne, ligne.get_child(0), menu.ACTIONS[action], "Appuyez sur une touche ou un bouton de manette pour modifier cette commande. Échap annule la capture.")
	menu.boutons_actions[action] = b

func reinitialiser() -> void:
	if onglet == "general":
		for bus: String in Commandes.VOLUMES:
			AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), 1.0)
		Commandes.voix_enregistrees = false
	elif onglet == "graphismes":
		Commandes.changer_qualite(-100)
		Commandes.changer_particules(-100)
		Commandes.changer_effets_vitesse(100)
		Commandes.changer_filtre(-100)
		Commandes.changer_limite(-100)
	else:
		Commandes.aide_visee = true
		for action: String in Commandes.CLAVIER:
			var nom: String = Commandes.nom_action(action)
			InputMap.action_erase_events(nom)
			# Les mêmes définitions que celles chargées au démarrage du jeu.
			for code in Commandes.CLAVIER[action]:
				var ev := InputEventKey.new()
				ev.physical_keycode = code
				InputMap.action_add_event(nom, ev)
			for code in Commandes.BOUTONS.get(action, []):
				var ev := InputEventJoypadButton.new()
				ev.button_index = code
				ev.device = -1
				InputMap.action_add_event(nom, ev)
		# Les axes de manette sont des entrées distinctes des boutons.
		var axes := {"accelerer": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "freiner": [JOY_AXIS_TRIGGER_LEFT, 1.0], "gauche": [JOY_AXIS_LEFT_X, -1.0], "droite": [JOY_AXIS_LEFT_X, 1.0], "viser_arriere": [JOY_AXIS_RIGHT_Y, 1.0]}
		for action: String in axes:
			Commandes._axe(Commandes.nom_action(action), axes[action][0], axes[action][1])
	Commandes.sauver_reglages()
	afficher(onglet)
