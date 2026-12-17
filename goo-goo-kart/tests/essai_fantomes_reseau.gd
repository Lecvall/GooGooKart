extends SceneTree
## Vrais pairs WebSocket et backend HTTP temporaire : outils/essai_fantomes_reseau.py.
const Fantomes := preload("res://partie/fantomes.gd")
const Chronos := preload("res://tests/essai_speedrun.gd")
const Comptes := preload("res://tests/compte_essai.gd")
const TOTAL := 4
var parties: Array[Node] = []
var port := 0

func _initialize() -> void:
	essayer.call_deferred()

func creer(peer: MultiplayerPeer, serveur: bool) -> Node:
	var vue := SubViewport.new()
	vue.own_world_3d = true
	root.add_child(vue)
	var reseau := SceneMultiplayer.new()
	set_multiplayer(reseau, vue.get_path())
	reseau.multiplayer_peer = peer
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = serveur
	vue.add_child(partie)
	partie.set_physics_process(false)
	parties.append(partie)
	return partie

func connecter(pseudo: String, ticket := "", pilote := 0) -> Node:
	var peer := WebSocketMultiplayerPeer.new()
	assert(peer.create_client("ws://127.0.0.1:%d" % port) == OK)
	var client := creer(peer, false)
	await client.multiplayer.connected_to_server
	var id := client.multiplayer.get_unique_id()
	client.inscrire.rpc_id(1, pseudo, pilote, OS.get_environment("GGK_SECRET_TEST"), true, ticket)
	while not client.has_node("Karts/" + str(id)) or client.ids_bots_medailles.size() < TOTAL:
		await process_frame
	return client

func verifier_pairs(serveur: Node) -> void:
	for partie in parties:
		assert(partie.ids_bots_medailles == serveur.ids_bots_medailles)
		var hauteurs := []
		for medaille: String in Fantomes.MEDAILLES:
			var id: int = partie.ids_bots_medailles[medaille]
			var kart: Kart = partie.get_node("Karts/" + str(id))
			assert(id < 0 and partie.est_fantome(id) and kart.fantome)
			assert(kart.get_meta("bot_medaille") == medaille)
			assert(kart.get_node("Pseudo").text == "Bot " + medaille)
			assert(kart.couleur == Fantomes.COULEURS[medaille] and kart.collision_mask == 1)
			assert(kart.get_multiplayer_authority() == 1)
			hauteurs.append(kart.get_node("Pseudo").position.y)
			if partie.serveur:
				assert(serveur.places[id] == 0)
				assert(kart.commandes != null)
				if medaille == "diamant":
					assert(kart.commandes.get_script() == preload("res://bots/diamant.gd"))
				elif medaille != "or" or serveur.course.cylindree != 1000:
					assert(kart.commandes.medaille == medaille)
			else:
				assert(kart.commandes == null)
				assert(kart.get_node("Synchronisation").reception > 0)
				assert(kart.global_position.distance_to(serveur.get_node("Karts/" + str(id)).global_position) < 5.0)
				var rig: KartRig = kart.get_node("KartRig")
				assert(rig.dore == (medaille == "or"))
				assert(rig.medaille == ("" if medaille == "or" else medaille))
		for i in range(1, TOTAL):
			assert(hauteurs[i - 1] < hauteurs[i])
		assert(partie.id_bot_or == partie.ids_bots_medailles.or)

