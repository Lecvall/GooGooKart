extends RefCounted

const VERSION := "res://reseau/version.json"
const NOUVELLE_VERSION := "Nouvelle version disponible, recharge la page"

static func identifiant() -> String:
	# Réservé au binaire éditeur pour les essais de compatibilité sur loopback.
	if OS.has_feature("editor") and OS.has_environment("GOOGOO_VERSION_TEST"):
		return OS.get_environment("GOOGOO_VERSION_TEST")
	var contenu = JSON.parse_string(FileAccess.get_file_as_string(VERSION))
	return str(contenu.get("build", "inconnue")) if contenu is Dictionary else "inconnue"

static func refus_authentification(donnees: Variant) -> String:
	if not donnees is Dictionary or donnees.get("build", "") != identifiant():
		return NOUVELLE_VERSION
	return "" if verifier(str(donnees.get("secret", ""))) else "Mot de passe incorrect."

# Le pair reste en authentification jusqu'à validation du build et du secret.
# Aucune scène et aucun RPC de gameplay n'arrivent à un ancien client.
static func configurer_serveur(reseau: SceneMultiplayer) -> void:
	reseau.auth_callback = func(id: int, donnees: PackedByteArray):
		var contenu = JSON.parse_string(donnees.get_string_from_utf8()) if donnees.size() <= 1024 else null
		var motif := refus_authentification(contenu)
		reseau.send_auth(id, JSON.stringify({"motif": motif}).to_utf8_buffer())
		if motif.is_empty():
			reseau.complete_auth(id)
		else:
			print("Connexion refusée : ", motif)

static func verifier(secret: String) -> bool:
	var attendu := OS.get_environment("GOOGOO_EMPREINTE")
	return attendu.is_empty() or (OS.get_environment("GOOGOO_SEL") + secret).sha256_text() == attendu

static func configurer_client(reseau: SceneMultiplayer, secret: String, refus: Callable) -> void:
	reseau.auth_callback = func(id: int, donnees: PackedByteArray):
		var reponse = JSON.parse_string(donnees.get_string_from_utf8())
		if reponse is Dictionary and reponse.get("motif", "invalide") == "":
			reseau.complete_auth(id)
		else:
			refus.call(str(reponse.get("motif", NOUVELLE_VERSION)) if reponse is Dictionary else NOUVELLE_VERSION)
	reseau.peer_authenticating.connect(func(id: int):
		reseau.send_auth(id, JSON.stringify({"build": identifiant(), "secret": secret}).to_utf8_buffer()), CONNECT_ONE_SHOT)
