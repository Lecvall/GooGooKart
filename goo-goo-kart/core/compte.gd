extends Node
## Web : cookie HttpOnly du serveur. Natif : stockage privé, isolé par origine.
signal change
signal expire
signal restauration_finie

const API := "https://googookart.davidtom.ovh/api"
var url_api := API # Surcharge réservée aux serveurs loopback des essais locaux.
var pseudo: String = ""
var derniere_erreur := ""
var restauration := "terminee" # verification, hors_ligne, terminee
var _jeton := ""
var expiration := 0 # Unix secondes, fixé par le serveur (trois mois calendaires).
var _cookie := false
var _origine_session := ""
var _generation := 0
var _auth_en_cours := false
var _restaure_en_cours := false

func _ready() -> void:
	var veille := Timer.new()
	veille.wait_time = 15
	veille.timeout.connect(connecte)
	add_child(veille)
	veille.start()
	if OS.has_feature("web") or FileAccess.file_exists(_fichier()):
		restauration = "verification"
		restaurer.call_deferred()

func connecte() -> bool:
	if (_cookie or not _jeton.is_empty()) and expiration > 0 and Time.get_unix_time_from_system() >= expiration:
		_oublier()
		derniere_erreur = "Session expirée. Reconnectez-vous pour sauvegarder vos prochains résultats."
		expire.emit()
	return restauration != "verification" and restauration != "hors_ligne" and (_cookie or not _jeton.is_empty()) and _origine_session == url_api

func _oublier() -> void:
	var attendue := restauration == "verification"
	_jeton = ""
	_cookie = false
	pseudo = ""
	expiration = 0
	restauration = "terminee"
	_effacer_stockage()
	_generation += 1
	change.emit()
	if attendue:
		restauration_finie.emit()

func annuler_connexion() -> void:
	if _auth_en_cours:
		_generation += 1

func attendre_restauration() -> bool:
	if restauration == "verification":
		await restauration_finie
	return restauration == "terminee"

func _fichier() -> String:
	return "user://sessions/" + url_api.sha256_text() + ".json"

func _json(texte: String):
	var analyse := JSON.new()
	return analyse.data if analyse.parse(texte) == OK else null

func _effacer_stockage() -> void:
	if not OS.has_feature("web") and FileAccess.file_exists(_fichier()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_fichier()))

func _sauver() -> bool:
	if OS.has_feature("web"):
		return true
	var dossier := ProjectSettings.globalize_path("user://sessions")
	if DirAccess.make_dir_recursive_absolute(dossier) != OK:
		return false
	# Le répertoire est privé avant même de créer le fichier contenant le jeton.
	if OS.get_name() in ["Linux", "macOS"]:
		if FileAccess.set_unix_permissions(dossier, 448) != OK: # 0700
			return false
	var fichier := FileAccess.open(_fichier(), FileAccess.WRITE)
	if not fichier:
		return false
	if OS.get_name() in ["Linux", "macOS"]:
		if FileAccess.set_unix_permissions(ProjectSettings.globalize_path(_fichier()), 384) != OK: # 0600
			fichier.close()
			_effacer_stockage()
			return false
	fichier.store_string(JSON.stringify({"origine": url_api, "jeton": _jeton, "expiration": expiration}))
	fichier.close()
	return true

func _web_autorise() -> bool:
	if not OS.has_feature("web"):
		return false
	var origine = JavaScriptBridge.eval("window.location.origin", true)
	return origine is String and url_api == origine + "/api" and hote_autorise(url_api)

func _deconnexion_web_en_attente() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("(() => { try { return localStorage.getItem('ggk.deconnexion') === '1'; } catch { return false; } })()", true))

func _marquer_deconnexion_web(attendue: bool) -> void:
	if OS.has_feature("web"):
		# Marqueur non secret : empêcher une reconnexion silencieuse après logout hors réseau.
		JavaScriptBridge.eval("try { localStorage.setItem('ggk.deconnexion', '1'); } catch {}" if attendue else "try { localStorage.removeItem('ggk.deconnexion'); } catch {}", true)

