## Banc exclusivement chargé par l'essai réseau, jamais par le jeu.
extends Node

var partie: Node3D
var v: Node3D
var combat: Node3D
var serveur := false
var rapports := {}
var charges_vues := {}
var actifs_vus := {}
var origines := {}
var mouvements := {}
var coups := {}
var pertes := {}
var retours := {}
var parkings := {}
var commandes := false
var marche := Vector2.ZERO
var tangage := 0.0
var feu := false
var course := false
var saut := false
var accum := 0.0
var rapport := 0.0
var active_demande := false

func _ready() -> void:
	serveur = "--serveur-essai" in OS.get_cmdline_user_args()
	if serveur:
		assert(Reseau.ouvrir_serveur() == OK)
	else:
		Reseau.AUTH.configurer_client(multiplayer, "", func(motif): push_error(motif))
		assert(Reseau.rejoindre("127.0.0.1") == OK)
	partie = load("res://partie/partie.tscn").instantiate()
	partie.name = "Partie"
	partie.serveur = serveur
	get_tree().root.add_child(partie)
	# Sol commun isolé du décor : l'essai porte sur le réseau et le combat.
	var sol := StaticBody3D.new()
	var forme := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = Vector3(600, 1, 600)
	forme.shape = boite
	sol.add_child(forme)
	sol.position.y = 99.5
	partie.add_child(sol)
	partie.set_physics_process(false)
	v = partie.get_node("Venerarbre")
	combat = partie.get_node("Combat")
	v.tir_effectue.connect(func(id: int): coups[id] = true)
	if serveur:
		partie.phase = "en_cours"
		partie.fin_ms = Time.get_ticks_msec() + 120000
		scenario.call_deferred()
	else:
		multiplayer.connected_to_server.connect(func(): partie.inscrire.rpc_id(1, "Pair" + OS.get_environment("VENERARBRE_PAIR"), 0))

func attendre(condition: Callable, etiquette: String, secondes := 12.0) -> bool:
	var fin := Time.get_ticks_msec() + int(secondes * 1000)
	while not condition.call():
		if Time.get_ticks_msec() > fin:
			push_error("ÉCHEC " + etiquette + " rapports=" + str(rapports))
			finir.rpc(1)
			return false
		await get_tree().create_timer(0.05).timeout
	print("PREUVE ", etiquette)
	return true

func delai(secondes: float) -> void:
	await get_tree().create_timer(secondes).timeout

