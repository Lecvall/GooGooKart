extends RefCounted
## Le jeton ne quitte jamais le processus serveur et l'annuaire local.
static func demander(parent: Node, route: String, donnees := {}) -> Dictionary:
	var port := OS.get_environment("GOOGOO_PORT_ANNUAIRE")
	var base := "http://127.0.0.1:" + (port if port.is_valid_int() else "9099")
	var requete := HTTPRequest.new()
	parent.add_child(requete)
	requete.timeout = 5
	var erreur: Error
	if donnees.is_empty():
		erreur = requete.request(base + route)
	else:
		erreur = requete.request(base + route,
			["Content-Type: application/json", "Authorization: Bearer " + OS.get_environment("GOOGOO_SPEEDRUN")],
			HTTPClient.METHOD_POST, JSON.stringify(donnees))
	var resultat := {"erreur":true}
	if erreur == OK:
		var reponse: Array = await requete.request_completed
		if reponse[1] == 200:
			var valeur = JSON.parse_string(reponse[3].get_string_from_utf8())
			if valeur is Dictionary:
				resultat = valeur
	requete.queue_free()
	return resultat

static func debloque(parent: Node, pseudo: String) -> bool:
	var resultat := await demander(parent, "/api/or?pseudo=" + pseudo.uri_encode())
	return resultat.get("debloque", false) == true
