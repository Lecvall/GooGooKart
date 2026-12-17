extends "res://ui/refonte/selections/ecran.gd"

const PILOTES := preload("res://karts/pilotes.gd")
var plateau: SubViewportContainer
var verre: Panel
var nom: Label
var statut: Label
var retour: Button
var detail: Button
var confirmer: Button
var barre: ColorRect
var choisi := 0

func _ready() -> void:
	name = "SelectionPilotes"
	verre = Panel.new()
	verre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	verre.add_theme_stylebox_override("panel", style(Color("#baffef55"), Color("#9cd9c7"), 10))
	add_child(verre)
	plateau = preload("res://ui/refonte/selections/plateau.gd").new()
	add_child(plateau)
	nom = texte("", 51)
	ombre(nom, 5)
	nom.add_theme_constant_override("outline_size", 10)
	nom.add_theme_color_override("font_outline_color", SOMBRE)
	statut = texte("", 17, CITRON)
	ombre(statut, 2)
	for i in PILOTES.FICHES.size():
		var b := carte(menu._consulter_pilote.bind(i) if menu.tactile else menu._valider_pilote.bind(i))
		b.name = "Pilote_%s" % PILOTES.id(i)
		b.tooltip_text = PILOTES.FICHES[i].nom
		var portrait := image(load("res://ui/refonte/selections/portraits/%s.png" % PILOTES.id(i)), b)
		portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		portrait.offset_left = 8
		portrait.offset_top = 8
		portrait.offset_right = -8
		portrait.offset_bottom = -8
		crochets(b)
		var badge := Panel.new()
		badge.add_theme_stylebox_override("panel", style(SOMBRE, CREME, 15))
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(badge)
		badge.position = Vector2(70, 5)
		badge.size = Vector2(66, 30)
		var mention := Label.new()
		mention.text = "Pris"
		mention.add_theme_font_override("font", POLICE)
		mention.add_theme_font_size_override("font_size", 18)
		mention.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mention.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		badge.add_child(mention)
		menu.badges_pris.append(badge)
		b.focus_entered.connect(_consulter.bind(i))
		b.mouse_entered.connect(func():
			if not menu.tactile and menu.page.mouse_behavior_recursive != Control.MOUSE_BEHAVIOR_DISABLED:
				b.grab_focus())
	barre = pied()
	retour = commande("B", "Retour", menu._retour_pilotes)
	detail = commande("X", "GooGoo Time", _detail)
	confirmer = commande("A", "Valider", func(): menu._valider_pilote(choisi))
	menu.confirmer_pilote = confirmer
	# Le service existant reste la seule autorité pour le déblocage Or.
	var autorisation := Button.new()
	autorisation.visible = false
	autorisation.visibility_changed.connect(func():
		if autorisation.visible:
			menu.page.set_meta("or_debloque", true)
			autorisation.hide())
	add_child(autorisation)
	var progression := Label.new()
	progression.hide()
	add_child(progression)
	if not menu.adresse_en_attente.is_empty():
		menu._progression(progression, autorisation)
	super._ready()
	boutons[menu.pilote].grab_focus()
	menu._marquer_pilotes()

func _disposer() -> void:
	if not is_instance_valid(verre):
		return
	disposer_vitrine(verre, plateau, nom, statut)
	disposer_pied(barre, retour, confirmer, detail)

func _consulter(indice: int) -> void:
	choisi = indice
	menu.pilote_apercu = indice
	selectionner(indice)
	plateau.afficher(indice)
	nom.text = PILOTES.FICHES[indice].get("nom_court", PILOTES.FICHES[indice].nom)
	nom.add_theme_font_size_override("font_size", 51)
	menu._ajuster(nom, nom.size.x - 16)
	confirmer.disabled = menu._pilote_pris(indice)
	statut.text = "Pilote déjà pris dans ce salon" if confirmer.disabled else ("Solo : progression non sauvegardée" if menu.choix_solo else ("Connecté : " + menu.compte.pseudo if menu.compte.connecte() else "Invité : progression non sauvegardée"))

func _detail() -> void:
	if menu.modal:
		return
	menu.dernier_focus = get_viewport().gui_get_focus_owner()
	menu.page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var fiche: Dictionary = PILOTES.FICHES[choisi]
	var course: bool = menu.selection.get("mode", "Bataille") == "Course"
	var effet: String = fiche.get("effet_course", fiche.effet) if course else fiche.effet
	if course and fiche.id == &"margeniol":
		var cc: int = int(menu.selection.get("cylindree", menu.Cylindree.DEFAUT))
		effet = effet.format(menu.Cylindree.impacts(menu.Cylindree.FACTEURS.get(cc, menu.Cylindree.FACTEURS[menu.Cylindree.DEFAUT])))
	var fenetre := preload("res://ui/refonte/selections/detail.gd").new()
	fenetre.menu = menu
	fenetre.titre = fiche.nom
	fenetre.contenu = "%s\n\nGOOGOO TIME · %s\n%s\n\n%s" % [fiche.description, PILOTES.texte_recharge(fiche), PILOTES.nom_pouvoir(fiche, course), effet]
	menu.modal = fenetre
	menu.add_child(fenetre)
	fenetre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _input(event: InputEvent) -> void:
	if menu.modal or menu.page != get_parent() or not event.is_pressed() or event.is_echo():
		return
	if (event is InputEventKey and event.keycode == KEY_X) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X):
		_detail()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and boutons.has(get_viewport().gui_get_focus_owner()):
		menu._valider_pilote(choisi)
		get_viewport().set_input_as_handled()
