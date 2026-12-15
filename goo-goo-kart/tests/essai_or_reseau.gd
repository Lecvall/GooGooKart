extends SceneTree
## Serveur et deux clients WebSocket indépendants dans un seul processus.
## Le premier pseudo a terminé les quatre défis de tests/essai_or.gd.
var parties: Array[Node] = []

func _initialize() -> void:
	essayer.call_deferred()

func creer(peer: MultiplayerPeer, serveur: bool) -> Node:
	var vue := SubViewport.new()
	vue.own_world_3d = true
	root.add_child(vue)
	var reseau := SceneMultiplayer.new()
	set_multiplayer(reseau, vue.get_path())
	reseau.multiplayer_peer = peer
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = serveur
	vue.add_child(partie)
	partie.set_physics_process(false)
	parties.append(partie)
	return partie

func essayer() -> void:
	create_timer(25.0).timeout.connect(func(): quit(2))
	var port := int(OS.get_environment("GGK_PORT_TEST"))
	var peer := WebSocketMultiplayerPeer.new()
	assert(peer.create_server(port, "127.0.0.1") == OK)
	var serveur := creer(peer, true)
	var ids := []
	for pseudo in ["Camille", "Inconnu"]:
		var connexion := WebSocketMultiplayerPeer.new()
		assert(connexion.create_client("ws://127.0.0.1:%d" % port) == OK)
		var client := creer(connexion, false)
		await client.multiplayer.connected_to_server
		var id := client.multiplayer.get_unique_id()
		ids.append(id)
		client.inscrire.rpc_id(1, pseudo, 0, "", true, OS.get_environment("GGK_TICKET") if pseudo == "Camille" else "")
		while not client.has_node("Karts/" + str(id)):
			await process_frame
	for client in parties.slice(1):
		while not client.has_node("Karts/" + str(ids[1])):
			await process_frame
		assert(client.get_node("Karts/-1").fantome)
		for id in ids:
			var kart: Kart = client.get_node("Karts/" + str(id))
			assert(not kart.fantome and kart.get_node("KartRig").dore == (id == ids[0]))
	serveur._commencer()
	serveur.fin_ms = 0
	serveur.course.avancer()
	const Essai := preload("res://tests/essai_speedrun.gd")
	for id in [ids[0], -1, ids[1]]:
		Essai._rouler(serveur.course, id, 11 if id == -1 else 12)
	serveur.course.avancer()
	assert(serveur.phase == "scores" and serveur.resultat.lignes[0].bot_or)
	for client in parties.slice(1):
		while client.phase != "scores":
			await process_frame
		assert(client.resultat.lignes == serveur.resultat.lignes)
	print("Accès or et chronos identiques sur les deux clients")
	for partie in parties:
		var reseau: MultiplayerAPI = partie.multiplayer
		var vue: Node = partie.get_parent()
		partie.free()
		reseau.multiplayer_peer.close()
		set_multiplayer(null, vue.get_path())
		vue.queue_free()
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(2.5).timeout
	quit()
