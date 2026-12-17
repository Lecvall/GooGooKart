## Dialogues natifs partagés par le serveur privé, les erreurs et l’annulation du chargement.
extends Control

signal accepte(valeur: String)
signal annule

const UI := preload("res://ui/refonte/depart/ecrans.gd")
var navigation := preload("res://ui/navigation_menu.gd").new()
var cadre := Control.new()
var carte := PanelContainer.new()
var contenu := VBoxContainer.new()
var champ: LineEdit
var feedback: Label
var action: Button
var tactile := false
var accepte_vide := false
var saisie := false

static func dans_menu(m, titre: String, details: String, secret: bool, rappel: Callable, libelle := "Rejoindre", erreur := "", vide := false) -> Control:
	if is_instance_valid(m.modal):
		m._fermer_modal()
	m.dernier_focus = m.get_viewport().gui_get_focus_owner()
	m.page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var dialogue = load("res://ui/refonte/depart/dialogue_connexion.gd").new()
	dialogue.tactile = m.tactile
	dialogue.accepte_vide = vide
	m.modal = dialogue
	m.cadre.add_child(dialogue)
	dialogue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialogue.configurer(titre, details, secret, libelle, "Annuler" if secret else "Retour à la liste", erreur)
	dialogue.annule.connect(m._fermer_modal)
	dialogue.accepte.connect(func(valeur):
		m._fermer_modal()
		rappel.call(valeur))
	return dialogue

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var voile := ColorRect.new()
	voile.color = Color("032a2ab0")
	preload("res://ui/refonte/depart/rappel.gd").flouter(voile)
	voile.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cadre)
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(carte)
	var bord := UI.style(Color("092e29"), 25, true)
	bord.border_color = Color("a1d6b7")
	bord.set_border_width_all(2)
	bord.shadow_size = 5
	bord.shadow_offset = Vector2(0, 7)
	bord.set_content_margin_all(0)
	carte.add_theme_stylebox_override("panel", bord)
	var marge := MarginContainer.new()
	for cote in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + cote, 26)
	carte.add_child(marge)
	marge.add_child(contenu)
	contenu.add_theme_constant_override("separation", 15)
	resized.connect(_adapter)
	_adapter()

