extends SceneTree
## Vraies connexions WebSocket, sans lancer un deuxième moteur/import.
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

func connecter(port: int, pseudo: String) -> Node:
	var peer := WebSocketMultiplayerPeer.new()
	assert(peer.create_client("ws://127.0.0.1:%d" % port) == OK)
	var client := creer(peer, false)
	await client.multiplayer.connected_to_server
	client.inscrire.rpc_id(1, pseudo, 2, "", true)
	while not client.has_node("Karts/" + str(client.multiplayer.get_unique_id())):
		await process_frame
	return client

func appui(client: Node, code: Key) -> void:
	for presse in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.pressed = presse
		client.get_viewport().push_input(ev, true)

func attendre_grille(serveur: Node, client: Node, manche: int) -> void:
	while serveur.get_node("Combat").manche < manche or client.phase != "depart":
		await process_frame
	for i in 3:
		await process_frame
	assert(serveur.phase == "depart" and client.phase == "depart")
	assert(client.course.chrono == 0 and client.course.bilan.is_empty() and client.resultat.is_empty())
	assert(not client.hud.pause_menu.visible and not client.commandes_locales_suspendues)
	assert(serveur.course.pilotes.values()[0].temps == 0 and serveur.course.pilotes.values()[0].tour == 1)

func essayer() -> void:
	create_timer(30).timeout.connect(func(): quit(2))
	var port := int(OS.get_environment("GGK_PORT_TEST"))
	var peer := WebSocketMultiplayerPeer.new()
	assert(peer.create_server(port, "127.0.0.1") == OK)
	var serveur := creer(peer, true)
	var client := await connecter(port, "Relance réseau")
	var id: int = client.multiplayer.get_unique_id()
	while client.course == null:
		await process_frame
	for partie in parties:
		for kart in partie.get_node("Karts").get_children():
			kart.set_physics_process(false)
	serveur._commencer()
	var manche: int = serveur.get_node("Combat").manche
	await attendre_grille(serveur, client, manche)
	for i in 4:
		appui(client, KEY_R)
		manche += 1
		await attendre_grille(serveur, client, manche)
	# La pause d'un client réseau ne suspend pas l'autorité serveur.
	appui(client, KEY_ESCAPE)
	assert(client.hud.pause_menu.visible and not paused)
	var bouton: Button
	for b in client.hud.pause_menu.liste.get_children():
		if b is Button and b.text == "Recommencer la course":
			bouton = b
	assert(bouton != null)
	bouton.pressed.emit()
	manche += 1
	await attendre_grille(serveur, client, manche)
	serveur.fin_ms = 0
	serveur.course.avancer()
	const EssaiCourse := preload("res://tests/essai_speedrun.gd")
	EssaiCourse._rouler(serveur.course, id)
	serveur.course.avancer()
	while client.phase != "scores":
		await process_frame
	appui(client, KEY_R)
	manche += 1
	await attendre_grille(serveur, client, manche)
	await create_timer(.5).timeout
	assert(client.course.bilan.is_empty(), "Le résultat HTTP de l'ancienne tentative doit être écarté")
	# Un second humain interdit la relance de toute la session, y compris via RPC direct.
	var autre := await connecter(port, "Autre pilote")
	while not client.has_node("Karts/" + str(autre.multiplayer.get_unique_id())):
		await process_frame
	assert(not client.course.peut_recommencer())
	var croix := InputEventJoypadButton.new()
	croix.button_index = JOY_BUTTON_DPAD_LEFT
	croix.pressed = true
	client.get_viewport().push_input(croix, true)
	await create_timer(.5).timeout
	croix.pressed = false
	client.get_viewport().push_input(croix, true)
	client.course.demander_recommencer.rpc_id(1)
	for i in 10:
		await process_frame
	assert(serveur.get_node("Combat").manche == manche)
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
	print("Redémarrage réseau : R, menu, répétitions, arrivée et refus multijoueur OK")
	quit()