func essayer() -> void:
	assert(Fantomes.MEDAILLES.size() == TOTAL)
	create_timer(40).timeout.connect(func(): quit(2))
	RenderingServer.render_loop_enabled = false
	seed(441)
	port = int(OS.get_environment("GGK_PORT_TEST"))
	var peer := WebSocketMultiplayerPeer.new()
	assert(peer.create_server(port, "127.0.0.1") == OK)
	var serveur := creer(peer, true)
	await process_frame
	assert(serveur.fantomes and serveur.ids_bots_medailles.size() == TOTAL)
	var ids: Dictionary = serveur.ids_bots_medailles.duplicate()
	assert(ids.or == -1 and ids.argent == -2 and ids.bronze == -3 and ids.diamant == -4)
	var bots: int = serveur._bots().size()
	assert(serveur.effectif() == bots and serveur.places.size() == bots + TOTAL)
	serveur._physics_process(0.016)
	assert(serveur.phase == "attente") # Le quatuor ne déclenche aucun départ.
	var client := await connecter("Camille", OS.get_environment("GGK_TICKET"))
	var humain: int = client.multiplayer.get_unique_id()
	assert(serveur.identites.has(humain) and not serveur.identites[humain].debloque)
	assert(not serveur.get_node("Karts/%d/KartRig" % humain).get("dore"))
	assert(serveur.places[humain] == (0 if bots == 0 else 1))
	assert(serveur.effectif() <= serveur.maximum and serveur._pilotes_pris().size() == 1)
	serveur._publier_statut(OS.get_environment("GGK_STATUT_TEST"))
	serveur._commencer(true)
	var ordre_depart: Array = serveur.course.lignes.map(func(e: Dictionary): return e.id)
	assert(ordre_depart.find(ids.or) < ordre_depart.find(ids.argent))
	assert(ordre_depart.find(ids.argent) < ordre_depart.find(ids.bronze))
	serveur.fin_ms = 0
	serveur.course.avancer()
	assert(serveur.phase == "en_cours")
	var second: Node
	if serveur.maximum > 1:
		second = await connecter("Invité", "", 1) # Arrivée en cours après réplication du quatuor.
		assert(serveur.effectif() == 2 and serveur.places.size() == 2 + TOTAL)
	await create_timer(.2).timeout
	verifier_pairs(serveur)
	for medaille: String in Fantomes.MEDAILLES:
		var id: int = ids[medaille]
		assert(not serveur.course.ciblable(id))
		assert(not serveur.get_node("Combat").donner_arme(id))
		assert(id not in serveur.get_node("Pouvoirs").adversaires(humain))
		assert(not serveur.get_node("Pouvoirs").vulnerable(id))
		if serveur.course.rattrapage:
			assert(not serveur.course.rattrapage.donner(id, serveur.get_node("Combat").etats[id]))
	# Collisions dans les deux sens et projectile réel.
	var joueur: Kart = serveur.get_node("Karts/" + str(humain))
	var centre := Vector3(0, 1000, 0)
	for medaille: String in Fantomes.MEDAILLES:
		var kart: Kart = serveur.get_node("Karts/" + str(ids[medaille]))
		kart.position = centre
		joueur.position = centre + Vector3.LEFT * 3
		assert(not joueur.move_and_collide(Vector3.RIGHT * 6))
		assert(not kart.move_and_collide(Vector3.RIGHT * 6))
		kart.position = centre
	var combat := serveur.get_node("Combat")
	combat.positions_precedentes.clear()
	combat.creer_roquette(99, humain, centre + Vector3.UP * .42 + Vector3.BACK * 2, Vector3.FORWARD)
	combat._physics_process(4.0 / combat.VITESSE)
	assert(combat.roquettes.has(99))
	combat.vider_roquettes()
	verifier_pont(serveur, ids)
	# Relance commune : mêmes ids et case 0, états synchronisés remis à zéro.
	for repetition in 3:
		serveur._commencer(true)
		serveur.fin_ms = 0
		serveur.course.avancer()
		assert(serveur.course.pas == 1 and serveur.phase == "en_cours")
		if serveur.course.variante:
			assert(serveur.course.variante.phase == 1 and not serveur.course.variante.acces_ferme and not serveur.course.variante.pont_fondu)
		for medaille: String in Fantomes.MEDAILLES:
			var kart: Kart = serveur.get_node("Karts/" + str(ids[medaille]))
			assert(kart.global_position.is_equal_approx(serveur.course.piste.grille[0].global_position))
			assert(kart.velocity == Vector3.ZERO and not kart.course_bloquee)
			assert(serveur.course.pilotes[ids[medaille]].temps == 0)
	assert(serveur.ids_bots_medailles == ids)
	for kart: Kart in serveur.get_node("Karts").get_children():
		kart.set_physics_process(false)
	# Gagner contre Argent/Bronze/Diamant en restant derrière Or ne débloque rien.
	Chronos._rouler(serveur.course, ids.or, 9)
	assert(serveur.course.limite == 0) # Le fantôme ne déclenche pas le DNF des humains.
	Chronos._rouler(serveur.course, humain, 10)
	if second:
		Chronos._rouler(serveur.course, second.multiplayer.get_unique_id(), 12)
	serveur.course.avancer()
	assert(serveur.phase == "scores") # Ne pas attendre Argent et Bronze.
	assert(not serveur.course.pilotes[humain].has("victoire_or"))
	for partie in parties.slice(1):
		while partie.phase != "scores":
			await process_frame
		assert(partie.resultat.lignes == serveur.resultat.lignes)
		var fantomes_vus := []
		for ligne: Dictionary in partie.resultat.lignes:
			if not ligne.bot_medaille.is_empty():
				fantomes_vus.append(ligne.bot_medaille)
				assert(ligne.bot_or == (ligne.bot_medaille == "or"))
				assert(partie.hud.ligne_hud(ligne, "—").nom == ligne.pseudo)
		assert(fantomes_vus.size() == TOTAL)
	var progression := await Comptes.demander(client, "/api/or", {}, OS.get_environment("GGK_SESSION"), false)
	assert(progression.circuits.is_empty() and not progression.debloque)
	# Même refus de récompense lorsque les deux nouveaux rivaux finissent vraiment.
	serveur._commencer(true)
	serveur.fin_ms = 0
	serveur.course.avancer()
	for medaille: String in Fantomes.MEDAILLES:
		Chronos._rouler(serveur.course, ids[medaille], {"or":9, "argent":11, "bronze":13, "diamant":15}[medaille])
	assert(serveur.course.limite == 0)
	Chronos._rouler(serveur.course, humain, 10)
	if second:
		Chronos._rouler(serveur.course, second.multiplayer.get_unique_id(), 12)
	serveur.course.avancer()
	assert(serveur.phase == "scores" and not serveur.course.pilotes[humain].has("victoire_or"))
	progression = await Comptes.demander(client, "/api/or", {}, OS.get_environment("GGK_SESSION"), false)
	assert(progression.circuits.is_empty() and not progression.debloque)
	# Recréation répliquée pendant que les clients sont toujours présents.
	var ancien_argent: int = ids.argent
	serveur._depart(ancien_argent)
	while serveur.ids_bots_medailles.size() < TOTAL:
		await process_frame
	ids = serveur.ids_bots_medailles.duplicate()
	assert(ids.argent != ancien_argent)
	for partie in parties.slice(1):
		while partie.ids_bots_medailles != ids:
			await process_frame
		assert(partie.get_node("Karts/" + str(ids.argent)).get_node("KartRig").medaille == "argent")
	# Départ de tous les humains, remplissage ordinaire conservé et aucun doublon fantôme.
	for partie in parties.slice(1):
		var id: int = partie.multiplayer.get_unique_id()
		partie.multiplayer.multiplayer_peer.close()
		while serveur.places.has(id):
			await process_frame
		await create_timer(.15).timeout # Laisser diffuser le remplissage aux pairs encore ouverts.
	while serveur.course.nombre_humains() > 0:
		await process_frame
	await process_frame
	assert(serveur.ids_bots_medailles == ids and serveur._bots().size() == bots)
	serveur._physics_process(.016)
	assert(serveur.phase == "attente")
	# Perdre un fantôme le recrée sans écraser les autres ids.
	serveur._depart(ids.argent)
	await process_frame
	assert(serveur.ids_bots_medailles.size() == TOTAL)
	assert(serveur.ids_bots_medailles.or == ids.or and serveur.ids_bots_medailles.bronze == ids.bronze)
	assert(serveur.ids_bots_medailles.diamant == ids.diamant)
	assert(serveur.ids_bots_medailles.argent != ids.argent)
	print("QUATUOR RÉSEAU VALIDÉ ", serveur.course.chemin, " speedrun=", serveur.course.speedrun, " maximum=", serveur.maximum)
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