func configurer(titre: String, details: String, secret := false, valider := "Continuer", retour := "Retour à la liste", erreur := "") -> void:
	saisie = secret
	var entete := HBoxContainer.new()
	entete.add_theme_constant_override("separation", 13)
	contenu.add_child(entete)
	var symbole := "prive" if secret else "annulation" if valider == "Continuer" else "alerte"
	var disque := Panel.new()
	disque.custom_minimum_size = Vector2(47, 47)
	disque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	disque.add_theme_stylebox_override("panel", UI.style(Color("ffb258") if symbole == "alerte" else UI.CITRON, 24))
	entete.add_child(disque)
	UI.icone(disque, symbole, Rect2(9, 9, 29, 29), UI.SOMBRE)
	var nom := Label.new()
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nom.add_theme_color_override("font_shadow_color", Color("021b19"))
	nom.add_theme_constant_override("shadow_offset_y", 3)
	nom.text = titre
	nom.add_theme_font_override("font", UI.POLICE)
	nom.add_theme_font_size_override("font_size", 31)
	nom.add_theme_color_override("font_color", UI.CREME)
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entete.add_child(nom)
	var explication := Label.new()
	explication.text = "Le serveur ne répond plus. Vous pouvez tenter de le rejoindre à nouveau." if details == "Connexion au serveur perdue." else details
	explication.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explication.add_theme_font_override("font", UI.POLICE)
	explication.add_theme_font_size_override("font_size", 22 if tactile else 20)
	explication.add_theme_color_override("font_color", Color("c5e1d7"))
	contenu.add_child(explication)
	if secret:
		var champs := VBoxContainer.new()
		champs.add_theme_constant_override("separation", 6)
		contenu.add_child(champs)
		var etiquette := Label.new()
		etiquette.text = "Mot de passe"
		etiquette.add_theme_font_override("font", UI.POLICE)
		etiquette.add_theme_font_size_override("font_size", 21)
		etiquette.add_theme_color_override("font_color", UI.CREME)
		champs.add_child(etiquette)
		var ligne := Control.new()
		ligne.custom_minimum_size.y = 68 if tactile else 54
		champs.add_child(ligne)
		champ = LineEdit.new()
		champ.secret = true
		champ.placeholder_text = "Mot de passe du serveur"
		champ.max_length = 128
		champ.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		champ.custom_minimum_size.y = 56
		champ.add_theme_font_override("font", UI.POLICE)
		champ.add_theme_font_size_override("font_size", 23)
		champ.add_theme_color_override("font_color", UI.CREME)
		var normal := UI.style(Color("174b42"), 13, true)
		normal.content_margin_right = 65
		normal.content_margin_left = 15
		champ.add_theme_stylebox_override("normal", normal)
		var focus := normal.duplicate() as StyleBoxFlat
		focus.border_color = UI.CITRON
		focus.set_border_width_all(2)
		champ.add_theme_stylebox_override("focus", focus)
		ligne.add_child(champ)
		champ.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		champ.text_submitted.connect(func(_valeur): _valider())
		var voir := Button.new()
		voir.name = "Visibilite"
		voir.tooltip_text = "Afficher le mot de passe"
		voir.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		ligne.add_child(voir)
		voir.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
		voir.offset_left = -62
		UI.teinter(voir, Color.TRANSPARENT, UI.CREME)
		var indicateur := UI.style(Color.TRANSPARENT, 12, true)
		indicateur.border_color = UI.CITRON
		voir.add_theme_stylebox_override("focus", indicateur)
		var oeil := UI.icone(voir, "oeil", Rect2(0, 0, 31, 31))
		oeil.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
		voir.pressed.connect(func():
			champ.secret = not champ.secret
			oeil.symbole = "oeil" if champ.secret else "masque"
			oeil.queue_redraw()
			voir.tooltip_text = "Afficher le mot de passe" if champ.secret else "Masquer le mot de passe"
			champ.grab_focus())
	feedback = Label.new()
	feedback.text = erreur
	feedback.visible = not erreur.is_empty()
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.add_theme_font_override("font", UI.POLICE)
	feedback.add_theme_font_size_override("font_size", 20)
	feedback.add_theme_color_override("font_color", Color("ffd390"))
	contenu.add_child(feedback)
	var boutons := HBoxContainer.new()
	boutons.add_theme_constant_override("separation", 12)
	contenu.add_child(boutons)
	var annuler := _bouton(retour, func(): annule.emit())
	boutons.add_child(annuler)
	action = _bouton(valider, _valider)
	for etat in ["normal", "hover", "pressed"]:
		action.add_theme_stylebox_override(etat, UI.style(UI.CITRON, 30))
	action.add_theme_color_override("font_color", UI.SOMBRE)
	action.add_theme_color_override("font_focus_color", UI.SOMBRE)
	boutons.add_child(action)
	if not tactile:
		annuler.add_child(preload("res://ui/refonte/depart/rappel.gd").new(false, false))
		action.add_child(preload("res://ui/refonte/depart/rappel.gd").new(true, true))
	_adapter.call_deferred()
	if champ:
		champ.grab_focus.call_deferred()
	else:
		action.grab_focus.call_deferred()

func _bouton(titre: String, rappel: Callable) -> Button:
	var b := Button.new()
	b.text = titre
	b.custom_minimum_size.y = 60
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_override("font", UI.POLICE)
	b.add_theme_font_size_override("font_size", 23 if tactile else 20)
	b.add_theme_color_override("font_color", UI.CREME)
	b.add_theme_color_override("font_focus_color", UI.CREME)
	for etat in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(etat, UI.style(Color("24534b"), 30))
	var focus := UI.style(Color.TRANSPARENT, 30, true)
	focus.border_color = UI.CREME
	focus.set_border_width_all(3)
	b.add_theme_stylebox_override("focus", focus)
	b.pressed.connect(rappel)
	return b

func _adapter() -> void:
	var facteur := maxf(size.x / 1152.0, .1)
	cadre.scale = Vector2.ONE * facteur
	cadre.size = size / facteur
	carte.custom_minimum_size.x = 656 if tactile else 560
	carte.size.x = carte.custom_minimum_size.x
	carte.size.y = 0
	carte.position = (cadre.size - carte.size) / 2
	# Les conteneurs terminent leur mise en page à la fin de l’image.
	centrer.call_deferred()

func centrer() -> void:
	carte.position = (cadre.size - carte.size) / 2

func _valider() -> void:
	if saisie and champ.text.is_empty() and not accepte_vide:
		feedback.text = "Saisissez le mot de passe du serveur."
		feedback.show()
		champ.grab_focus()
		_adapter()
		return
	var valeur := champ.text if saisie else ""
	if saisie:
		champ.clear()
	accepte.emit(valeur)

func _traiter(event: InputEvent) -> bool:
	if navigation.traiter(self, event):
		return true
	if not event.is_pressed() or event.is_echo():
		return false
	if (event is InputEventKey and event.keycode == KEY_ESCAPE) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B):
		annule.emit()
		return true
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A:
		var focus = get_viewport().gui_get_focus_owner()
		if focus is Button:
			focus.pressed.emit()
		else:
			_valider()
		return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and _traiter(event):
		get_viewport().set_input_as_handled()
