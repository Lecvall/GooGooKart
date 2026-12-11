## Joue les bruitages du dossier sons/ : « Sons.jouer("boip") » pour le joueur,
## « Sons.jouer_en("boip", position) » pour un son situé dans l'arène.
extends Node

const VOLUME := -8.0
const VOIX_MAX := 24
## Un même son ne repart pas avant ce délai : huit karts font souvent la même chose ensemble.
const ECART_MS := 60

var _derniers := {}
var _flux := {}

func flux(nom: String) -> AudioStream:
	if not _flux.has(nom):
		_flux[nom] = load("res://sons/%s.ogg" % nom)
	return _flux[nom]

func jouer(nom: String, volume := 0.0, hauteur := 1.0) -> void:
	if _libre(nom):
		_lancer(AudioStreamPlayer.new(), nom, volume, hauteur)

func jouer_en(nom: String, position: Vector3, volume := 0.0, hauteur := 1.0) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_to(position) > 60.0:
		return
	if _libre(nom):
		var lecteur := AudioStreamPlayer3D.new()
		lecteur.position = position
		lecteur.unit_size = 10.0
		# Aucune Area3D ne détourne le son : inutile de les chercher à chaque tick physique.
		lecteur.area_mask = 0
		_lancer(lecteur, nom, volume, hauteur)

func _libre(nom: String) -> bool:
	var maintenant := Time.get_ticks_msec()
	if get_child_count() >= VOIX_MAX or maintenant - _derniers.get(nom, -ECART_MS) < ECART_MS:
		return false
	_derniers[nom] = maintenant
	return true

func _lancer(lecteur: Node, nom: String, volume: float, hauteur: float) -> void:
	lecteur.bus = "Sons"
	lecteur.stream = flux(nom)
	lecteur.volume_db = VOLUME + volume
	# Une hauteur un peu différente à chaque fois évite l'effet mitraillette.
	lecteur.pitch_scale = hauteur * randf_range(0.94, 1.06)
	lecteur.finished.connect(lecteur.queue_free)
	add_child(lecteur)
	lecteur.play()
