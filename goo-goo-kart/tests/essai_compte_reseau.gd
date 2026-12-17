extends "res://tests/essai_or_reseau.gd"
## Vrais pairs WebSocket, annuaire HTTP jetable, aucune simulation du contrat.
const CompteEssai := preload("res://tests/compte_essai.gd")
const Rouler := preload("res://tests/essai_speedrun.gd")
var port: int

func connecter(pseudo: String, ticket := "", accepte := true, par_menu := "", livree := "or") -> Node:
	var peer := WebSocketMultiplayerPeer.new()
	assert(peer.create_client("ws://127.0.0.1:%d" % port) == OK)
	var client := creer(peer, false)
	await client.multiplayer.connected_to_server
	var refus := []
	client.refus.connect(func(message): refus.append(message))
	if not par_menu.is_empty():
		var compte := root.get_node("Compte")
		compte.url_api = "http://127.0.0.1:" + OS.get_environment("GOOGOO_PORT_ANNUAIRE") + "/api"
		if par_menu == "auth":
			compte._jeton = OS.get_environment("GGK_SESSION")
			compte._origine_session = compte.url_api
			compte.restauration = "terminee"
			compte.restaurer()
			assert(compte.restauration == "verification")
		else:
			compte.jouer_hors_ligne()
		root.get_node("Reseau").pseudo = pseudo
		var menu = load("res://tests/menu_compte_essai.gd").new()
		client.get_parent().add_child(menu)
		menu.partie = client
		menu.pilote = 2
		menu.kart_or = true
		# Le transport est loopback ; seul le contrôle de confiance voit l'URL officielle.
		menu.adresse_connexion = "wss://googookart.davidtom.ovh/ws"
		menu._connecte()
		while not menu.revele_test and menu.erreur_test.is_empty():
			await process_frame
		assert(menu.erreur_test.is_empty() and compte.connecte() == (par_menu == "auth"))
		menu.free()
	else:
		client.inscrire.rpc_id(1, pseudo, 2, "", livree == "or", ticket, livree)
	var id := client.multiplayer.get_unique_id()
	while not client.has_node("Karts/" + str(id)) and refus.is_empty():
		await process_frame
	assert(refus.is_empty() == accepte)
	if not accepte:
		assert(refus[0].contains("Identification impossible"))
		assert(not client.has_node("Karts/" + str(id)))
	return client

func verifier_echecs_menu(client: Node) -> void:
	var compte := root.get_node("Compte")
	var menu = load("res://tests/menu_compte_essai.gd").new()
	client.get_parent().add_child(menu)
	menu.partie = client
	menu.adresse_connexion = "wss://googookart.davidtom.ovh/ws"
	compte.restauration = "hors_ligne"
	await menu._connecte()
	assert(menu.erreur_test.contains("Vérification du compte indisponible") and not menu.revele_test)
	menu.erreur_test = ""
	compte.restauration = "terminee"
	compte._jeton = OS.get_environment("GGK_SESSION_EXPIRE")
	compte._origine_session = compte.url_api
	compte.expiration = int(Time.get_unix_time_from_system()) + 600
	await menu._connecte()
	assert(menu.erreur_test.contains("Identification impossible") and not menu.revele_test)
	assert(not compte.connecte())
	# Une adresse arbitraire ne doit ni attendre le compte ni lui demander un ticket.
	menu.erreur_test = ""
	menu.adresse_connexion = "wss://autre.example/ws"
	compte.restauration = "verification"
	await menu._connecte()
	assert(menu.revele_test and menu.erreur_test.is_empty() and compte.restauration == "verification")
	compte.jouer_hors_ligne()
	menu.queue_free()

func verifier_annulation(serveur: Node) -> void:
	var resultat := await CompteEssai.demander(serveur, "/api/compte/ticket", {}, OS.get_environment("GGK_SESSION"))
	var peer := WebSocketMultiplayerPeer.new()
	assert(peer.create_client("ws://127.0.0.1:%d" % port) == OK)
	var client := creer(peer, false)
	await client.multiplayer.connected_to_server
	var id := client.multiplayer.get_unique_id()
	client.inscrire.rpc_id(1, "Annulation", 0, "", true, resultat.ticket)
	while not serveur.inscriptions_en_attente.has(id):
		await process_frame
	# Une demande arene_prete prématurée ne contourne pas l'échange d'identité.
	client.arene_prete.rpc_id(1)
	peer.close()
	await create_timer(.3).timeout
	assert(not serveur.inscriptions_en_attente.has(id) and not serveur.identites.has(id) and not serveur.places.has(id))