func scenario() -> void:
	if not await attendre(func(): return partie.places.size() == 7, "sept clients inscrits"):
		return
	var ids: Array = partie.places.keys()
	ids.sort()
	for i in ids.size():
		combat.teleporter.rpc(ids[i], Transform3D(Basis.IDENTITY, Vector3(i * 20, 100.1, 30)))
	var mur := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = Vector3(1, 3, 3)
	collision.shape = boite
	mur.add_child(collision)
	mur.position = Vector3(1.5, 101.5, 30)
	partie.add_child(mur)
	await delai(1)
	for id: int in ids:
		v.position_arbre = partie.get_node("Karts/" + str(id)).position
		v.arbre_visible = true
		v.publier()
		if not await attendre(func(): return v.est_actif(id), "ramassage puis activation RPC " + str(id)):
			return
		if id == ids[0] and not await attendre(func(): return v.personnages[id].position.x < 0, "spawn piéton évite le mur côté droit"):
			return
	print("MARQUE_LATE")
	if not await attendre(func(): return partie.places.size() == 8, "huitième client en arrivée tardive"):
		return
	var tardif: int = 0
	for id: int in partie.places:
		if id not in ids:
			tardif = id
	ids.append(tardif)
	if not await attendre(func(): return rapports.has(tardif) and rapports[tardif].actifs.size() >= 7, "late join reçoit sept personnages actifs"):
		return
	combat.teleporter.rpc(tardif, Transform3D(Basis.IDENTITY, Vector3(160, 100.1, 30)))
	await delai(0.4)
	v.position_arbre = partie.get_node("Karts/" + str(tardif)).position
	v.arbre_visible = true
	v.publier()
	if not await attendre(func(): return v.est_actif(tardif), "huitième activation RPC"):
		return
	if not await attendre(func(): return rapports.size() == 8 and rapports.values().all(func(r): return r.charges.has(tardif)), "ramassage répliqué observé par les huit clients"):
		return
	regler.rpc(true, Vector2(1, 0), 0.0, false, true, true)
	if not await attendre(func(): return v.actifs[tardif].vitesse.x > 9.0 and v.actifs[tardif].position.y > 100.3,
			"saut et course du client simulés par le serveur"):
		return
	await delai(0.5)
	regler.rpc(true, Vector2.ZERO, 0.0, false)
	if not await attendre(func(): return rapports.size() == 8 and rapports.values().all(func(r): return r.mouvements.size() == 8), "mouvement des huit piétons vu par les huit pairs"):
		return
	# Cible kart, puis même cible à pied, sur le même sol que le tireur.
	var tireur: int = ids[0]
	var victime: int = ids[1]
	regler.rpc(false, Vector2.ZERO, 0.0, false)
	if not await attendre(func(): return v.actifs.values().all(func(e): return e.marche.is_zero_approx()), "arrêt des commandes avant placement des cibles"):
		return
	await delai(0.15)
	v.terminer(victime)
	combat.teleporter.rpc(victime, Transform3D(Basis.IDENTITY, Vector3(0, 100.1, -10)))
	v.personnages[tireur].position = Vector3(0, 100.1, 0)
	v.actifs[tireur].position = v.personnages[tireur].position
	v.historiques.clear()
	v.publier()
	await delai(0.5)
	regler.rpc_id(tireur, true, Vector2.ZERO, atan2(-1.13, 10.0), true)
	if not await attendre(func(): return combat.etats[victime].pv <= 84, "tir client inflige dégâts au kart serveur"):
		return
	regler.rpc_id(tireur, true, Vector2.ZERO, 0.0, false)
	if not await attendre(func(): return rapports.values().all(func(r): return r.pertes.get(victime, 100) <= 84 and r.coups.has(tireur)), "dégâts kart et tir répliqués aux huit clients"):
		return
	var pv_kart: int = combat.etats[victime].pv
	v.position_arbre = partie.get_node("Karts/" + str(victime)).position
	v.arbre_visible = true
	v.publier()
	# Une nouvelle charge autorise une seconde activation du même client.
	rearmer.rpc_id(victime)
	if not await attendre(func(): return v.est_actif(victime), "cible réactivée par RPC"):
		return
	v.personnages[victime].position = Vector3(0, 100.1, -10)
	v.actifs[victime].position = v.personnages[victime].position
	v.historiques.clear()
	v.publier()
	await delai(0.4)
	regler.rpc_id(tireur, true, Vector2.ZERO, 0.0, true)
	if not await attendre(func(): return combat.etats[victime].pv <= pv_kart - 16, "tir horizontal touche piéton de même hauteur"):
		return
	regler.rpc_id(tireur, true, Vector2.ZERO, 0.0, false)
	if not await attendre(func(): return rapports.values().all(func(r): return r.pertes.get(victime, 100) <= pv_kart - 16), "dégâts piéton répliqués aux huit clients"):
		return
	# Laisser l'échéance réelle des quinze secondes expirer, sans la raccourcir.
	if not await attendre(func(): return v.actifs.is_empty(), "expiration réelle et restitution des huit karts", 20.0):
		return
	if not await attendre(func(): return rapports.values().all(func(r): return r.retours.size() == 8), "restitution du kart observée par chaque client"):
		return
	rearmer.rpc_id(tardif)
	v.position_arbre = partie.get_node("Karts/" + str(tardif)).position
	v.arbre_visible = true
	v.publier()
	if not await attendre(func(): return v.est_actif(tardif), "activation avant déconnexion"):
		return
	partir.rpc_id(tardif)
	if not await attendre(func(): return not partie.places.has(tardif) and not v.personnages.has(tardif) and not v.actifs.has(tardif) and not v.charges.has(tardif) and not v.historiques.has(tardif), "déconnexion active nettoie personnage charge et historique"):
		return
	print("SUCCÈS Vénérarbre WebSocket serveur + huit clients")
	# Fermeture ordonnée : le serveur reste ouvert jusqu'au départ du dernier
	# client pour ne pas envoyer aux sockets déjà en fermeture simultanée.
	for id: int in ids:
		if id == tardif:
			continue
		partir.rpc_id(id)
		if not await attendre(func(): return not partie.places.has(id), "fermeture du client " + str(id)):
			return
	finir(0)

