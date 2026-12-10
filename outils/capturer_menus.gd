## Lancer avec Xvfb et -- --demo-menus pour parcourir les quatre écrans.
extends SceneTree

var interface: Control
var dossier := ProjectSettings.globalize_path("res://../captures/menus/")

func _initialize() -> void:
	_parcourir.call_deferred()

func _appuyer(code: JoyButton) -> void:
	for enfonce in [true, false]:
		var evenement := InputEventJoypadButton.new()
		evenement.button_index = code
		evenement.pressed = enfonce
		root.push_input(evenement, true)
		await process_frame
		await process_frame

func _capturer(nom: String) -> void:
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	var erreur := root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))
	assert(erreur == OK)

func _parcourir() -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	var scene := load("res://ui/menu.tscn").instantiate() as Node
	root.add_child(scene)
	interface = scene.interface
	await _capturer("01-accueil")
	var debut := Time.get_ticks_usec()
	for image in 120:
		await process_frame
	print("Menu (120 images) : %.2f ms/image, %d appels de dessin." % [
		(Time.get_ticks_usec() - debut) / 120000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	await _appuyer(JOY_BUTTON_A)
	assert(interface.ecran == "liste" and root.gui_get_focus_owner() == interface.ligne)
	await create_timer(2.0).timeout
	await _capturer("02-serveurs")
	await _appuyer(JOY_BUTTON_X)
	assert(interface.ecran == "creation" and root.gui_get_focus_owner() is LineEdit)
	await _capturer("03-creer")
	await _appuyer(JOY_BUTTON_B)
	assert(interface.ecran == "liste" and root.gui_get_focus_owner() == interface.ligne)
	await _appuyer(JOY_BUTTON_DPAD_DOWN)
	await _appuyer(JOY_BUTTON_DPAD_DOWN)
	await _appuyer(JOY_BUTTON_A)
	assert(interface.modal and root.gui_get_focus_owner().secret)
	await _capturer("04-mot-de-passe")
	await _appuyer(JOY_BUTTON_B)
	assert(interface.modal == null and root.gui_get_focus_owner() != null)
	print("Navigation manette vérifiée.")
	quit()
