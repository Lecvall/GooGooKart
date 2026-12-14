## Lancer avec Xvfb, avec un serveur local et un second client GooGoo.
extends SceneTree

const PILOTES := preload("res://karts/pilotes.gd")

var interface: Control
var dossier := ProjectSettings.globalize_path("res://../captures/menus/style2/apres/")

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
	# La navigation doit rester déterministe quel que soit le contenu de l’annuaire public.
	interface.requete.request_completed.disconnect(interface._statut_recu)
	interface.serveur.adresse = "127.0.0.1"
	interface.liste_connue = [interface.serveur, {"nom":"Salon de démonstration",
		"adresse":"127.0.0.1", "mot_de_passe":true, "etat":"attente", "joueurs":0, "max":2}]
	await _capturer("01-accueil")
	var debut := Time.get_ticks_usec()
	for image in 120:
		await process_frame
	print("Menu (120 images) : %.2f ms/image, %d appels de dessin." % [
		(Time.get_ticks_usec() - debut) / 120000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	await _appuyer(JOY_BUTTON_A)
	assert(interface.ecran == "liste" and root.gui_get_focus_owner() == interface.lignes.get_child(0))
	await create_timer(2.0).timeout
	await _capturer("02-serveurs")
	await _appuyer(JOY_BUTTON_X)
	assert(interface.ecran == "creation" and root.gui_get_focus_owner() is LineEdit)
	await _capturer("03-creer")
	var champ := root.gui_get_focus_owner() as LineEdit
	champ.text = "Chez GooGoo"
	champ.text_changed.emit(champ.text)
	await _appuyer(JOY_BUTTON_DPAD_DOWN)
	await _appuyer(JOY_BUTTON_DPAD_DOWN)
	await _appuyer(JOY_BUTTON_A)
	assert(interface.ecran == "arenes")
	await _capturer("07-arenes")
	await _appuyer(JOY_BUTTON_B)
	assert(interface.ecran == "creation" and interface.nom_serveur == "Chez GooGoo")
	await _appuyer(JOY_BUTTON_B)
	assert(interface.ecran == "liste" and root.gui_get_focus_owner() == interface.lignes.get_child(0))
	await _appuyer(JOY_BUTTON_DPAD_DOWN)
	await _appuyer(JOY_BUTTON_A)
	assert(interface.modal and root.gui_get_focus_owner().secret)
	await _capturer("04-mot-de-passe")
	await _appuyer(JOY_BUTTON_B)
	assert(interface.modal == null and root.gui_get_focus_owner() != null)
	interface.pilote = 0
	await _appuyer(JOY_BUTTON_B)
	await _appuyer(JOY_BUTTON_A)
	await _appuyer(JOY_BUTTON_A)
	assert(interface.ecran == "pilotes")
	await _capturer("08-pilote-googoo")
	debut = Time.get_ticks_usec()
	for image in 120:
		await process_frame
	print("Pilotes (120 images) : %.2f ms/image" % ((Time.get_ticks_usec() - debut) / 120000.0))
	await _appuyer(JOY_BUTTON_DPAD_RIGHT)
	await _capturer("09-pilote-aleatoire")
	await _appuyer(JOY_BUTTON_DPAD_RIGHT)
	await _capturer("10-pilote-hmigo")
	await _appuyer(JOY_BUTTON_B)
	assert(interface.ecran == "liste")
	await _appuyer(JOY_BUTTON_A)
	await _appuyer(JOY_BUTTON_DPAD_RIGHT)
	await _appuyer(JOY_BUTTON_A)
	await create_timer(2).timeout
	assert(scene.pilote == 1 and not is_instance_valid(interface) and scene.chargement == null)
	for i in PILOTES.FICHES.size():
		assert(not ResourceLoader.has_cached(PILOTES.portrait(i)))
	for chemin in ["res://ui/theme/grille_depart.tres", "res://ui/vitrine/route.webp",
			"res://ui/vitrine/arenes/palais.webp"]:
		assert(not ResourceLoader.has_cached(chemin))
	var karts := scene.get_node("Partie/Karts")
	assert(karts.get_child_count() == 2)
	var premier := karts.get_child(0) as Kart
	var second := karts.get_child(1) as Kart
	assert(premier.skin.nom != second.skin.nom and premier.couleur != second.couleur)
	# Cadrer les deux modèles répliqués sur ce client pour la photo.
	var local := premier if premier.is_multiplayer_authority() else second
	var distant := second if local == premier else premier
	local.global_position = distant.global_position + Vector3(2, 0, 0)
	await create_timer(0.5).timeout
	var appareil := Camera3D.new()
	scene.add_child(appareil)
	var centre := (premier.position + second.position) / 2 + Vector3.UP * 0.6
	var distance := premier.position.distance_to(second.position)
	appareil.position = centre + Vector3(0.3, 0.6, -1).normalized() * maxf(4, distance)
	appareil.look_at(centre)
	appareil.current = true
	await _capturer("10-pilotes-en-partie")
	print("Navigation manette et réplication des pilotes vérifiées.")
	quit()