func verifier_ecran_karts(connecte: bool) -> void:
	var grille: Control = load("res://ui/grille_depart.gd").new()
	root.add_child(grille)
	grille.size = root.get_visible_rect().size
	grille.vitrine.chaude = true
	grille.vitrine.prete.emit()
	grille.choix_solo = true
	grille.prefs.set_value("profil", "livree_solo", "argent")
	grille.choix_pilote()
	grille._valider_pilote(0)
	var vue: Control = grille.page.get_node("SelectionKarts")
	if connecte:
		var limite := Time.get_ticks_msec() + 3000
		while vue.progression.is_empty() and Time.get_ticks_msec() < limite:
			await process_frame
		assert(vue.progression.size() == 4)
	assert(vue.choisi == 0, "Une médaille verrouillée ne doit pas reprendre le focus.")
	vue.boutons[5].grab_focus()
	assert(vue.confirmer.disabled and vue.cadenas.argent.visible)
	if connecte:
		assert(vue.statut.text == "Argent · 3/7 circuits")
	vue.boutons[6].grab_focus()
	assert(vue.confirmer.disabled != connecte and vue.cadenas.or.visible != connecte)
	var departs := []
	grille.jouer_solo.connect(func(_arene, _pilote, _pseudo): departs.append(grille.livree_kart))
	vue._valider()
	assert(departs == (["or"] if connecte else []))
	if connecte:
		grille.occupe = false
		grille.choix_pilote()
		grille._valider_pilote(0)
		vue = grille.page.get_node("SelectionKarts")
		var limite := Time.get_ticks_msec() + 3000
		while vue.progression.is_empty() and Time.get_ticks_msec() < limite:
			await process_frame
		assert(vue.choisi == 6 and not vue.confirmer.disabled)
	grille.queue_free()
	await process_frame