func restaurer() -> bool:
	if _restaure_en_cours:
		return await attendre_restauration()
	if not hote_autorise(url_api) or (OS.has_feature("web") and not _web_autorise()):
		restauration = "terminee"
		restauration_finie.emit()
		return false
	if _deconnexion_web_en_attente():
		restauration = "verification"
		_restaure_en_cours = true
		var resultat_logout := await _envoyer("/compte/deconnexion", HTTPClient.METHOD_POST, {}, "")
		_restaure_en_cours = false
		if resultat_logout.ok:
			_marquer_deconnexion_web(false)
			_oublier()
		else:
			restauration = "hors_ligne"
			derniere_erreur = "Déconnexion serveur non confirmée. Réessayez ou choisissez de jouer hors ligne."
		change.emit()
		restauration_finie.emit()
		return resultat_logout.ok
	if not OS.has_feature("web") and _jeton.is_empty():
		var stock = _json(FileAccess.get_file_as_string(_fichier())) if FileAccess.file_exists(_fichier()) else null
		if not stock is Dictionary or stock.get("origine") != url_api or not stock.get("jeton") is String or not stock.get("expiration") is float and not stock.get("expiration") is int:
			_oublier()
			restauration_finie.emit()
			return false
		_jeton = stock.jeton
		_origine_session = url_api
		expiration = int(stock.expiration)
		if _jeton.is_empty() or expiration <= Time.get_unix_time_from_system():
			_oublier()
			restauration_finie.emit()
			return false
	restauration = "verification"
	_restaure_en_cours = true
	change.emit()
	var generation := _generation
	var resultat := await _envoyer("/compte/moi", HTTPClient.METHOD_GET, {}, _jeton)
	_restaure_en_cours = false
	if generation != _generation:
		return false
	if resultat.ok and _identite_valide(resultat.donnees):
		pseudo = resultat.donnees.pseudo
		expiration = int(resultat.donnees.expiration)
		_cookie = OS.has_feature("web")
		_origine_session = url_api
		restauration = "terminee"
		_sauver()
		change.emit()
	elif resultat.code == 401:
		_oublier()
	else:
		restauration = "hors_ligne"
		derniere_erreur = "Connexion au compte non vérifiée. Réessayez ou choisissez explicitement de jouer hors ligne."
		change.emit()
	restauration_finie.emit()
	return connecte()

func jouer_hors_ligne() -> void:
	# Conserver le jeton sur disque pour la prochaine ouverture, sans l'utiliser en jeu.
	_generation += 1
	_jeton = ""
	_cookie = false
	pseudo = ""
	restauration = "terminee"
	change.emit()
	restauration_finie.emit()

func _identite_valide(donnees: Dictionary) -> bool:
	return donnees.get("pseudo") is String and valider(donnees.pseudo, "validation12").is_empty() and (donnees.get("expiration") is float or donnees.get("expiration") is int) and float(donnees.expiration) > Time.get_unix_time_from_system()

static func hote_autorise(url: String) -> bool:
	if url == API:
		return true
	var local := RegEx.new()
	local.compile("^https?://(127\\.0\\.0\\.1|localhost|\\[::1\\])(:[0-9]{1,5})?/api$")
	return local.search(url) != null

static func valider(p: String, secret: String) -> String:
	var nom := p.strip_edges()
	if nom.length() < 3 or nom.length() > 24:
		return "Le pseudo doit contenir 3 à 24 caractères."
	for i in nom.length():
		var c := nom.unicode_at(i)
		if c < 32 or (c >= 127 and c <= 159):
			return "Le pseudo doit contenir uniquement des caractères imprimables."
	if secret.length() < 12 or secret.length() > 128:
		return "Le mot de passe doit contenir 12 à 128 caractères."
	return ""

func connexion(p: String, secret: String, inscription := false) -> bool:
	if _auth_en_cours:
		return false
	derniere_erreur = valider(p, secret)
	if not derniere_erreur.is_empty():
		return false
	_auth_en_cours = true
	var generation := _generation
	var resultat := await _envoyer("/compte/inscription" if inscription else "/compte/connexion", HTTPClient.METHOD_POST,
		{"pseudo": p.strip_edges(), "mot_de_passe": secret}, "")
	_auth_en_cours = false
	if generation != _generation:
		return false
	if not resultat.ok:
		return false
	var donnees: Dictionary = resultat.donnees
	if not _identite_valide(donnees) or (not OS.has_feature("web") and (not donnees.get("jeton") is String or donnees.jeton.is_empty())):
		derniere_erreur = "Réponse du compte invalide. Réessayez."
		return false
	pseudo = donnees.pseudo
	_jeton = "" if OS.has_feature("web") else donnees.jeton
	_cookie = OS.has_feature("web")
	_marquer_deconnexion_web(false)
	_origine_session = url_api
	expiration = int(donnees.expiration)
	restauration = "terminee"
	if not _sauver():
		derniere_erreur = "Connecté pour cette ouverture. Le stockage privé n'a pas pu être créé ; reconnectez-vous au prochain démarrage."
	_generation += 1
	change.emit()
	return true

