extends Node

const AUTH := preload("res://reseau/authentification.gd")
const PORT := 9080
# Les essais de plusieurs worktrees peuvent employer des ports distincts.
var port := int(OS.get_environment("GOOGOO_PORT")) if OS.get_environment("GOOGOO_PORT").is_valid_int() else PORT
var pseudo := "Pilote"

func ouvrir_serveur() -> Error:
	var pair := WebSocketMultiplayerPeer.new()
	# Le Pi dispose aussi d'une IPv6 publique. Le MVP écoute en IPv4.
	AUTH.configurer_serveur(multiplayer)
	var erreur := pair.create_server(port, "127.0.0.1" if OS.has_environment("GOOGOO_NOM") and port != PORT else "0.0.0.0")
	if erreur == OK:
		multiplayer.multiplayer_peer = pair
		print("Serveur WebSocket sur le port ", port)
	return erreur

func rejoindre(adresse: String) -> Error:
	var pair := WebSocketMultiplayerPeer.new()
	var url := adresse.strip_edges()
	if not (url.begins_with("ws://") or url.begins_with("wss://")):
		url = "ws://%s:%d" % [url, port]
	var erreur := pair.create_client(url)
	if erreur == OK:
		multiplayer.multiplayer_peer = pair
	return erreur

func fermer() -> void:
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
