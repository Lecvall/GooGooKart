## Toutes les livrées sont consultables, y compris les médailles à débloquer.
extends "res://ui/refonte/selections/ecran.gd"

const IDS := preload("res://karts/livrees/selection.gd").IDS
const NOMS := ["Standard", "Rouge", "Bleu", "Violet", "Bronze", "Argent", "Or", "Diamant"]
const Joueur := preload("res://karts/livrees/joueur.gd")

var indice_pilote := 0
var choisi := 0
var progression := {}
var cadenas := {}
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
		b.tooltip_text = NOMS[i]
		var vignette := image(load("res://ui/refonte/selections/apparences/%s.png" % IDS[i]), b)
		vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vignette.anchor_left = .085
		vignette.anchor_top = .085
		vignette.anchor_right = .915
		vignette.anchor_bottom = .915
		crochets(b)
		if IDS[i] in Joueur.MEDAILLES:
			var verrou := UI.icone(b, "prive", Rect2(0, 0, 25, 25))
			verrou.set_anchors_preset(Control.PRESET_TOP_RIGHT, true)
			verrou.offset_left = -33
			verrou.offset_top = 8
			verrou.offset_right = -8
			verrou.offset_bottom = 33
			cadenas[IDS[i]] = verrou
		b.focus_entered.connect(_consulter.bind(i))
		b.mouse_entered.connect(func():
			if not menu.tactile and menu.page.mouse_behavior_recursive != Control.MOUSE_BEHAVIOR_DISABLED:
				b.grab_focus())
	barre = pied()
	aide = aide_navigation()
	retour = commande("B", "Retour", menu._retour_pilotes)
	confirmer = commande("A", "Valider", _valider)
	super._ready()
	var indice := IDS.find(menu.livree_kart)
	boutons[indice if indice >= 0 and not _verrouille(IDS[indice]) else 0].grab_focus()
	_charger_progression()

func _verrouille(livree: String) -> bool:
	return livree in Joueur.MEDAILLES and (not menu.compte.connecte()
		or progression.get(livree, {}).get("debloque") != true)

func _charger_progression() -> void:
	if not menu.compte.connecte():
		return
	var reponse: Dictionary = await menu.compte.demander("/or?medailles=1")
	if not is_inside_tree() or menu.page != get_parent() or not reponse.ok:
		return
	var donnees: Dictionary = reponse.donnees
	if donnees.get("medailles") is Dictionary:
		for id: String in Joueur.MEDAILLES:
			var etat = donnees.medailles.get(id)
			if etat is Dictionary and etat.get("circuits") is Array and etat.get("debloque") is bool:
				progression[id] = etat
	elif donnees.get("circuits") is Array and donnees.get("debloque") is bool:
		progression["or"] = donnees
	for id: String in cadenas:
		cadenas[id].visible = _verrouille(id)
	var dernier := IDS.find(menu.livree_kart)
	if choisi == 0 and dernier > 0 and not _verrouille(IDS[dernier]):
		boutons[dernier].grab_focus()
	else:
		_consulter(choisi)

func _consulter(indice: int) -> void:
	choisi = indice
	selectionner(indice)
	var livree: String = IDS[indice]
	plateau.afficher(indice_pilote, livree)
	nom.text = NOMS[indice]
	confirmer.disabled = _verrouille(livree)
	if livree in Joueur.MEDAILLES:
		var etat: Dictionary = progression.get(livree, {})
		if not confirmer.disabled:
			statut.text = "Kart %s débloqué" % NOMS[indice]
		elif not etat.is_empty():
			statut.text = "%s · %d/%d circuits" % [NOMS[indice], etat.circuits.size(), int(etat.get("total", menu.PISTES.size()))]
		else:
			statut.text = "%s · %s" % [NOMS[indice], "Défi à 1 000 cc" if menu.compte.connecte() else "Compte requis"]
	else:
		statut.text = "Apparence cosmétique · " + NOMS[indice]

func _valider() -> void:
	var livree: String = IDS[choisi]
	if _verrouille(livree) or menu._pilote_pris(indice_pilote):
		return
	menu.kart_or = livree == "or"
	menu.livree_kart = livree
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
