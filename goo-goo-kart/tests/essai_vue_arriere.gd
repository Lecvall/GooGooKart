extends SceneTree


func _initialize() -> void:
	_essayer.call_deferred()


func _essayer() -> void:
	var partie := (load("res://partie/partie.tscn") as PackedScene).instantiate()
	root.add_child(partie)
	if not partie._inscrire_kart(1, "Pilote", 0):
		printerr("Impossible d’inscrire le kart local")
		quit(1)
		return
	var camera := root.get_camera_3d() as KartCamera
	var kart := camera.cible
	var touche := InputEventKey.new()
	touche.physical_keycode = KEY_C
	var stick := InputEventJoypadButton.new()
	stick.device = 1
	stick.button_index = JOY_BUTTON_RIGHT_STICK
	var erreurs: Array[String] = []
	for entree in [touche, stick]:
		for appui in [true, false]:
			await _envoyer(entree, appui)
			if _camera_devant(camera, kart) != appui:
				erreurs.append("Vue arrière incorrecte après l’entrée %s (appui : %s)" % [entree, appui])
			if Input.is_action_pressed("p1_retour") or Input.is_action_pressed("p1_venerarbre"):
				erreurs.append("La vue arrière déclenche aussi une autre action")
	stick.button_index = JOY_BUTTON_DPAD_DOWN
	await _envoyer(stick, true)
	if not Input.is_action_pressed("p1_retour") or _camera_devant(camera, kart):
		erreurs.append("Le bas de la croix doit servir au replacement")
	await _envoyer(stick, false)
	stick.button_index = JOY_BUTTON_RIGHT_STICK

	for solo in [true, false]:
		partie.solo = solo
		partie.basculer_pause(true)
		await _envoyer(stick, true)
		if _camera_devant(camera, kart):
			erreurs.append("Vue arrière activée pendant le menu (solo : %s)" % solo)
		await _envoyer(stick, false)
		partie.basculer_pause(false)

	var autre_camera := Camera3D.new()
	partie.add_child(autre_camera)
	autre_camera.make_current()
	await _envoyer(stick, true)
	if root.get_camera_3d() != autre_camera or _camera_devant(camera, kart):
		erreurs.append("La vue arrière a affecté une autre caméra")
	camera.make_current()
	await _envoyer(stick, false)

	partie.queue_free()
	await process_frame
	for erreur in erreurs:
		printerr(erreur)
	if erreurs.is_empty():
		print("OK : vue arrière maintenue sur C et R3, pause solo, menu réseau et autre caméra")
	quit(0 if erreurs.is_empty() else 1)


func _envoyer(entree: InputEvent, appui: bool) -> void:
	entree.pressed = appui
	Input.parse_input_event(entree)
	Input.flush_buffered_events()
	await process_frame
	await process_frame


func _camera_devant(camera: KartCamera, kart: Kart) -> bool:
	var avant := -kart.global_basis.z
	avant.y = 0.0
	return (camera.global_position - kart.global_position).dot(avant) > 0.0
