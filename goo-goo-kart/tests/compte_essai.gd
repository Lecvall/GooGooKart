extends RefCounted
## Comptes et tickets de la seule base jetable, jamais écrits dans les préférences.
static func demander(parent: Node, route: String, donnees := {}, jeton := "", post := true) -> Dictionary:
	var requete := HTTPRequest.new()
	parent.add_child(requete)
	requete.timeout = 5
	requete.max_redirects = 0
	var entetes := PackedStringArray(["Content-Type: application/json"])
	if not jeton.is_empty():
		entetes.append("Authorization: Bearer " + jeton)
	var url := "http://127.0.0.1:" + OS.get_environment("GOOGOO_PORT_ANNUAIRE") + route
	assert(requete.request(url, entetes, HTTPClient.METHOD_POST if post else HTTPClient.METHOD_GET,
		JSON.stringify(donnees) if post else "") == OK)
	var reponse: Array = await requete.request_completed
	requete.queue_free()
	assert(reponse[0] == HTTPRequest.RESULT_SUCCESS and reponse[1] == 200)
	return JSON.parse_string(reponse[3].get_string_from_utf8())

static func identifier(partie: Node) -> void:
	if OS.get_environment("GGK_TICKET").is_empty():
		return
	var identite := await preload("res://modes/course/annuaire.gd").demander(partie, "/interne/identite",
		{"ticket":OS.get_environment("GGK_TICKET")})
	assert(not identite.has("erreur") and identite.pseudo == partie.get_node("Karts/1/Pseudo").text)
	partie.identites[1] = identite
	partie.sauvegardes_autorisees = true
	var compte := partie.get_node_or_null("/root/Compte")
	if compte:
		compte.url_api = "http://127.0.0.1:" + OS.get_environment("GOOGOO_PORT_ANNUAIRE") + "/api"
		compte.pseudo = identite.pseudo
		compte._jeton = OS.get_environment("GGK_SESSION")
		compte._origine_session = compte.url_api
		compte.expiration = int(Time.get_unix_time_from_system()) + 600
		compte.restauration = "terminee"
	await partie.get_tree().process_frame
