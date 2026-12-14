## Exerce les vrais boutons et les captures des deux menus, puis restaure les préférences.
extends SceneTree

var erreurs := 0

func _initialize() -> void:
	essayer.call_deferred()

func verifier(condition: bool, texte: String) -> void:
	if not condition:
		erreurs += 1
		push_error(texte)

func essayer() -> void:
	root.size = Vector2i(1152, 648)
	var commandes := root.get_node("Commandes")
	var sauvegarde := FileAccess.get_file_as_bytes(commandes.FICHIER) if FileAccess.file_exists(commandes.FICHIER) else PackedByteArray()
	var entrees := {}
	for action in commandes.CLAVIER:
		var nom: String = commandes.nom_action(action)
		entrees[nom] = InputMap.action_get_events(nom)
	var pause = load("res://ui/hud/menu_pause.gd").new()
	root.add_child(pause)
	pause.size = Vector2(1152, 648)
	pause.show()
	pause.options()
	var aide_initiale: bool = commandes.aide_visee
	var aides: Array = pause.liste.get_children().filter(func(n): return n is CheckButton and n.text == "Aide à la visée")
	verifier(aides.size() == 1, "Aide à la visée dans la pause")
	if aides.size() == 1:
		aides[0].button_pressed = not aide_initiale
		commandes.aide_visee = aide_initiale
		commandes.charger_reglages()
		verifier(commandes.aide_visee != aide_initiale, "Aide enregistrée depuis la pause")
	var boutons: Array = pause.liste.get_children().filter(func(n): return n is Button and n.text.begins_with("Vénérarbre :"))
	verifier(boutons.size() == 1, "Une seule commande Vénérarbre dans les paramètres de pause")
	if boutons.size() == 1:
		boutons[0].pressed.emit()
		verifier(pause.capture == "venerarbre", "Capture depuis le vrai bouton de pause")
		var touche := InputEventKey.new()
		touche.physical_keycode = KEY_U
		touche.pressed = true
		root.push_input(touche, true)
		verifier(pause.capture.is_empty(), "Capture pause terminée")
		verifier(InputMap.action_get_events("p1_venerarbre").any(func(ev): return ev is InputEventKey and ev.physical_keycode == KEY_U), "Touche U enregistrée depuis la pause")
	pause.hide()
	var accueil = load("res://ui/grille_depart.gd").new()
	accueil.tactile = false
	root.add_child(accueil)
	accueil.horloge.stop()
	accueil.options()
	var lignes := accueil.boutons_actions.venerarbre.get_parent() as Control
	var index: int = accueil.boutons_actions.venerarbre.get_index() + 1
	verifier(lignes.get_child(index).text == "Aide à la visée", "Aide juste après Vénérarbre à l'accueil")
	lignes.get_child(index + 2).pressed.emit()
	commandes.charger_reglages()
	verifier(commandes.aide_visee == aide_initiale, "Aide rétablie depuis l'accueil")
	verifier(accueil.boutons_actions.has("venerarbre"), "Vénérarbre dans les paramètres accueil")
	if accueil.boutons_actions.has("venerarbre"):
		accueil.boutons_actions.venerarbre.pressed.emit()
		verifier(accueil.capture == "venerarbre", "Capture depuis le vrai bouton accueil")
		var bouton := InputEventJoypadButton.new()
		bouton.button_index = JOY_BUTTON_LEFT_STICK
		bouton.pressed = true
		root.push_input(bouton, true)
		verifier(accueil.capture.is_empty(), "Capture accueil terminée")
		InputMap.action_erase_events("p1_venerarbre")
		commandes.charger_reglages()
		var evenements := InputMap.action_get_events("p1_venerarbre")
		verifier(evenements.any(func(ev): return ev is InputEventKey and ev.physical_keycode == KEY_U), "Touche pause conservée après rechargement")
		verifier(evenements.any(func(ev): return ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_LEFT_STICK), "Bouton manette accueil conservé après rechargement")
	for lecteur in root.find_children("*", "AudioStreamPlayer", true, false):
		lecteur.stop()
		lecteur.stream = null
	await create_timer(.15).timeout
	accueil.queue_free()
	pause.queue_free()
	for nom in entrees:
		InputMap.action_erase_events(nom)
		for ev in entrees[nom]: InputMap.action_add_event(nom, ev)
	if sauvegarde.is_empty():
		DirAccess.remove_absolute(commandes.FICHIER)
	else:
		var fichier := FileAccess.open(commandes.FICHIER, FileAccess.WRITE)
		fichier.store_buffer(sauvegarde)
		fichier.close()
	await process_frame
	# Laisser le thread audio libérer les lecteurs du menu avant la fermeture.
	await create_timer(.2).timeout
	print("Remappage Vénérarbre pause et accueil : %d erreur(s)" % erreurs)
	quit(1 if erreurs else 0)
