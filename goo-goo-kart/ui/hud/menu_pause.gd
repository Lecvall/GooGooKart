## Menu commun aux commandes tactiles, au clavier et à la manette.
extends Control

# Même catalogue de commandes que les paramètres de l’accueil.
const ACTIONS := preload("res://ui/grille_depart.gd").ACTIONS
const SAPIN := Color("#12382e")
const CREME := Color("#fff4d7")
const CITRON := Color("#d6ff4b")
const POLICE := preload("res://ui/polices/titre.tres")
const PICTOS := preload("res://ui/theme/pictos_pause.svg")
const ICONES := {"Reprendre": 0, "Paramètres": 1, "Replacer le kart": 2, "Se déconnecter": 3, "Retour": 4, "Annuler": 5,
	"Revoir depuis le départ": 2, "Quitter la revue": 3}

var vue := ScrollContainer.new()
var titre_page := Label.new()
var animation: Tween
var hud: CanvasLayer
var liste: VBoxContainer
var navigation := preload("res://ui/navigation_menu.gd").new()
var retour := ""
var capture := ""
var boutons_actions := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var fond := ColorRect.new()
	fond.color = Color("#071d22a6")
	add_child(fond)
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panneau := PanelContainer.new()
	panneau.add_theme_stylebox_override("panel", boite(SAPIN, 22))
	centre.add_child(panneau)
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 0)
	panneau.add_child(pile)
	titre_page.add_theme_font_override("font", POLICE)
	titre_page.add_theme_color_override("font_color", CREME)
	titre_page.add_theme_font_size_override("font_size", 39)
	titre_page.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	titre_page.custom_minimum_size.y = 76
	pile.add_child(titre_page)
	titre_page.draw.connect(func():
		for y in 3:
			for x in 4:
				if (x + y) % 2 == 0:
					var pt := Vector2(titre_page.size.x - 67 + x * 11 - y * 3, 21 + y * 11)
					titre_page.draw_colored_polygon(PackedVector2Array([pt, pt + Vector2(11,0), pt + Vector2(8,11), pt + Vector2(-3,11)]), CITRON))
	var corps := PanelContainer.new()
	corps.add_theme_stylebox_override("panel", boite(CREME, 18, 18))
	pile.add_child(corps)
	vue.follow_focus = true
	vue.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	corps.add_child(vue)
	liste = VBoxContainer.new()
	liste.size_flags_horizontal = SIZE_EXPAND_FILL
	liste.add_theme_constant_override("separation", 8)
	vue.add_child(liste)
	hide()

