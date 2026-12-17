## Les livrées sont cosmétiques ; Or garde son contrôle de déblocage historique.
extends "res://ui/refonte/selections/ecran.gd"

const IDS := preload("res://karts/livrees/selection.gd").IDS
const NOMS := ["Standard", "Rouge", "Bleu", "Violet", "Bronze", "Argent", "Or", "Diamant"]
var indice_pilote := 0
var choisi := 0
var debloque := false
var plateau: SubViewportContainer
var verre: Panel
var nom: Label
var statut: Label
var aide: Label
var retour: Button
var confirmer: Button
var barre: ColorRect

func _ready() -> void:
	name = "SelectionKarts"
	menu.page.set_meta("selection_kart", true)
	debloque = menu.page.get_meta("or_debloque", false) and menu.compte.connecte() and not menu.adresse_en_attente.is_empty()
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
	statut = texte("", 19, CITRON)
	ombre(statut, 2)
	for i in IDS.size():
		var b := carte(_consulter.bind(i))
		b.name = "Kart_" + IDS[i]
		b.tooltip_text = NOMS[i] + (" · Défi or" if i == 6 else " · Apparence cosmétique")
		var vignette := image(load("res://ui/refonte/selections/apparences/%s.png" % IDS[i]), b)
		vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vignette.anchor_left = .085
		vignette.anchor_top = .085
		vignette.anchor_right = .915
		vignette.anchor_bottom = .915
		crochets(b)
		b.focus_entered.connect(_consulter.bind(i))
		b.mouse_entered.connect(func():
			if not menu.tactile and menu.page.mouse_behavior_recursive != Control.MOUSE_BEHAVIOR_DISABLED:
				b.grab_focus())
	barre = pied()
	aide = aide_navigation()
	retour = commande("B", "Retour", menu._retour_pilotes)
	confirmer = commande("A", "Valider", _valider)
	if not menu.adresse_en_attente.is_empty():
		var autorisation := Button.new()
		autorisation.hide()
		add_child(autorisation)
		autorisation.visibility_changed.connect(func():
			if autorisation.visible:
				debloque = menu.compte.connecte()
				autorisation.hide()
				_consulter(choisi))
		var progression := Label.new()
		progression.hide()
		add_child(progression)
		menu._progression(progression, autorisation)
	super._ready()
	var indice := IDS.find(menu.livree_kart)
	if indice < 0 or (indice == 6 and not debloque):
		indice = 0
	boutons[6 if menu.kart_or and debloque else indice].grab_focus()

func _consulter(indice: int) -> void:
	choisi = indice
	selectionner(indice)
	plateau.afficher(indice_pilote, IDS[indice])
	nom.text = NOMS[indice]
	confirmer.disabled = indice == 6 and not debloque
	if indice == 6:
		statut.text = "Kart or débloqué" if debloque else "Aperçu Or · Défi or requis sur un salon connecté"
	else:
		statut.text = "Apparence cosmétique · " + NOMS[indice]

func _valider() -> void:
	if confirmer.disabled or menu._pilote_pris(indice_pilote):
		return
	menu.kart_or = choisi == 6 and debloque and menu.compte.connecte()
	menu.livree_kart = IDS[choisi]
	menu.page.set_meta("kart_confirmation", true)
	menu._valider_pilote(indice_pilote)

func _disposer() -> void:
	if not is_instance_valid(verre):
		return
	disposer_vitrine(verre, plateau, nom, statut)
	disposer_pied(barre, retour, confirmer, aide)

func _input(event: InputEvent) -> void:
	if menu.modal or menu.page != get_parent() or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A:
		var focus := get_viewport().gui_get_focus_owner()
		if boutons.has(focus):
			_valider()
		elif focus is Button and not focus.disabled:
			focus.pressed.emit()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		if boutons.has(get_viewport().gui_get_focus_owner()):
			_valider()
			get_viewport().set_input_as_handled()
