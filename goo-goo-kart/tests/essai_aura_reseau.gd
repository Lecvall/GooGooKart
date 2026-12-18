extends SceneTree
## Serveur et deux vrais clients WebSocket, mondes et SceneMultiplayer séparés.
const AUTH := preload("res://reseau/authentification.gd")
var vues: Array[SubViewport] = []
var apis: Array[SceneMultiplayer] = []
var erreurs := 0
var echeance := 0

func _initialize() -> void:
	executer.call_deferred()

func creer(nom: String, serveur: bool) -> Node:
	var vue := SubViewport.new()
	vue.name = nom
	vue.own_world_3d = true
	root.add_child(vue)
	vues.append(vue)
	var api := SceneMultiplayer.new()
	set_multiplayer(api, vue.get_path())
	apis.append(api)
	var accueil := Node.new()
	accueil.name = "Accueil"
	vue.add_child(accueil)
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = serveur
	accueil.add_child(partie)
	return partie

func attendre(condition: Callable, etiquette: String) -> bool:
	var limite := Time.get_ticks_msec() + 8000
	while not condition.call():
		if Time.get_ticks_msec() > limite:
			printerr("AURA RÉSEAU : délai " + etiquette)
			erreurs += 1
			return false
		await process_frame
	return true

func verifier(ok: bool, texte: String) -> void:
	if not ok:
		printerr("AURA RÉSEAU : " + texte)
		erreurs += 1

func executer() -> void:
	await scenario()
	Input.action_release("p1_accelerer")
	Input.action_release("p1_deraper")
	Input.action_release("p1_droite")
	# Fermer les clients l'un après l'autre, pendant que le serveur répond encore.
	for i in range(apis.size() - 1, 0, -1):
		var api := apis[i]
		api.multiplayer_peer.close()
		api.auth_callback = Callable()
		await create_timer(0.1).timeout
	apis[0].multiplayer_peer.close()
	apis[0].auth_callback = Callable()
	for vue in vues:
		vue.queue_free()
	await process_frame
	for api in apis:
		api.multiplayer_peer = OfflineMultiplayerPeer.new()
	apis.clear()
	vues.clear()
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(0.3).timeout
	print("AURA RÉSEAU : %d erreur(s)" % erreurs)
	quit(int(erreurs > 0))