func boite(couleur: Color, rayon: int, marge := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = couleur
	style.set_corner_radius_all(rayon)
	for cote in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(cote, marge)
	return style

func vider(titre: String, hauteur: int, largeur := 536) -> void:
	capture = ""
	boutons_actions.clear()
	for enfant in liste.get_children():
		liste.remove_child(enfant)
		enfant.queue_free()
	titre_page.text = "  " + titre.to_upper()
	vue.custom_minimum_size = Vector2(minf(largeur, size.x - 60), minf(hauteur, size.y - 140))
	vue.scroll_vertical = 0

func bouton(texte: String, rappel: Callable, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = texte
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 70
	b.add_theme_font_override("font", POLICE)
	b.add_theme_font_size_override("font_size", 28)
	for etat in ["normal", "hover", "pressed", "focus"]:
		var actif: bool = etat != "normal"
		var style := boite(CITRON if actif else SAPIN, 12)
		style.content_margin_left = 18
		b.add_theme_stylebox_override(etat, style)
		var suffixe: String = "" if not actif else "_" + etat
		b.add_theme_color_override("font" + suffixe + "_color", SAPIN if actif else CREME)
		b.add_theme_color_override("icon" + ("_normal" if not actif else suffixe) + "_color", SAPIN if actif else CREME)
	if ICONES.has(texte):
		var picto := AtlasTexture.new()
		picto.atlas = PICTOS
		picto.region = Rect2(24 * int(ICONES[texte]), 0, 24, 24)
		b.icon = picto
		b.add_theme_constant_override("h_separation", 18)
	(parent if parent else liste).add_child(b)
	b.pressed.connect(rappel)
	return b

func basculer(ouvert: bool) -> void:
	visible = ouvert
	hud.partie.basculer_pause(ouvert)
	if hud.touches:
		hud.touches.visible = not ouvert
	if ouvert:
		move_to_front()
		if animation:
			animation.kill()
		modulate.a = .4
		animation = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		animation.tween_property(self, "modulate:a", 1.0, .14)
		accueil()

func accueil(cible := "") -> void:
	retour = ""
	if not hud.partie.revue.is_empty():
		_accueil_revue(cible)
		return
	var redemarrage: bool = hud.partie.course != null and hud.partie.course.peut_recommencer()
	vider("Pause" if hud.partie.solo else "Menu de partie", 382 if redemarrage else 304)
	var reprendre := bouton("Reprendre", basculer.bind(false))
	var parametres := bouton("Paramètres", options)
	if redemarrage:
		bouton("Recommencer la course", hud.partie.recommencer_speedrun)
	bouton("Replacer le kart", func():
		basculer(false)
		Input.action_press("p1_retour")
		await get_tree().physics_frame
		await get_tree().physics_frame
		Input.action_release("p1_retour"))
	var quitter := bouton("Se déconnecter", confirmer)
	{"Paramètres":parametres, "Se déconnecter":quitter}.get(cible, reprendre).grab_focus()

## La revue n'a pas de kart à conduire : ni replacement, ni relance Speedrun.
func _accueil_revue(cible := "") -> void:
	vider("Revue", 304)
	var reprendre := bouton("Reprendre", basculer.bind(false))
	var parametres := bouton("Paramètres", options)
	bouton("Revoir depuis le départ", func():
		basculer(false)
		hud.partie.revoir.emit())
	var quitter := bouton("Quitter la revue", func():
		basculer(false)
		hud.quitter.emit())
	{"Paramètres":parametres, "Se déconnecter":quitter}.get(cible, reprendre).grab_focus()

func confirmer() -> void:
	vider("Déconnexion", 190)
	legende("Se déconnecter de la partie ?", liste)
	retour = "Se déconnecter"
	bouton("Annuler", accueil.bind(retour)).grab_focus()
	bouton("Se déconnecter", func():
		basculer(false)
		hud.quitter.emit())

func legende(texte: String, parent: Control) -> Label:
	var label := Label.new()
	label.text = texte
	label.add_theme_font_override("font", POLICE)
	label.add_theme_font_size_override("font_size", 21)
	label.add_theme_color_override("font_color", SAPIN)
	parent.add_child(label)
	return label

## Curseur en pourcentage, sauvegardé à chaque changement.
func reglage(titre: String, mini: float, maxi: float, actuelle: float, appliquer: Callable) -> void:
	var ligne := HBoxContainer.new()
	liste.add_child(ligne)
	var label := legende(titre, ligne)
	label.custom_minimum_size.x = 158
	var curseur := HSlider.new()
	curseur.min_value = mini
	curseur.max_value = maxi
	curseur.step = .05
	curseur.value = actuelle
	curseur.custom_minimum_size = Vector2(80, 46)
	curseur.size_flags_horizontal = SIZE_EXPAND_FILL
	curseur.add_theme_stylebox_override("slider", boite(SAPIN, 5, 5))
	for etat in ["grabber_area", "grabber_area_highlight"]:
		curseur.add_theme_stylebox_override(etat, boite(Color("#79a623"), 5, 5))
	ligne.add_child(curseur)
	var pourcent := legende("%d %%" % roundi(curseur.value * 100), ligne)
	pourcent.custom_minimum_size.x = 65
	pourcent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	curseur.value_changed.connect(func(valeur):
		pourcent.text = "%d %%" % roundi(valeur * 100)
		appliquer.call(valeur)
		Commandes.sauver_reglages())

## Ligne « titre ‹ valeur › » : changer(pas) avance d’un cran (0 pour lire) et rend le texte affiché.
func choix(titre: String, changer: Callable) -> void:
	var ligne := HBoxContainer.new()
	liste.add_child(ligne)
	legende(titre, ligne).custom_minimum_size.x = 158
	var valeur := legende(changer.call(0), ligne)
	valeur.size_flags_horizontal = SIZE_EXPAND_FILL
	valeur.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var moins := bouton("‹", func(): valeur.text = changer.call(-1), ligne)
	var plus := bouton("›", func(): valeur.text = changer.call(1), ligne)
	ligne.move_child(moins, 1)
	for b in [moins, plus]:
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(64, 46)
		for etat in ["normal", "hover", "pressed", "focus"]:
			b.get_theme_stylebox(etat).content_margin_left = 0

## Onglets Général / Graphismes en tête des paramètres ; le choisi est en citron.
func onglets(actif: String) -> void:
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 8)
	liste.add_child(ligne)
	for nom in ["Général", "Graphismes"]:
		var b := bouton(nom, options.bind(true) if nom == "Général" else graphismes, ligne)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size.y = 50
		b.add_theme_font_size_override("font_size", 22)
		if nom == actif:
			b.add_theme_color_override("font_color", CITRON)

## Réglages pour les machines modestes, appliqués aussitôt à la partie.
func graphismes() -> void:
	vider("Paramètres", 472, 630)
	retour = "Paramètres"
	bouton("Retour", accueil.bind(retour))
	onglets("Graphismes")
	(liste.get_child(1).get_child(1) as Button).grab_focus()
	var detail := legende("", liste)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 17)
	var detailler := func(changer: Callable) -> Callable:
		return func(pas: int):
			var texte: String = changer.call(pas)
			detail.text = Commandes.DETAILS_QUALITES[Commandes.qualite + 1] + "\n" + Commandes.DETAILS_PARTICULES[Commandes.particules]
			return texte
	choix("Qualité", detailler.call(Commandes.changer_qualite))
	choix("Particules", detailler.call(Commandes.changer_particules))
	choix("Images/s", Commandes.changer_limite)
	choix("Filtre", Commandes.changer_filtre)
	liste.move_child(detail, -1)

