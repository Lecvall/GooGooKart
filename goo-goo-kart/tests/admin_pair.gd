## Deux clients réels vérifient chacun leur propre vue du mode serveur.
extends "res://tests/venerarbre_pair.gd"

func scenario() -> void:
	if not await attendre(func(): return partie.places.size() == 2, "deux clients"):
		return
	var ids: Array = partie.places.keys()
	var admin = partie.get_node("Admin")
	var id: int = ids[0]
	if not await attendre(func(): return rapports.size() == 2, "clients prêts"):
		return
	assert(admin.executer(id, "invisible"))
	assert(admin.executer(id, "invincible"))
	if not await attendre(func(): return rapports.values().all(func(r): return r.get("invisible", false)), "kart masqué seulement chez l'autre client"):
		return
	v.charges[id] = true
	v.activer(id)
	if not await attendre(func(): return rapports.values().all(func(r): return r.get("pieton", false)), "piéton masqué seulement chez l'autre client"):
		return
	assert(admin.executer(ids[1], "ajouter_bot"))
	var bot: int = partie._bots()[0]
	# Les deux humains invisibles : aucun adversaire à poursuivre.
	assert(admin.executer(ids[1], "invisible"))
	var conduite = partie.get_node("Karts/" + str(bot)).commandes
	partie.get_node("Combat").etats[bot].arme = "Salve de pop-ups"
	conduite.objet_appui = false
	conduite.decider()
	assert(not conduite.objet_appui, "Bot ignore les deux humains invisibles")
	v.charges[bot] = true
	v.activer(bot)
	await get_tree().physics_frame
	assert(not v.actifs[bot].tir, "Bot piéton ignore les humains invisibles")
	assert(admin.executer(ids[1], "retirer_bot"))
	assert(not admin.executer(ids[1], "retirer_bot"), "Ne retire jamais un humain")
	partie.recevoir_phase.rpc("scores", 0, {"titre": "Essai admin", "lignes": []})
	if not await attendre(func(): return rapports.values().all(func(r): return r.get("nettoye", false)), "fin de partie désactive les modes"):
		return
	print("SUCCÈS admin WebSocket deux clients")
	for pair: int in ids:
		partir.rpc_id(pair)
		if not await attendre(func(): return not partie.places.has(pair), "déconnexion"):
			return
	finir(0)

func _physics_process(_delta: float) -> void:
	if serveur or not partie or not multiplayer.get_peers().has(1) or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var admin = partie.get_node("Admin")
	var cache := false
	var pieton := false
	for id: int in admin.invisibles:
		var kart = partie.get_node_or_null("Karts/" + str(id))
		if kart:
			cache = kart.get_node("KartRig").visible == (id == multiplayer.get_unique_id()) and (id == multiplayer.get_unique_id() or not kart.get_node("Pseudo").visible)
		if v.personnages.has(id):
			pieton = v.personnages[id].visible == (id == multiplayer.get_unique_id())
	preuve.rpc_id(1, {"invisible": cache, "pieton": pieton, "nettoye": partie.phase == "scores" and admin.invisibles.is_empty() and admin.invincibles.is_empty()})
