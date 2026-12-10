extends Node

const PORT := 9080
var pseudo := "Pilote"

func ouvrir_serveur() -> Error:
	var pair := WebSocketMultiplayerPeer.new()
	# Le Pi dispose aussi d'une IPv6 publique. Le MVP écoute en IPv4.
	var erreur := pair.create_server(PORT, "0.0.0.0")
	if erreur == OK:
		multiplayer.multiplayer_peer = pair
		print("Serveur WebSocket sur le port ", PORT)
	return erreur

func rejoindre(adresse: String) -> Error:
	var pair := WebSocketMultiplayerPeer.new()
	var url := adresse.strip_edges()
	if not (url.begins_with("ws://") or url.begins_with("wss://")):
		url = "ws://%s:%d" % [url, PORT]
	var erreur := pair.create_client(url)
	if erreur == OK:
		multiplayer.multiplayer_peer = pair
	return erreur

func fermer() -> void:
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
