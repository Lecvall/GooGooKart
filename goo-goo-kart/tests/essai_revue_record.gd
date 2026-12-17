extends SceneTree
## Revue d'un record humain depuis Classements : vrai menu, vrai annuaire local.
## Lancé par outils/essai_revue_record.py, qui enregistre la course de Camille
## à 1000 cc (et la même trace à 300 cc) dans une base jetable. GGK_API : adresse de l'annuaire.
var erreurs := 0
var controles := 0
var dossier := OS.get_environment("GGK_UI_CAPTURES")

func _initialize() -> void:
	create_timer(400, true, false, true).timeout.connect(func():
		printerr("ÉCHEC : délai dépassé")
		quit(2))
	essayer.call_deferred()

func verifier(ok: bool, detail: String) -> void:
	controles += 1
	if not ok:
		erreurs += 1
		printerr("ÉCHEC : ", detail)

func photo(nom: String) -> void:
	if dossier.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	verifier(root.get_texture().get_image().save_png(dossier.path_join(nom + ".png")) == OK, "Capture " + nom)

func accueil() -> Node:
	return root.get_node_or_null("Accueil")

func lignes_record(interface: Control) -> Array:
	return interface.page.find_children("*", "Button", true, false).filter(func(b: Button): return b.tooltip_text == "Revoir la course de Camille")

func ouvrir(interface: Control, piste: String, cc: int) -> Array:
	interface.piste_id = piste
	interface.cylindree = cc
	interface.classements()
	var limite := Time.get_ticks_msec() + 15000
	while lignes_record(interface).is_empty() and Time.get_ticks_msec() < limite:
		await process_frame
	return lignes_record(interface)

