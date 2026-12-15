extends RefCounted
## Échanges privés limités au serveur Godot et à l'annuaire sur loopback.
static func demander(parent: Node, route: String, donnees := {}) -> Dictionary:
	if route.begins_with("/interne/") and (not parent.multiplayer.is_server() or OS.get_environment("GOOGOO_SPEEDRUN").is_empty()):
		return {"erreur":"Service de sauvegarde indisponible."}
	var port := OS.get_environment("GOOGOO_PORT_ANNUAIRE")
	var base := "http://127.0.0.1:" + (port if port.is_valid_int() else "9099")
	var requete := HTTPRequest.new()
	parent.add_child(requete)
	requete.timeout = 5
	requete.max_redirects = 0
	requete.body_size_limit = 1024 * 1024
	var erreur: Error
	if donnees.is_empty() and not route.begins_with("/interne/"):
		erreur = requete.request(base + route)
	else:
		erreur = requete.request(base + route,
			["Content-Type: application/json", "Authorization: Bearer " + OS.get_environment("GOOGOO_SPEEDRUN")],
			HTTPClient.METHOD_POST, JSON.stringify(donnees))
	var resultat := {"erreur":true}
	if erreur == OK:
		var reponse: Array = await requete.request_completed
		if reponse[0] == HTTPRequest.RESULT_SUCCESS and reponse[1] == 200:
			var valeur = JSON.parse_string(reponse[3].get_string_from_utf8())
			if valeur is Dictionary:
				resultat = valeur
		elif reponse[1] == 401:
			resultat = {"erreur":"Session expirée ou déconnectée.", "session_invalide":true}
	requete.queue_free()
	return resultat
