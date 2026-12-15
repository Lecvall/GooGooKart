extends SceneTree
## Parcours de création natif et client WebSocket sur loopback.
## Lancer par outils/essai_defi_or.py. Le joueur ne termine jamais sa course.
var replacements := 0

func _initialize() -> void:
	lancer.call_deferred()

func lancer() -> void:
	seed(441)
	create_timer(95.0).timeout.connect(func(): quit(2))
	var args := OS.get_cmdline_user_args()
	if not OS.get_environment("GOOGOO_PORT_ANNUAIRE").is_valid_int():
		quit(2)
		return
	if "--client-defi" in args:
		await client()
		return
	if "--serveur" in args and (not OS.has_environment("GOOGOO_NOM") or root.get_node("Reseau").port == 9080):
		quit(2)
		return
	change_scene_to_file("res://bots/demarrage.tscn")
	while not root.has_node("Accueil/Partie"):
		await process_frame
	var partie: Node = root.get_node("Accueil/Partie")
	var course: Node = partie.course
	while partie.phase != "balade":
		await physics_frame
	if partie.solo:
		course.basculer_pret()
	while partie.phase != "depart":
		await physics_frame
	var id: int = partie.id_bot_or
	var humains: Array = partie.places.keys().filter(func(n): return n > 0)
	if humains.size() != 1 or course.defi_or != id or id >= 0:
		push_error("Défi absent ou joueur manquant")
		quit(2)
		return
	var humain: int = humains[0]
	var bot: Kart = partie.get_node("Karts/" + str(id))
	var joueur: Kart = partie.get_node("Karts/" + str(humain))
	var grille: Array = course.piste.grille
	var origine := joueur.global_position
	if (not bot.fantome or joueur.fantome or bot.velocity != Vector3.ZERO or joueur.velocity != Vector3.ZERO
			or not bot.global_position.is_equal_approx(grille[partie.places[id]].global_position)
			or not origine.is_equal_approx(grille[partie.places[humain]].global_position)):
		push_error("Grille ou karts invalides")
		quit(2)
		return
	print("Grille ", partie.places, " contact ", bot.is_on_floor())
	bot.replace.connect(func(): replacements += 1)
	var e: Dictionary = course.pilotes[id]
	var total: int = course.piste.portes.size() * course.tours
	var portes := 0
	var tick := -1
	var mouvement := 0.0
	while not e.temps:
		await physics_frame
		if partie.phase == "depart":
			continue
		tick += 1
		if partie.solo:
			gaz(tick)
		mouvement = maxf(mouvement, joueur.global_position.distance_to(origine))
		var secteur: int = total if e.temps else (e.tour - 1) * course.piste.portes.size() + e.porte
		if secteur < portes or secteur > portes + 1 or e.abandon or replacements:
			push_error("Porte manquée, abandon ou replacement")
			quit(1)
			return
		portes = secteur
	var bilan := {"piste": course.chemin.get_file().get_basename(), "solo": partie.solo, "speedrun": course.speedrun,
			"bot": partie.places[id] + 1, "joueur": partie.places[humain] + 1, "mouvement": mouvement,
			"ms": e.temps, "pas": tick, "portes": portes, "tours": course.tours, "aura": bot.aura.points,
			"trace": bot.commandes.trace.resource_path.get_file(), "passages": e.passages,
			"secours": bot.commandes.secours, "replacements": replacements}
	print("DÉFI ", JSON.stringify(bilan))
	var valide: bool = (portes == total and course.tours == course.piste.tours and course.cylindree == 1000
			and mouvement > 1 and not course.pilotes[humain].temps and not course.pilotes[humain].abandon
			and course.objets != course.speedrun and course.defi_or == id and partie.id_bot_or == id
			and absi(e.temps - roundi(tick * 1000.0 / 60)) <= 100
			and (not course.speedrun or (e.passages.size() == course.tours and e.passages[-1] == e.temps)))
	await terminer(current_scene)
	quit(0 if valide else 1)

func gaz(tick: int) -> void:
	if tick == 0:
		Input.action_press("p1_accelerer")
	elif tick == 48:
		Input.action_release("p1_accelerer")

func client() -> void:
	var accueil := Node.new()
	accueil.name = "Accueil"
	root.add_child(accueil)
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	accueil.add_child(partie)
	var reseau := root.get_node("Reseau")
	reseau.AUTH.configurer_client(root.multiplayer, "", func(motif): push_error(motif))
	if reseau.rejoindre("127.0.0.1") != OK:
		quit(2)
		return
	await root.multiplayer.connected_to_server
	var ceder := "--ceder" in OS.get_cmdline_user_args()
	partie.inscrire.rpc_id(1, "Premier" if ceder else "EssaiLocal", 1 if ceder else 0)
	while partie.phase != "balade" or not partie.has_node("Karts/" + str(root.multiplayer.get_unique_id())):
		await physics_frame
	if ceder:
		print("Premier inscrit")
		while partie.get_node("Karts").get_children().filter(func(k): return int(str(k.name)) > 0).size() < 2:
			await physics_frame
		await terminer(accueil)
		quit()
		return
	partie.course.basculer_pret.rpc_id(1)
	while partie.phase != "en_cours":
		await physics_frame
	for i in 49:
		gaz(i)
		await physics_frame
	await root.multiplayer.server_disconnected
	await terminer(accueil)
	quit()

func terminer(accueil: Node) -> void:
	# Cesser de dépiler les RPC pendant la destruction des karts synchronisés.
	multiplayer_poll = false
	accueil.queue_free()
	await process_frame
	await process_frame
	root.multiplayer.multiplayer_peer.close()
	root.multiplayer.auth_callback = Callable()
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(2.5).timeout
