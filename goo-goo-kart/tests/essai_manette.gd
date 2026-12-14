extends SceneTree


func _initialize() -> void:
	_essayer.call_deferred()


func _essayer() -> void:
	var partie := (load("res://partie/partie.tscn") as PackedScene).instantiate()
	root.add_child(partie)
	if not partie._inscrire_kart(1, "A", 0):
		printerr("Impossible d’inscrire le kart local")
		quit(1)
		return
	partie.phase = "en_cours"
	var pouvoirs := partie.get_node("Pouvoirs")
	var combat := partie.get_node("Combat")
	var commandes: PlayerKartInput = pouvoirs.kart(1).commandes
	var erreurs: Array[String] = []
	for appareil in [0, 1, 2]:
		# Une activation lance une salve, dont chaque élément a son propre numéro.
		var salves_avant: Array = combat.salves.keys()
		combat.etats[1].arme = "Knacki froide"
		# À force de virages, les arrondis déforment légèrement l’orientation du kart.
		pouvoirs.kart(1).basis = Basis.from_scale(Vector3.ONE * (1.0 - appareil * 0.001))
		for bouton in [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER]:
			_bouton(appareil, bouton, true)
		Input.flush_buffered_events()
		for tick in 2:
			await physics_frame
		if commandes.gaz != 1.0 or not commandes.derapage:
			erreurs.append("Manette %d : gaz=%s, dérapage=%s" %
				[appareil, commandes.gaz, commandes.derapage])
		var nouvelles := 0
		for salve in combat.salves:
			if salve not in salves_avant:
				nouvelles += 1
		if nouvelles != 1 or not combat.etats[1].arme.is_empty():
			erreurs.append("Manette %d : LB doit lancer une seule salve et consommer l’objet" % appareil)
		for bouton in [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER]:
			_bouton(appareil, bouton, false)

		var avant_jet: int = pouvoirs.numero
		pouvoirs.recharge[1] = 0
		_bouton(appareil, JOY_BUTTON_Y, true)
		# L’appui et le relâchement arrivent avant le prochain tick physique.
		_bouton(appareil, JOY_BUTTON_Y, false)
		Input.flush_buffered_events()
		for tick in 2:
			await physics_frame
		# Le nombre de flaques du jet dépend du terrain.
		var jets := 0
		for n: int in pouvoirs.effets:
			var effet: Dictionary = pouvoirs.effets[n]
			if n > avant_jet and effet.type == "flaque" and effet.pose_sol.debut_jet:
				jets += 1
		if jets != 1:
			erreurs.append("Manette %d : Y doit lancer un seul jet" % appareil)

	for action in root.get_node("Commandes").CLAVIER:
		var nom := "googoo_time" if action == "googoo_time" else "p1_" + String(action)
		if not InputMap.action_get_events(nom).any(func(e): return e is InputEventJoypadButton or e is InputEventJoypadMotion):
			erreurs.append("Aucune touche de manette pour %s" % nom)
	var retours := 0
	var quitte := [false]
	partie.quitter.connect(func(): quitte[0] = true)
	_bouton(0, JOY_BUTTON_BACK, true)
	_bouton(0, JOY_BUTTON_DPAD_DOWN, true)
	Input.flush_buffered_events()
	for tick in 2:
		await physics_frame
		retours += int(commandes.retour_appui)
	if retours != 1:
		erreurs.append("Bas de la croix n’a pas replacé le kart")
	if not Input.is_action_pressed("p1_tableau_scores"):
		erreurs.append("Back n’a pas ouvert le tableau des scores")
	_bouton(0, JOY_BUTTON_DPAD_DOWN, false)
	_bouton(0, JOY_BUTTON_START, true)
	Input.flush_buffered_events()
	await process_frame
	if quitte[0] or not partie.hud.pause_menu.visible or not partie.commandes_locales_suspendues:
		erreurs.append("Start doit ouvrir le menu et suspendre les commandes sans quitter")
	for bouton in [JOY_BUTTON_BACK, JOY_BUTTON_START]:
		_bouton(0, bouton, false)

	_bouton(0, JOY_BUTTON_START, true)
	Input.flush_buffered_events()
	await process_frame
	if quitte[0] or partie.hud.pause_menu.visible or partie.commandes_locales_suspendues:
		erreurs.append("Un deuxième appui sur Start doit reprendre la partie")
	_bouton(0, JOY_BUTTON_START, false)
	Input.flush_buffered_events()

	partie.process_mode = Node.PROCESS_MODE_DISABLED
	for lecteur in root.find_children("*", "AudioStreamPlayer", true, false) + root.find_children("*", "AudioStreamPlayer3D", true, false):
		lecteur.stop()
		lecteur.stream = null
	await create_timer(.15).timeout
	partie.queue_free()
	await create_timer(.1).timeout

	for message in erreurs:
		printerr(message)
	if erreurs.is_empty():
		print("OK : Y, A, RB et LB sur les manettes 0, 1 et 2 ; bas de la croix, Back et Start")
	quit(0 if erreurs.is_empty() else 1)


func _bouton(appareil: int, bouton: JoyButton, presse: bool) -> void:
	var evenement := InputEventJoypadButton.new()
	evenement.device = appareil
	evenement.button_index = bouton
	evenement.pressed = presse
	Input.parse_input_event(evenement)
