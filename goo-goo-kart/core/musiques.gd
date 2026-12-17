## Autoload : fournit les musiques de partie.
##
## Sur le web, les musiques exclues du pack (filtre d’export « Web ») sont servies à côté de
## la page sous un nom à empreinte (outils/optimiser_web.cjs, window.GGK_MUSIQUES). Le menu
## les télécharge en arrière-plan : le premier chargement du site ne les attend pas.
## Ailleurs, ou si la musique est dans le pack, obtenir() répond tout de suite avec load().
extends Node
signal file_videe

## Chemin res:// → adresse absolue du fichier .ogg servi à côté de la page.
var adresses := {}
## Chemin res:// → octets Ogg téléchargés, décodés seulement à la demande.
var octets := {}
## Chemin res:// → rappels en attente du téléchargement.
var attentes := {}
var file: Array[String] = []
var requete: HTTPRequest
var en_cours := ""


func _ready() -> void:
	if not OS.has_feature("web"):
		return
	var manifeste = JSON.parse_string(str(JavaScriptBridge.eval("""JSON.stringify(Object.fromEntries(
		Object.entries(window.GGK_MUSIQUES || {}).map(([c, u]) => [c, new URL(u, location.href).href])))""")))
	if manifeste is Dictionary:
		adresses = manifeste
	requete = HTTPRequest.new()
	requete.request_completed.connect(_recu)
	add_child(requete)


## Appelle rappel(flux) avec la musique, tout de suite si elle est dans le pack.
func obtenir(chemin: String, rappel: Callable) -> void:
	if ResourceLoader.exists(chemin):
		rappel.call(load(chemin))
	elif octets.has(chemin):
		rappel.call(_decoder(chemin))
	elif adresses.has(chemin):
		attentes.get_or_add(chemin, []).append(rappel)
		file.erase(chemin)
		file.push_front(chemin)
		_suivant()
	else:
		push_warning("Musique introuvable : " + chemin)


## Télécharge toutes les musiques servies à part, une à la fois.
func precharger() -> void:
	for chemin: String in adresses:
		# Celle du Konami code n'est téléchargée qu'à la demande : peu de joueurs la verront.
		if not octets.has(chemin) and chemin != en_cours and chemin not in file and not chemin.ends_with("konami.ogg"):
			file.append(chemin)
	_suivant()


func _suivant() -> void:
	if not en_cours.is_empty():
		return
	if not requete or file.is_empty():
		file_videe.emit()
		return
	en_cours = file.pop_front()
	if requete.request(adresses[en_cours]) != OK:
		_recu(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func _recu(resultat: int, code: int, _entetes: PackedStringArray, corps: PackedByteArray) -> void:
	var chemin := en_cours
	en_cours = ""
	if resultat == HTTPRequest.RESULT_SUCCESS and code == 200:
		octets[chemin] = corps
		for rappel: Callable in attentes.get(chemin, []):
			if rappel.is_valid():
				rappel.call(_decoder(chemin))
	else:
		push_warning("Téléchargement de %s impossible (%d, %d)" % [chemin, resultat, code])
	attentes.erase(chemin)
	_suivant()


func _decoder(chemin: String) -> AudioStream:
	preload("res://core/banc.gd").marquer("musique_telechargee")
	if octets[chemin] is PackedByteArray:
		var flux := AudioStreamOggVorbis.load_from_buffer(octets[chemin])
		if flux:
			# Comme l’import des .ogg du dossier ui/musique.
			flux.loop = true
		octets[chemin] = flux
	return octets[chemin]