func scenario() -> void:
	var serveur = creer("ServeurAura", true)
	serveur.set_physics_process(false)
	var ecoute := WebSocketMultiplayerPeer.new()
	var port := int(OS.get_environment("GOOGOO_PORT")) if OS.has_environment("GOOGOO_PORT") else 21984
	verifier(ecoute.create_server(port, "127.0.0.1") == OK, "écoute WebSocket")
	AUTH.configurer_serveur(apis[0])
	apis[0].multiplayer_peer = ecoute
	serveur.charger_course("res://modes/course/voie_lardon/voie_lardon.tscn", 300, true, false)
	# Éviter les accès annuaire : ce test examine uniquement les décisions réseau de gameplay.
	serveur.course.speedrun = false
	var clients: Array[Node] = []
	for i in 2:
		var client := creer("ClientAura%d" % i, false)
		clients.append(client)
		var api := apis[-1]
		AUTH.configurer_client(api, "", func(motif): verifier(false, motif))
		api.connected_to_server.connect(func(): client.inscrire.rpc_id(1, "Aura%d" % i, i))
		var connexion := WebSocketMultiplayerPeer.new()
		verifier(connexion.create_client("ws://127.0.0.1:%d" % port) == OK, "connexion client")
		api.multiplayer_peer = connexion
		if not await attendre(func(): return serveur.places.size() == i+1, "inscription client"):
			return
	var id := apis[1].get_unique_id()
	var chemin := "Karts/" + str(id)
	if not await attendre(func(): return clients[1].has_node(chemin) and clients[0].has_node(chemin), "spawn commun"):
		return
	if not await attendre(func(): return clients.all(func(c): return c.course.aura_circuits.termine), "placement clients"):
		return
	var rampes: Array = serveur.course.aura_circuits.rampes
	for client in clients:
		verifier(client.course.aura_circuits.rampes.map(func(r): return r.distance) == rampes.map(func(r): return r.distance), "placements identiques serveur/client")
	serveur.course.balade_s = 0
	serveur.course.commencer()
	serveur._changer_phase("en_cours", 0)
	serveur.course.publier()
	var rampe: Node3D = rampes[0]
	serveur.get_node("Combat").teleporter.rpc(id, rampe.global_transform.translated_local(Vector3(0, 0.08, 14)))
	var local: Kart = clients[0].get_node(chemin)
	var distant: Kart = clients[1].get_node(chemin)
	var autorite: Kart = serveur.get_node(chemin)
	# L'observateur reste à sa place et ne partage pas les commandes physiques du pilote.
	var observateur: Kart = clients[1].get_node("Karts/" + str(apis[2].get_unique_id()))
	observateur.commandes = null
	if not await attendre(func(): return not local.course_bloquee and local.position.distance_to(autorite.position) < 1.0, "départ du pilote"):
		return
	Input.action_press("p1_accelerer")
	var vu_figure := false
	var vu_distant := false
	var appui := false
	var synchro := local.get_node("Synchronisation")
	var correction_precedente: Vector3 = synchro.translation_appliquee
	var correction_max := 0.0
	var limite := Time.get_ticks_msec() + 7000
	while Time.get_ticks_msec() < limite:
		await physics_frame
		if local.aura.en_vol and not appui:
			Input.action_press("p1_deraper")
			appui = true
		# Laisser le pilote viser l'anneau avant de braquer pour la réception.
		if local.aura.en_vol and local.aura.anneau:
			Input.action_press("p1_droite")
		vu_figure = vu_figure or local.aura.figure
		vu_distant = vu_distant or distant.aura.figure
		correction_max = maxf(correction_max, correction_precedente.distance_to(synchro.translation_appliquee))
		correction_precedente = synchro.translation_appliquee
		if autorite.aura.points == 20 and local.derape and distant.derape:
			break
	verifier(autorite.sens_derapage == 1 and local.sens_derapage == 1 and distant.sens_derapage == 1,
			"maintien en vol : drift à droite prédit, simulé et répliqué à la réception")
	verifier(correction_max > 0.0 and correction_max <= 15.0 / Engine.physics_ticks_per_second + 0.001,
			"correction de position lissée pendant le saut et la réception (%.3f m/pas)" % correction_max)
	Input.action_release("p1_accelerer")
	Input.action_release("p1_deraper")
	Input.action_release("p1_droite")
	verifier(autorite.aura.points == 20 and vu_figure and vu_distant, "figure décidée sur le serveur et visible chez les deux clients")
	if not await attendre(func(): return local.aura.points == 20 and distant.aura.points == 20, "récompense répliquée"):
		return
	verifier(autorite.turbo_actif(), "turbo serveur à la réception")
	# Le serveur accepte le klaxon du pilote après la figure.
	var klaxons: Dictionary = serveur.get_node("Klaxon")._prochain
	clients[0].get_node("Klaxon").demander.rpc_id(1)
	if not await attendre(func(): return klaxons.has(id), "klaxon du pilote accepté"):
		return
	var prochain: int = klaxons[id]
	clients[1].get_node("Klaxon").demander.rpc_id(1)
	if not await attendre(func(): return klaxons.has(apis[2].get_unique_id()), "klaxon de l'observateur accepté"):
		return
	verifier(klaxons[id] == prochain, "le klaxon de l'observateur porte son propre identifiant")
	verifier(autorite.aura.points == 20 and local.aura.points == 20 and distant.aura.points == 20, "klaxon sans gain après la figure sur les trois pairs")
	verifier(autorite.aura.instantane().size() == 7, "instantané sans donnée de klaxon")
	# Une modification locale des points ne remonte jamais à l'autorité.
	local.aura.points = 100
	await create_timer(0.15).timeout
	verifier(autorite.aura.points == 20 and local.aura.points == 20, "points locaux forgés corrigés par le serveur")
	serveur.course.commencer()
	if not await attendre(func(): return local.aura.points == 0 and distant.aura.points == 0, "reset répliqué"):
		return
	verifier(not local.aura.en_vol and not distant.aura.en_vol, "figure annulée après reset")
	print("AURA RÉSEAU : figure +20, drift à la réception, correction max %.3f m/pas, klaxon sans aura, remise à zéro" % correction_max)