func deconnexion() -> bool:
	var ancien := _jeton if _origine_session == url_api else ""
	var cookie := _cookie or OS.has_feature("web")
	_marquer_deconnexion_web(cookie)
	_oublier()
	if ancien.is_empty() and not cookie:
		return true
	var resultat := await _envoyer("/compte/deconnexion", HTTPClient.METHOD_POST, {}, ancien)
	if not resultat.ok:
		derniere_erreur = "Déconnexion serveur non confirmée. Réessayez dès le retour du réseau pour révoquer la session."
	else:
		_marquer_deconnexion_web(false)
	return resultat.ok

func ticket() -> String:
	if not connecte():
		return ""
	var resultat := await demander("/compte/ticket", HTTPClient.METHOD_POST)
	if resultat.ok and resultat.donnees.get("ticket") is String:
		return resultat.donnees.ticket
	return ""

## Les données personnelles sont invalidées si le compte change pendant la requête.
func demander(chemin: String, methode := HTTPClient.METHOD_GET, donnees := {}, public := false) -> Dictionary:
	var authentifie := connecte()
	var generation := _generation
	var resultat := await _envoyer(chemin, methode, donnees, _jeton if authentifie and not public else "", authentifie and not public)
	if generation != _generation:
		return {"ok": false, "donnees": {}, "code": 0}
	if resultat.code == 401 and authentifie and not public:
		_oublier()
		derniere_erreur = "Session expirée ou révoquée. Reconnectez-vous pour sauvegarder vos prochains résultats."
		expire.emit()
	return resultat

func _envoyer(chemin: String, methode: int, donnees: Dictionary, jeton: String, session_web := false) -> Dictionary:
	var echec := {"ok": false, "donnees": {}, "code": 0}
	if not hote_autorise(url_api) or (OS.has_feature("web") and not _web_autorise()) or not chemin.begins_with("/") or chemin.contains(":") or chemin.contains("\\") or chemin.contains("..") or chemin.begins_with("//"):
		derniere_erreur = "Adresse du service de compte non autorisée."
		return echec
	if OS.has_feature("web"):
		var transport := preload("res://core/http_compte_web.gd").new()
		var entetes_web := {"Content-Type": "application/json"}
		if session_web or chemin.begins_with("/compte/"):
			entetes_web["X-GGK-Web"] = "1"
		var reponse_web: Array = await transport.envoyer(url_api + chemin, "GET" if methode == HTTPClient.METHOD_GET else "POST", entetes_web, JSON.stringify(donnees))
		return _interpreter(int(reponse_web[0]), int(reponse_web[1]), _json(reponse_web[2]))
	var requete := HTTPRequest.new()
	requete.timeout = 8
	requete.max_redirects = 0
	requete.body_size_limit = 1024 * 1024
	add_child(requete)
	var entetes := PackedStringArray(["Content-Type: application/json"])
	if OS.has_feature("web") and chemin.begins_with("/compte/"):
		entetes.append("X-GGK-Web: 1")
	if not jeton.is_empty():
		entetes.append("Authorization: Bearer " + jeton)
	var erreur := requete.request(url_api + chemin, entetes, methode, JSON.stringify(donnees) if methode != HTTPClient.METHOD_GET else "")
	if erreur != OK:
		requete.queue_free()
		derniere_erreur = "Service indisponible. Vous pouvez jouer en invité."
		return echec
	var reponse: Array = await requete.request_completed
	requete.queue_free()
	return _interpreter(int(reponse[0]), int(reponse[1]), _json(reponse[3].get_string_from_utf8()))

func _interpreter(resultat: int, code: int, corps) -> Dictionary:
	var echec := {"ok": false, "donnees": {}, "code": code}
	if resultat != 0 or not corps is Dictionary:
		derniere_erreur = "Service indisponible ou réponse invalide. Vous pouvez jouer en invité."
		return echec
	if code != 200:
		derniere_erreur = str(corps.get("erreur", "Le service a refusé la demande. Réessayez.")).left(300)
		return echec
	derniere_erreur = ""
	return {"ok": true, "donnees": corps, "code": 200}
