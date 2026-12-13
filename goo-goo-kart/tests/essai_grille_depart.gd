# Lancer avec un XDG_DATA_HOME temporaire : la grille enregistre le pilote choisi.
extends SceneTree

const PILOTES := preload("res://karts/pilotes.gd")
var grille: Control
var departs: Array = []
var connexions: Array = []
var erreurs: Array[String] = []


func _initialize() -> void:
	_essayer.call_deferred()


func _essayer() -> void:
	root.size = Vector2i(1152, 648)
	Input.emulate_mouse_from_touch = true
	grille = load("res://ui/grille_depart.gd").new()
	grille.tactile = true
	grille.jouer_solo.connect(func(arene, indice, pseudo): departs.append([arene, indice, pseudo]))
	grille.rejoindre.connect(func(adresse, pseudo): connexions.append([adresse, pseudo]))
	root.add_child(grille)
	grille.size = root.get_visible_rect().size
	# Le rendu headless n’émet pas frame_post_draw pendant le préchauffage.
	grille.vitrine.chaude = true
	grille.vitrine.prete.emit()

	grille.pilote = 0
	grille.choix_solo = true
	grille.choix_pilote()
	await create_timer(0.8).timeout
	_taper(_carte(1))
	_verifier(grille.pilote_apercu == 1 and grille.pilote == 0 and departs.is_empty(), "Le tap doit seulement afficher le pilote 1.")
	_manette(JOY_BUTTON_DPAD_RIGHT)
	_verifier(root.gui_get_focus_owner() == _carte(2) and grille.pilote_apercu == 2, "La croix doit déplacer le focus et l’aperçu au pilote 2.")
	_manette(JOY_BUTTON_A)
	_verifier(departs == [[grille.arene_id, 2, grille.pseudo]], "A doit lancer une seule partie solo avec le pilote mis en évidence.")

	grille.occupe = false
	grille.choix_solo = false
	var adresse := "ws://localhost:45555"
	grille.selection = {}
	grille.choix_pilote(adresse)
	await create_timer(0.8).timeout
	grille.selection = {"pilotes_uniques": true, "pilotes_pris": [String(PILOTES.id(1))]}
	grille._marquer_pilotes()
	_taper(_carte(1))
	_verifier(grille.pilote_apercu == 1 and grille.confirmer_pilote.disabled, "Un pilote pris reste consultable et son bouton de départ est désactivé.")
	var pilote_retenu: int = grille.pilote
	_manette(JOY_BUTTON_A)
	_verifier(connexions.is_empty() and grille.pilote == pilote_retenu, "A doit refuser le pilote pris.")
	_taper(_carte(0))
	_verifier(connexions.is_empty() and not grille.confirmer_pilote.disabled, "Le tap sur un pilote libre réactive le départ.")
	_taper(grille.confirmer_pilote)
	_verifier(connexions == [[adresse, grille.pseudo]] and grille.pilote == 0, "Le bouton tactile doit rejoindre le salon avec le pilote consulté.")
	_taper(_carte(2))
	_manette(JOY_BUTTON_A)
	_verifier(connexions.size() == 2 and grille.pilote == 2, "A doit rejoindre le salon avec le pilote libre mis en évidence.")

	grille.tactile = false
	grille.selection = {}
	grille.choix_pilote(adresse)
	await create_timer(0.8).timeout
	_manette(JOY_BUTTON_DPAD_DOWN)
	var indice: int = grille.pilote_apercu
	_verifier(indice != 2, "Le focus manette doit aussi se déplacer hors mode tactile.")
	for appui in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.pressed = appui
		_envoyer(event)
	_verifier(connexions.size() == 3 and grille.pilote == indice, "Entrée doit toujours valider la carte sur PC.")

	grille.queue_free()
	await create_timer(0.5).timeout
	for erreur in erreurs:
		printerr(erreur)
	if erreurs.is_empty():
		print("OK : grille tactile et manette, pilote pris, départ solo, connexion réseau et clavier PC")
	quit(0 if erreurs.is_empty() else 1)


func _carte(indice: int) -> Button:
	return grille.badges_pris[indice].get_parent()


func _taper(bouton: Button) -> void:
	for appui in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = bouton.get_global_rect().get_center()
		event.pressed = appui
		_envoyer(event)


func _manette(bouton: JoyButton) -> void:
	for appui in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = bouton
		event.pressed = appui
		_envoyer(event)


func _envoyer(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs.append(message)
