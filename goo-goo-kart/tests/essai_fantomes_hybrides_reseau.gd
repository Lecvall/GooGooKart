extends "res://tests/essai_fantomes_reseau.gd"
## Les pairs sont de vrais WebSocket, la course avance au rythme normal.

func essayer() -> void:
	create_timer(25).timeout.connect(func():
		printerr("HYBRIDE RÉSEAU : délai dépassé")
		quit(2))
	RenderingServer.render_loop_enabled = false
	seed(441)
	port = int(OS.get_environment("GGK_PORT_TEST"))
	var pair := WebSocketMultiplayerPeer.new()
	assert(pair.create_server(port, "127.0.0.1") == OK)
	var serveur := creer(pair, true)
	await process_frame
	var client := await connecter("Camille", OS.get_environment("GGK_TICKET"))
	var humain: int = client.multiplayer.get_unique_id()
	var speedrun: bool = serveur.course.speedrun
	var physique: bool = serveur.course.chemin.ends_with("/googoo.tscn")
	var ids: Dictionary = serveur.ids_bots_medailles.duplicate()
	assert(serveur.effectif() == (1 if speedrun else 2) and serveur._bots().size() == (0 if speedrun else 1))
	var joueur: Kart = serveur.get_node("Karts/" + str(humain))
	assert(not joueur.trajectoire_active() and joueur.simule() and joueur.is_physics_processing())
	for id: int in serveur._bots():
		var bot: Kart = serveur.get_node("Karts/" + str(id))
		assert(not bot.fantome and not bot.trajectoire_active() and bot.simule() and bot.is_physics_processing())
	serveur._commencer(true)
	if serveur.course.chemin.ends_with("/aleatoire.tscn"):
		assert(serveur.course.defi_or == 0)
	serveur.fin_ms = 0
	serveur.set_physics_process(true)
	while serveur.phase != "en_cours":
		await physics_frame
	var initiales := {}
	for medaille: String in ids:
		initiales[medaille] = serveur.get_node("Karts/" + str(ids[medaille])).global_position
	var second: Node
	if not speedrun:
		while serveur.course.pas < 40:
			await physics_frame
		second = await connecter("Invité", "", 1)
		assert(serveur.effectif() == 2 and serveur._bots().is_empty())
	var historique := await suivre(serveur, ids, 90)
	var ecart_cible := verifier_flux(serveur, ids, historique, physique)
	var generations := {}
	var ecart_max := 0.0
	for medaille: String in ids:
		var id: int = ids[medaille]
		var source: Kart = serveur.get_node("Karts/" + str(id))
		assert(source.trajectoire_active() != physique and source.is_physics_processing() == physique)
		assert(source.collision_layer == Kart.CALQUE_FANTOME and source.collision_mask == 1)
		assert(source.global_position.distance_to(initiales[medaille]) > 2.0)
		assert(not serveur.course.ciblable(id) and not serveur.get_node("Combat").donner_arme(id))
		assert(not serveur.get_node("Pouvoirs").vulnerable(id))
		generations[medaille] = source.get_node("Synchronisation").generation
		for vue: Node in parties.slice(1):
			var distant: Kart = vue.get_node("Karts/" + str(id))
			assert(not distant.trajectoire_active() and not distant.is_physics_processing())
			assert(distant.global_position.distance_to(initiales[medaille]) > 2.0)
			var synchro: Node = distant.get_node("Synchronisation")
			assert(synchro.generation == generations[medaille] and synchro.reception > 0)
			ecart_max = maxf(ecart_max, source.global_position.distance_to(distant.global_position))
	if speedrun:
		client.recommencer_speedrun()
		while serveur.phase != "depart" or client.phase != "depart":
			await process_frame
		assert(serveur.ids_bots_medailles == ids)
		for medaille: String in ids:
			var id: int = ids[medaille]
			var attendu: Vector3 = serveur.course.piste.grille[0].global_position
			var source: Kart = serveur.get_node("Karts/" + str(id))
			var distant: Kart = client.get_node("Karts/" + str(id))
			assert(source.global_position.distance_to(attendu) < 0.01 and distant.global_position.distance_to(attendu) < 0.01)
			assert(source.get_node("Synchronisation").generation > generations[medaille])
			assert(distant.get_node("Synchronisation").generation_attendue > generations[medaille])
		serveur.fin_ms = 0
		historique = await suivre(serveur, ids, 90)
		ecart_cible = maxf(ecart_cible, verifier_flux(serveur, ids, historique, physique))
	else:
		var pas: int = serveur.course.pas
		client.course.demander_recommencer.rpc_id(1)
		await create_timer(0.25).timeout
		assert(serveur.phase == "en_cours" and serveur.course.pas > pas and is_instance_valid(second))
	print("HYBRIDE RÉSEAU OK ", JSON.stringify({"piste": serveur.course.chemin, "speedrun": speedrun,
		"physique": physique, "pairs": parties.size() - 1, "ecart_rendu_m": ecart_max, "ecart_cible_m": ecart_cible}))
	for partie: Node in parties:
		var reseau: MultiplayerAPI = partie.multiplayer
		var vue: Node = partie.get_parent()
		partie.free()
		reseau.multiplayer_peer.close()
		set_multiplayer(null, vue.get_path())
		vue.queue_free()
	parties.clear()
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(2.5).timeout
	quit()

func suivre(serveur: Node, ids: Dictionary, fin: int) -> Dictionary:
	var historique := {}
	while serveur.phase != "en_cours" or serveur.course.pas < fin:
		await physics_frame
		if serveur.phase != "en_cours":
			continue
		var poses := {}
		for medaille: String in ids:
			poses[medaille] = serveur.get_node("Karts/" + str(ids[medaille])).transform
		historique[Engine.get_physics_frames() - 1] = poses
	return historique

func verifier_flux(serveur: Node, ids: Dictionary, historique: Dictionary, physique: bool) -> float:
	var ecart := 0.0
	for vue: Node in parties.slice(1):
		assert(vue.ids_bots_medailles == ids)
		for medaille: String in ids:
			var distant: Kart = vue.get_node("Karts/" + str(ids[medaille]))
			var source: Kart = serveur.get_node("Karts/" + str(ids[medaille]))
			var synchro: Node = distant.get_node("Synchronisation")
			assert(source.trajectoire_active() != physique and distant.commandes == null and distant.fantome)
			assert(distant.get_multiplayer_authority() == 1 and distant.get_meta("bot_medaille") == medaille)
			assert(distant.couleur == Fantomes.COULEURS[medaille] and distant.collision_mask == 1)
			assert(synchro.reception > 0 and historique.has(synchro.horodatage))
			var envoyee: Transform3D = historique[synchro.horodatage][medaille]
			var recue: Transform3D = synchro.cible
			ecart = maxf(ecart, recue.origin.distance_to(envoyee.origin))
			assert(recue.is_equal_approx(envoyee), "Pose reçue au même pas physique")
	return ecart
