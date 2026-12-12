extends RefCounted

const VERSION := "res://reseau/version.json"
const NOUVELLE_VERSION := "Nouvelle version disponible, recharge la page"

## SHA-256 d'une liste de fichiers vide : aucune source lisible.
const BUILD_VIDE := "e3b0c44298fc1c149afb"

static var build_editeur := ""

static func identifiant() -> String:
	# Réservé au binaire éditeur pour les essais de compatibilité sur loopback.
	if OS.has_feature("editor") and OS.has_environment("GOOGOO_VERSION_TEST"):
		return OS.get_environment("GOOGOO_VERSION_TEST")
	# Le serveur du Pi lance le binaire éditeur avec --main-pack : il doit lire
	# version.json comme les exports, car le pack ne contient pas les sources.
	if OS.has_feature("editor") and not "--main-pack" in OS.get_cmdline_args():
		if build_editeur.is_empty():
			build_editeur = calculer_build()
		if build_editeur != BUILD_VIDE:
			return build_editeur
	var contenu = JSON.parse_string(FileAccess.get_file_as_string(VERSION))
	return str(contenu.get("build", "inconnue")) if contenu is Dictionary else "inconnue"

# SHA-256 : chemins relatifs UTF-8 triés, NUL, octets du fichier, NUL.
# Conserver cet algorithme identique à outils/generer_version.py.
static func calculer_build(racine := "res://") -> String:
	var fichiers: Array[String] = []
	_lister_fichiers(racine, "", fichiers)
	fichiers.sort()
	var empreinte := HashingContext.new()
	empreinte.start(HashingContext.HASH_SHA256)
	for relatif in fichiers:
		empreinte.update(relatif.to_utf8_buffer())
		empreinte.update(PackedByteArray([0]))
		empreinte.update(FileAccess.get_file_as_bytes(racine.path_join(relatif)))
		empreinte.update(PackedByteArray([0]))
	return empreinte.finish().hex_encode().left(20)

static func _lister_fichiers(racine: String, relatif: String, fichiers: Array[String]) -> void:
	var dossier := DirAccess.open(racine.path_join(relatif))
	dossier.include_hidden = true
	for nom in dossier.get_directories():
		if relatif.is_empty() and nom in [".godot", "tests"]:
			continue
		_lister_fichiers(racine, relatif.path_join(nom), fichiers)
	for nom in dossier.get_files():
		if nom.get_extension() in ["gd", "tscn", "tres"]:
			fichiers.append(relatif.path_join(nom))

static func message_version(build_client: String, build_serveur: String, web := OS.has_feature("web")) -> String:
	if web:
		return NOUVELLE_VERSION
	return "Version différente du serveur (toi : %s, serveur : %s). Mets à jour le jeu." % [build_client.left(8), build_serveur.left(8)]

static func refus_authentification(donnees: Variant) -> String:
	if not donnees is Dictionary or donnees.get("build", "") != identifiant():
		return message_version(str(donnees.get("build", "inconnue")) if donnees is Dictionary else "inconnue", identifiant(), false)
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

static func configurer_client(reseau: SceneMultiplayer, secret: String, refus: Callable, build_serveur := "inconnue") -> void:
	reseau.auth_callback = func(id: int, donnees: PackedByteArray):
		var reponse = JSON.parse_string(donnees.get_string_from_utf8())
		if reponse is Dictionary and reponse.get("motif", "invalide") == "":
			reseau.complete_auth(id)
		else:
			var motif := str(reponse.get("motif", NOUVELLE_VERSION)) if reponse is Dictionary else NOUVELLE_VERSION
			if OS.has_feature("web") and motif.begins_with("Version différente du serveur"):
				motif = NOUVELLE_VERSION
			if motif == NOUVELLE_VERSION:
				motif = message_version(identifiant(), build_serveur)
			refus.call(motif)
	reseau.peer_authenticating.connect(func(id: int):
		reseau.send_auth(id, JSON.stringify({"build": identifiant(), "secret": secret}).to_utf8_buffer()), CONNECT_ONE_SHOT)