func options(onglet := false) -> void:
	vider("Paramètres", 472, 630)
	retour = "Paramètres"
	var precedent := bouton("Retour", accueil.bind(retour))
	onglets("Général")
	(liste.get_child(1).get_child(0) if onglet else precedent).grab_focus()
	for bus in Commandes.VOLUMES:
		var index := AudioServer.get_bus_index(bus)
		reglage(Commandes.VOLUMES[bus], 0.0, 1.0,
			AudioServer.get_bus_volume_linear(index), func(valeur): AudioServer.set_bus_volume_linear(index, valeur))
	choix("Voix enregistrées", Commandes.changer_voix_enregistrees)
	reglage("Souris à pied", .25, 3.0, Commandes.sensibilite_souris, func(valeur): Commandes.sensibilite_souris = valeur)
	if OS.has_feature("web"):
		var precision := CheckButton.new()
		precision.text = "Visée de précision sans verrou"
		precision.tooltip_text = "Pour les petits mouvements perdus. Maintiens la molette pour replacer le pointeur."
		precision.button_pressed = Commandes.souris_sans_verrou
		precision.add_theme_color_override("font_color", SAPIN)
		precision.toggled.connect(func(active):
			Commandes.souris_sans_verrou = active
			Commandes.sauver_reglages())
		liste.add_child(precision)
	legende("Commandes", liste)
	for action: String in ACTIONS:
		var b := bouton(nom_action(action) + " : " + Commandes.texte(action), func(): pass)
		b.add_theme_font_size_override("font_size", 20)
		b.custom_minimum_size.y = 54
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		boutons_actions[action] = b
		b.pressed.connect(func():
			capture = action
			b.text = "Appuyez sur une touche…")
		if action == "venerarbre":
			var aide := CheckButton.new()
			aide.text = "Aide à la visée"
			aide.button_pressed = Commandes.aide_visee
			aide.add_theme_color_override("font_color", SAPIN)
			aide.toggled.connect(func(active):
				Commandes.aide_visee = active
				Commandes.sauver_reglages())
			liste.add_child(aide)

func nom_action(action: String) -> String:
	if action == "retour" and hud.partie.course and hud.partie.course.speedrun:
		return "Recommencer (clavier) / replacer"
	return ACTIONS[action]

func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if capture.is_empty() and navigation.traiter(liste, ev):
		get_viewport().set_input_as_handled()
		return
	if not ev.is_pressed() or ev.is_echo():
		return
	if capture.is_empty():
		if ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_B:
			get_viewport().set_input_as_handled()
			if retour.is_empty():
				basculer(false)
			else:
				accueil(retour)
			return
		# Godot fournit les directions de manette dans ui_*, mais pas le bouton A.
		var focus := get_viewport().gui_get_focus_owner()
		if ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_A and focus is Button and is_ancestor_of(focus):
			get_viewport().set_input_as_handled()
			if not focus.disabled:
				if focus.toggle_mode:
					focus.button_pressed = not focus.button_pressed
				focus.pressed.emit()
		return
	if ev.is_action("p1_quitter") or ev is InputEventKey or ev is InputEventJoypadButton or (ev is InputEventJoypadMotion and absf(ev.axis_value) > .7):
		if not ev.is_action("p1_quitter"):
			Commandes.changer(capture, ev)
		for action: String in boutons_actions:
			boutons_actions[action].text = nom_action(action) + " : " + Commandes.texte(action)
		capture = ""
	get_viewport().set_input_as_handled()