@rpc("authority", "call_local", "reliable")
func regler(actif: bool, deplacement: Vector2, angle: float, tir: bool, courir := false, sauter := false) -> void:
	commandes = actif
	marche = deplacement
	tangage = angle
	feu = tir
	course = courir
	saut = sauter

@rpc("authority", "reliable")
func rearmer() -> void:
	active_demande = false

@rpc("authority", "reliable")
func partir() -> void:
	finir(0)

@rpc("authority", "call_local", "reliable")
func finir(code: int) -> void:
	print("FIN ESSAI code=", code)
	set_physics_process(false)
	# Laisser partir le RPC de fin et libérer la scène avant le moteur.
	await get_tree().create_timer(0.3).timeout
	if multiplayer.peer_disconnected.is_connected(partie._depart):
		multiplayer.peer_disconnected.disconnect(partie._depart)
	multiplayer.auth_callback = Callable()
	Reseau.fermer()
	partie.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	# Sons est un autoload : ses dernières voix survivent à la scène de partie.
	for lecteur in Sons.get_children():
		lecteur.stop()
		lecteur.stream = null
		lecteur.queue_free()
	Sons._flux.clear()
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(code)

@rpc("any_peer", "reliable")
func preuve(etat: Dictionary) -> void:
	if multiplayer.is_server():
		rapports[multiplayer.get_remote_sender_id()] = etat

func _physics_process(delta: float) -> void:
	if serveur or not v or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var moi := multiplayer.get_unique_id()
	for id: int in v.charges:
		if v.possede(id):
			charges_vues[id] = true
	if v.possede(moi) and not active_demande:
		active_demande = true
		v.demander_activation()
	for id: int in v.actifs:
		actifs_vus[id] = true
		var etat: Dictionary = v.actifs[id]
		if etat.has("lacet") != (id != moi) or etat.has("tangage") != (id != moi):
			push_error("La pose reçue doit réserver les angles aux autres piétons")
			get_tree().quit(1)
			return
		parkings[id] = v.actifs[id].parking
		var pos: Vector3 = v.personnages[id].position
		if not origines.has(id):
			origines[id] = pos
		if Vector2(pos.x - origines[id].x, pos.z - origines[id].z).length() > 0.5:
			mouvements[id] = true
	for id: int in actifs_vus:
		if not v.est_actif(id):
			var kart = partie.get_node_or_null("Karts/" + str(id))
			if kart and not kart.get_meta("venerarbre_actif", true) and kart.collision_layer == 2 and kart.position.distance_to(parkings[id].origin) < 0.5:
				retours[id] = true
	for id: int in combat.etats:
		pertes[id] = mini(pertes.get(id, 100), combat.etats[id].pv)
	accum += delta
	if accum >= 0.04 and v.est_actif(moi):
		accum = 0
		v.commander_local(marche if commandes else Vector2.ZERO, 0.0, tangage, commandes and feu, false, commandes and course, commandes and saut)
	rapport += delta
	if rapport >= 0.2:
		rapport = 0
		preuve.rpc_id(1, {"charges": charges_vues, "actifs": actifs_vus, "mouvements": mouvements, "coups": coups, "pertes": pertes, "retours": retours})