func essayer() -> void:
	create_timer(35).timeout.connect(func(): quit(2))
	var Menu = load("res://ui/menu.gd")
	var Affichage = load("res://modes/course/affichage.gd")
	assert(Menu.serveur_officiel("wss://googookart.davidtom.ovh/ws"))
	assert(Menu.serveur_officiel("wss://googookart.davidtom.ovh/ws/9101"))
	for adresse in ["ws://googookart.davidtom.ovh/ws", "wss://googookart.davidtom.ovh.evil/ws",
		"wss://googookart.davidtom.ovh@evil/ws", "wss://googookart.davidtom.ovh/ws?secret=1",
		"wss://googookart.davidtom.ovh/ws/../evil", "wss://127.0.0.1/ws", "wss://googookart.davidtom.ovh/ws\n"]:
		assert(not Menu.serveur_officiel(adresse))
	port = int(OS.get_environment("GGK_PORT_TEST"))
	var peer := WebSocketMultiplayerPeer.new()
	assert(peer.create_server(port, "127.0.0.1") == OK)
	var serveur := creer(peer, true)
	var connecte := await connecter("Usurpateur", "", true, "auth")
	await verifier_ecran_karts(true)
	var invite := await connecter("Camille", "", true, "invite")
	await verifier_ecran_karts(false)
	var perime := await connecter("Faux nom", OS.get_environment("GGK_TICKET_EXPIRE"), true, "", "diamant")
	var id: int = connecte.multiplayer.get_unique_id()
	var id_invite: int = invite.multiplayer.get_unique_id()
	var id_perime: int = perime.multiplayer.get_unique_id()
	assert(serveur.identites.size() == 2 and not serveur.identites.has(id_invite))
	assert(serveur.get_node("Karts/%d/Pseudo" % id).text == "Camille")
	assert(serveur.get_node("Karts/%d/Pseudo" % id_perime).text == "Périmé")
	assert(connecte.sauvegardes_autorisees and not invite.sauvegardes_autorisees)
	# Le ticket déjà consommé pour la préparation serveur ne peut pas être rejoué.
	await connecter("Rejeu", OS.get_environment("GGK_TICKET_CONSOMME"), false)
	await connecter("Invalide", "faux-ticket", false)
	await verifier_annulation(serveur)
	for client in [connecte, invite, perime]:
		while not client.has_node("Karts/" + str(id_perime)):
			await process_frame
		assert(client.identites.is_empty())
		assert(client.get_node("Karts/%d" % id).get_node("KartRig").dore)
		assert(client.get_node("Karts/%d" % id_invite).get_meta("livree") == "standard")
		assert(client.get_node("Karts/%d" % id_perime).get_meta("livree") == "standard")
	for partie in parties:
		for kart in partie.get_node("Karts").get_children():
			kart.set_physics_process(false)
	if serveur.course.speedrun:
		await CompteEssai.demander(perime, "/essai/expirer")
	serveur._commencer(true)
	serveur.fin_ms = 0
	serveur.course.avancer()
	if not serveur.course.speedrun:
		await CompteEssai.demander(perime, "/api/compte/deconnexion", {}, OS.get_environment("GGK_SESSION_EXPIRE"))
	else:
		var limite := Time.get_ticks_msec() + 3000
		while not serveur.sessions_invalides.has(id_perime) and Time.get_ticks_msec() < limite:
			await process_frame
		assert(serveur.sessions_invalides.has(id_perime))
	await verifier_echecs_menu(perime)
	for concurrent in [id, id_invite, id_perime, -1]:
		Rouler._rouler(serveur.course, concurrent, 11 if concurrent == -1 else 10)
	serveur.course.avancer()
	assert(serveur.phase == "scores")
	for client in [connecte, invite, perime]:
		while client.phase != "scores" or (client.course.bilan.is_empty() if serveur.course.speedrun else client.course.recompense.is_empty()):
			await process_frame
		Affichage.actualiser(client.hud, client, {"alerte":""})
		var titre: String = client.hud.get_node("%Titre").text
		if client == invite:
			assert(titre.contains("Invité") and not titre.contains("indisponible"))
		elif client == perime:
			assert(titre.contains("Session expirée ou déconnectée"))
		elif serveur.course.speedrun:
			assert(client.course.bilan.record and client.course.bilan.personnel.pseudo == "Camille")
		else:
			assert(titre.contains("Victoires enregistrées") and titre.contains("Or"))
	if serveur.course.speedrun:
		var notifications: Control = connecte.hud.resultats_refonte.notifications
		var limite := Time.get_ticks_msec() + 3000
		while not notifications.visible and Time.get_ticks_msec() < limite:
			await process_frame
		assert(connecte.course.recompense.nouveaux_deblocages.has("bronze"))
		assert(connecte.course.recompense.nouveaux_deblocages.has("diamant"))
		assert(notifications.visible and notifications.type in ["bronze", "diamant"])
		assert(notifications.file.any(func(n): return n.type in ["bronze", "diamant"] and n.type != notifications.type))
	assert(not serveur.identites.has(id_perime))
	assert(serveur.sessions_invalides.has(id_perime))
	var preuve: String = serveur.identites[id].preuve
	for client in [serveur, connecte, invite, perime]:
		for public in [client.course.pilotes, client.course.lignes, client.resultat, client.course.bilan, client.course.recompense]:
			assert(not JSON.stringify(public).contains(preuve))
	# Une nouvelle manche conserve l'identité ; la référence reste personnelle.
	serveur._commencer(true)
	await create_timer(.3).timeout
	assert(serveur.identites.has(id) and invite.course.reference.is_empty())
	for client in [connecte, invite, perime]:
		assert(client.course.recompense.is_empty())
	if serveur.course.speedrun:
		assert(not connecte.course.reference.is_empty())
	connecte.multiplayer.multiplayer_peer.close()
	await create_timer(.2).timeout
	assert(not serveur.identites.has(id) and not serveur.inscriptions_en_attente.has(id))
	print("Comptes réseau : nom canonique, invité, ticket unique, kart or, fin, révocation, confidentialité et relance OK")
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
