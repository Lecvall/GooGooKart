extends RefCounted

# Le pair protégé reste en authentification jusqu'à la validation du secret.
# Godot ne lui réplique donc aucun kart pendant cette phase.
static func configurer_serveur(reseau: SceneMultiplayer) -> void:
	if OS.get_environment("GOOGOO_EMPREINTE").is_empty():
		return
	reseau.auth_callback = func(id: int, donnees: PackedByteArray):
		var accepte := donnees.size() <= 512 and verifier(donnees.get_string_from_utf8())
		reseau.send_auth(id, PackedByteArray([1 if accepte else 0]))
		if accepte:
			reseau.complete_auth(id)

static func verifier(secret: String) -> bool:
	var attendu := OS.get_environment("GOOGOO_EMPREINTE")
	return attendu.is_empty() or (OS.get_environment("GOOGOO_SEL") + secret).sha256_text() == attendu

static func configurer_client(reseau: SceneMultiplayer, secret: String, refus: Callable) -> void:
	reseau.auth_callback = func(id: int, donnees: PackedByteArray):
		if donnees == PackedByteArray([1]):
			reseau.complete_auth(id)
		else:
			refus.call("Mot de passe incorrect.")
	reseau.peer_authenticating.connect(func(id: int):
		reseau.send_auth(id, secret.to_utf8_buffer()), CONNECT_ONE_SHOT)
