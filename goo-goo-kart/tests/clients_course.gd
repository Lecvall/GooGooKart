## Un seul processus pour plusieurs clients WebSocket indépendants.
## Lancer avec outils/essai_depart_course.py.
extends SceneTree

var parties: Array[Node] = []
var karts: Array[Kart] = []


func _initialize() -> void:
	demarrer.call_deferred()


func rejoindre() -> void:
	var numero := parties.size() + 1
	var vue := SubViewport.new()
	vue.name = "Client%d" % numero
	vue.own_world_3d = true
	root.add_child(vue)
	var reseau := SceneMultiplayer.new()
	set_multiplayer(reseau, vue.get_path())
	var accueil := Node.new()
	accueil.name = "Accueil"
	vue.add_child(accueil)
	var partie = load("res://partie/partie.tscn").instantiate()
	accueil.add_child(partie)
	parties.append(partie)
	var connexion := WebSocketMultiplayerPeer.new()
	var config := root.get_node("Reseau")
	config.AUTH.configurer_client(reseau, "", func(motif): push_error(motif))
	reseau.connected_to_server.connect(func(): partie.inscrire.rpc_id(1, "J%d" % numero, numero - 1))
	var erreur := connexion.create_client("ws://127.0.0.1:%d" % config.port)
	assert(erreur == OK)
	reseau.multiplayer_peer = connexion
	await reseau.connected_to_server
	var chemin := "Karts/" + str(reseau.get_unique_id())
	while not partie.has_node(chemin):
		await process_frame
	karts.append(partie.get_node(chemin))
	if OS.get_cmdline_user_args().size() > 2:
		var cc := int(OS.get_cmdline_user_args()[2])
		var classes := preload("res://modes/course/cylindree.gd")
		assert(partie.course.cylindree == cc and partie.course.facteur == classes.FACTEURS[cc])
		assert(is_equal_approx(karts[-1].stats.vitesse_max, 14.0 * classes.FACTEURS[cc]))
	print("Inscription J%d en %s" % [numero, partie.phase])


func attendre_phase(phase: String) -> void:
	while not parties.all(func(p): return p.phase == phase):
		await process_frame


func demarrer() -> void:
	create_timer(25.0).timeout.connect(func(): quit(2))
	var args := OS.get_cmdline_user_args()
	var total := int(args[0])
	var en_balade := int(args[1])
	for i in en_balade:
		await rejoindre()
	if en_balade:
		await attendre_phase("balade")
		for partie in parties:
			partie.course.basculer_pret.rpc_id(1)
		await attendre_phase("depart")
	for i in range(en_balade, total):
		if not en_balade and i == 2:
			await attendre_phase("depart")
		await rejoindre()
	await attendre_phase("depart")
	var grille: Array = karts.map(func(k): return k.position)
	await attendre_phase("en_cours")
	var depart := Engine.get_physics_frames()
	Input.action_press("p1_accelerer")
	await create_timer(1.5).timeout
	var erreur := 0
	for i in total:
		var kart := karts[i]
		var synchro = kart.get_node("Synchronisation")
		var local := kart.position.distance_to(grille[i])
		var serveur: float = synchro.cible.origin.distance_to(grille[i])
		print("J%d local %.2f m serveur %.2f m physique %s bloqué %s acquitté %d" % [
			i + 1, local, serveur, kart.is_physics_processing(), kart.course_bloquee, synchro.dernier_acquitte])
		# Une poussée par un autre kart peut déplacer le kart serveur sans commande.
		if local < 2.0 or serveur < 2.0 or synchro.dernier_acquitte <= depart:
			erreur = 1
	# Laisser le serveur annoncer chaque départ aux clients encore connectés.
	for i in total:
		var partie := parties[i]
		var chemin := "Karts/" + str(partie.multiplayer.get_unique_id())
		partie.multiplayer.multiplayer_peer.close()
		partie.multiplayer.auth_callback = Callable()
		partie.queue_free()
		if i + 1 < total:
			while parties[i + 1].has_node(chemin):
				await process_frame
	# Laisser le mixeur libérer les sons des karts.
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(0.35).timeout
	quit(erreur)