func verifier_pont(serveur: Node, ids: Dictionary) -> void:
	var course: Node = serveur.course
	if not course.variante:
		return
	var variante: Node = course.variante
	for e: Dictionary in course.pilotes.values():
		e.tour = 1
	course.pilotes[ids.diamant].tour = 3
	course.avancer()
	assert(variante.phase == 1, "Diamant ne doit pas avancer la mécanique du pont")
	# Diamant seul sur le bois ne retarde pas la fermeture ni la fonte.
	var pont := preload("res://modes/course/googoo/passerelle.tres")
	var milieu: Vector3 = variante.to_global(pont.sample_baked(10.0))
	for kart: Kart in serveur.get_node("Karts").get_children():
		kart.position = Vector3(0, 1000, 0)
	serveur.get_node("Karts/" + str(ids.diamant)).global_position = milieu
	variante.appliquer([3, 4.0, 20.0, false, false, 0.0])
	variante.avancer(3, course)
	assert(variante.acces_ferme and variante.pont_fondu)
	# La même occupation par Or conserve le comportement historique.
	serveur.get_node("Karts/" + str(ids.or)).global_position = milieu
	variante.appliquer([3, 4.0, 20.0, false, false, 0.0])
	variante.avancer(3, course)
	assert(not variante.acces_ferme and not variante.pont_fondu)
