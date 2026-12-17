## Grille du catalogue courant : six lieux en 3 + 3, sept en 4 + 3, huit en 4 + 4.
extends "res://ui/refonte/selections/ecran.gd"

var pistes := false
var ids: Array = []
var choisi := 0
var titre: Label
var logo: TextureRect
var changer: Button
var retour: Button
var confirmer: Button
var aide: Label
var barre: ColorRect

func _ready() -> void:
	name = "SelectionCircuits" if pistes else "SelectionArenes"
	ids = menu.PISTES.keys() if pistes else menu.ARENES.ARENES.keys()
	logo = image(UI.LOGO)
	var reflet := image(UI.LOGO, logo)
	reflet.show_behind_parent = true
	reflet.modulate = Color("021b1978")
	reflet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reflet.position = Vector2(1, 3)
	titre = texte("Choisir un circuit" if pistes else "Choisir une arène", 45)
	ombre(titre, 3)
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	titre.add_theme_constant_override("outline_size", 10)
	titre.add_theme_color_override("font_outline_color", SOMBRE)
	if menu.choix_solo:
		changer = bouton("Arènes" if pistes else "Circuits", menu.choix_arene.bind(not pistes))
		changer.add_theme_font_size_override("font_size", 21)
		var focus := style(Color.TRANSPARENT, CITRON, 25)
		focus.set_border_width_all(3)
		changer.add_theme_stylebox_override("focus", focus)
		changer.add_theme_color_override("font_focus_color", CREME)
		var fleche := UI.icone(changer, "droite", Rect2(0, 0, 23, 23))
		changer.mouse_entered.connect(func(): fleche.modulate = SOMBRE)
		changer.mouse_exited.connect(func(): fleche.modulate = CREME)
		fleche.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		fleche.position = Vector2(changer.size.x - 36, changer.size.y * .5 - 11)
		if not menu.tactile:
			UI.pastille(changer, "Y", CREME)
			changer.get_node("Pastille").position.x = 13
			for etat in ["normal", "hover", "pressed"]:
				changer.get_theme_stylebox(etat).content_margin_right = 32
	for i in ids.size():
		var id: String = ids[i]
		var b := carte(_valider)
		b.name = "Lieu_" + id
		b.set_meta("lieu", id)
		var vignette := UI.image(b, Rect2(0, 0, 320, 170))
		vignette.texture = menu._vignette(id)
		vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vignette.offset_left = 5
		vignette.offset_right = -5
		vignette.offset_top = 5
		vignette.anchor_bottom = 0.83
		var nom := Label.new()
		nom.text = menu.PISTES[id] if pistes else menu.ARENES.nom(id)
		nom.add_theme_font_override("font", POLICE)
		nom.add_theme_font_size_override("font_size", 23 if ids.size() <= 6 else 21)
		nom.add_theme_color_override("font_color", CREME)
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ombre(nom, 2)
		b.add_child(nom)
		nom.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		nom.anchor_top = 0.83
		for etat in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(etat, style(SOMBRE, Color("#80c4ab"), 17))
		crochets(b, true)
		if not pistes and not menu.ARENES.disponible(id):
			b.disabled = true
			nom.text += " · À venir"
		b.focus_entered.connect(_consulter.bind(i))
		b.mouse_entered.connect(func():
			if not menu.tactile and not b.disabled and menu.page.mouse_behavior_recursive != Control.MOUSE_BEHAVIOR_DISABLED:
				b.grab_focus())
		# Un tap consulte ; un deuxième tap sur Valider effectue l’action réelle.
		b.pressed.disconnect(_valider)
		b.pressed.connect(func():
			b.grab_focus()
			if not menu.tactile:
				_valider())
	barre = pied()
	retour = commande("B", "Retour", menu._retour_arene)
	aide = aide_navigation()
	confirmer = commande("A", "Valider", _valider)
	super._ready()
	var indice: int = ids.find(menu.piste_id if pistes else menu.arene_id)
	boutons[maxi(0, indice)].grab_focus()

func _consulter(indice: int) -> void:
	choisi = indice
	selectionner(indice)
	for i in boutons.size():
		var b := boutons[i]
		for etat in ["normal", "hover", "pressed", "focus"]:
			var fond := style(CITRON if i == indice else SOMBRE, Color("#80c4ab"), 17)
			fond.shadow_color = Color("031f20a8")
			fond.shadow_offset = Vector2(0, 5)
			fond.shadow_size = 4
			b.add_theme_stylebox_override(etat, fond)
		for enfant in b.get_children():
			if enfant is Label:
				enfant.add_theme_color_override("font_color", SOMBRE if i == indice else CREME)
				enfant.add_theme_color_override("font_shadow_color", Color.TRANSPARENT if i == indice else Color("041d19ed"))

func _valider() -> void:
	if boutons[choisi].disabled:
		return
	if pistes:
		menu._valider_piste_solo(ids[choisi])
	else:
		menu._valider_arene(ids[choisi])

func _disposer() -> void:
	if not is_instance_valid(titre):
		return
	poser(logo, Rect2(0.035, 0.025, 0.17, 0.13))
	poser(titre, Rect2(0.215, 0.025, 0.58, 0.13))
	if changer:
		poser(changer, Rect2(0.80, 0.055, 0.17, 0.08))
	var colonnes := 3 if boutons.size() <= 6 else 4
	var marge := 0.04
	var espace := 0.022
	var largeur := (1.0 - marge * 2 - espace * (colonnes - 1)) / colonnes
	for i in boutons.size():
		var rangee := floori(i / float(colonnes))
		var effectif := mini(colonnes, boutons.size() - rangee * colonnes)
		var debut := (1.0 - effectif * largeur - (effectif - 1) * espace) / 2.0
		poser(boutons[i], Rect2(debut + (i % colonnes) * (largeur + espace), 0.19 + rangee * 0.355, largeur, 0.325))
	disposer_pied(barre, retour, confirmer, aide)
	if changer and changer.has_node("Pastille"):
		changer.get_node("Pastille").position.y = (changer.size.y - 33) / 2

func _input(event: InputEvent) -> void:
	if menu.modal or menu.page != get_parent() or not event.is_pressed() or event.is_echo():
		return
	if menu.choix_solo and ((event is InputEventKey and event.keycode == KEY_Y) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y)):
		menu.choix_arene(not pistes)
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A:
		var focus := get_viewport().gui_get_focus_owner()
		if boutons.has(focus):
			_valider()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and boutons.has(get_viewport().gui_get_focus_owner()):
		_valider()
		get_viewport().set_input_as_handled()