func essayer() -> void:
	var piste := "googoo"
	root.get_node("Compte").url_api = OS.get_environment("GGK_API")
	change_scene_to_file("res://ui/menu.tscn")
	while not accueil() or not accueil().interface:
		await process_frame
	var interface: Control = accueil().interface
	if not interface.vitrine.chaude:
		await interface.vitrine.prete
	var lignes := await ouvrir(interface, piste, 1000)
	verifier(lignes.size() == 1, "Une ligne humaine cliquable (%d)" % lignes.size())
	var bots: Array = interface.page.find_children("*", "Button", true, false).filter(func(b: Button): return b.tooltip_text == "Revoir la course des bots")
	verifier(bots.size() == 4, "Les quatre bots restent cliquables")
	var rangs: Array = interface.page.find_children("*", "Label", true, false).filter(func(l: Label): return l.text == "▶ 1")
	verifier(rangs.size() == 1, "Rang du record précédé de ▶")
	await create_timer(1.0).timeout
	await photo("classement-record")
	if lignes.is_empty():
		quit(1)
		return
	(lignes[0] as Button).pressed.emit()
	(lignes[0] as Button).pressed.emit()
	var partie := await _partie_en_cours()
	var parties := accueil().get_children().filter(func(n): return n.get_script() and n.get_script().resource_path == "res://partie/partie.gd")
	verifier(parties.size() == 1, "Un double clic ne crée qu'une revue (%d)" % parties.size())
	verifier(partie.revue == piste and partie.revue_trace.get("pseudo") == "Camille" and partie.course.cylindree == 1000, "Revue du record à 1000 cc")
	verifier(root.get_node("Reseau").pseudo != "Camille", "Le pseudo du joueur n'est pas remplacé")
	var local: Kart = partie.get_node("Karts/1")
	await RenderingServer.frame_pre_draw
	verifier(local.get_node("KartRig").is_visible_in_tree(), "Kart du record visible")
	verifier(local.rejoue and not local.is_physics_processing(), "Kart du record posé par sa trace")
	var camera := root.get_viewport().get_camera_3d() as KartCamera
	var bandeau: Control = partie.hud.find_children("*", "Control", true, false).filter(func(n): return n.get_script() and n.get_script().resource_path == "res://ui/hud/revue.gd")[0]
	await process_frame
	verifier(camera and camera.cible == local, "Caméra sur le record")
	verifier(bandeau.suivi == "humain" and bandeau.nom_suivi.text == "Camille", "Bandeau sur Camille")
	await create_timer(4.0).timeout
	await photo("revue-record")
	var depart := local.global_position
	await create_timer(1.0).timeout
	verifier(local.global_position.distance_to(depart) > 5.0, "Le record roule")
	verifier(bandeau.commandes.kart == local and local.commandes.gaz > 0.0, "Commandes du record affichées")
	bandeau.changer(-1)
	verifier(bandeau.suivi == "diamant" and local.get_node("Pseudo").visible, "Du record au Bot diamant, pseudo du record visible")
	bandeau.changer(1)
	verifier(bandeau.suivi == "humain" and camera.cible == local, "Retour sur le record")
	# Fin de course en accéléré.
	for i in 4:
		bandeau.accelerer(1)
	var limite := Time.get_ticks_msec() + 180000
	while not bandeau.termine and Time.get_ticks_msec() < limite:
		await process_frame
	verifier(bandeau.termine, "Record et bots arrivent")
	var attendu := int(OS.get_environment("GGK_TEMPS"))
	verifier(bandeau._total("humain") == attendu, "Temps officiel affiché (%d / %d)" % [bandeau._total("humain"), attendu])
	verifier(partie.phase == "en_cours", "Pas de tableau final après l'arrivée du record")
	await photo("revue-record-bilan")
	bandeau.bouton_revoir.pressed.emit()
	await process_frame
	var nouvelle := await _partie_en_cours()
	verifier(nouvelle != partie and nouvelle.revue_trace.get("pseudo") == "Camille" and nouvelle.revue_medaille == "humain", "Revoir garde le record")
	nouvelle.hud.quitter.emit()
	while not accueil().interface:
		await process_frame
	interface = accueil().interface
	await create_timer(1.0).timeout
	verifier(interface.ecran == "classements" and interface.piste_id == piste and interface.cylindree == 1000, "Retour aux classements 1000 cc")
	verifier(Engine.physics_ticks_per_second == 60 and Engine.time_scale == 1.0, "Vitesse normale rétablie")

	# 300 cc : tableau sans repères, ligne cliquable aussi.
	lignes = await ouvrir(interface, piste, 300)
	verifier(lignes.size() == 1, "Ligne humaine cliquable à 300 cc")
	await create_timer(1.0).timeout
	await photo("classement-record-300")
	if not lignes.is_empty():
		(lignes[0] as Button).pressed.emit()
		partie = await _partie_en_cours()
		verifier(partie.course.cylindree == 300 and partie.revue_trace.cylindree == 300, "Revue à 300 cc")
		partie.hud.quitter.emit()
		while not accueil().interface:
			await process_frame
		await create_timer(0.5).timeout
		verifier(accueil().interface.cylindree == 300, "Retour aux classements 300 cc")
	# Record sans trace (Lou) : aucune ligne cliquable.
	interface = accueil().interface
	interface.piste_id = "hmigo"
	interface.cylindree = 1000
	interface.classements()
	await create_timer(1.5).timeout
	var lou: Array = interface.page.find_children("*", "Button", true, false).filter(func(b: Button): return b.tooltip_text.begins_with("Revoir la course de") and b.tooltip_text != "Revoir la course des bots")
	verifier(lou.is_empty(), "Record sans trace non cliquable")
	print("REVUE RECORD %s : %d contrôles, %d erreurs" % ["OK" if not erreurs else "ÉCHEC", controles, erreurs])
	quit(0 if not erreurs else 1)

func _partie_en_cours() -> Node:
	var partie: Node
	while true:
		partie = accueil().partie
		if partie and is_instance_valid(partie) and partie.is_inside_tree() and partie.course and partie.phase == "en_cours" and partie.hud:
			return partie
		await process_frame
	return partie
