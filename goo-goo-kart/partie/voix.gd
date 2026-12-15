## Lecteurs réservés aux voix enregistrées. Installés seulement avec le HUD local.
extends Node

const MAX_VOIX := 8
const PORTEE := 90.0
const VOMI := ["googoo/vomi-val", "googoo/vomi-val-2", "googoo/vomi-val-3"]
const DJ := ["dj/cri-dl-alpinus", "dj/asmr-dj-alpinus", "dj/asmr-dj-alpinus-2",
	"dj/asmr-dj-alpinus-3", "dj/son-random"]
const LANCEUR := ["vinaigre/vinaigre-lanceur", "vinaigre/vinaigre-lanceur-2"]
const REPLIQUES := ["vinaigre/vinaigre-1", "vinaigre/vinaigre-2", "vinaigre/vinaigre-3",
	"vinaigre/vinaigre-4", "vinaigre/vinaigre-5", "vinaigre/vinaigre-6"]
const FAHHH := ["commun/premier-fahhh", "commun/fahhh"]
const JETONS := ["casino/venerabre-jeton", "casino/venerabre-jeton-2", "casino/venerabre-jeton-3"]
const ORDRES := {
	Kart.OrdreRemy.GAUCHE: "remy/remi-gauche",
	Kart.OrdreRemy.DROITE: "remy/remi-droite",
	Kart.OrdreRemy.FREIN: "remy/remi-recule",
	Kart.OrdreRemy.TOUT_DROIT: "remy/remi-avance",
	Kart.OrdreRemy.ITEM: "remy/remi-item-ou-ulti",
	Kart.OrdreRemy.GOOGOO_TIME: "remy/remi-item-ou-ulti",
}
const MISSILE := "remy/remi-ulti"
const ACCROCHE := "remy/remi-veux-son-gouter"
const CARBO := "carbo/carboman-lanceur"
const GLISSE := "carbo/slide-carboman"
const MARTEAU := "palais/venerabre-marteaux"
const ARBRE := "venerarbre/venerabre-recup-item"

static var pret := false
var lecteurs: Array[AudioStreamPlayer3D] = []
var glisses := {}
@onready var pouvoirs := get_parent().get_node("Pouvoirs")
@onready var moi := multiplayer.get_unique_id()


func _init() -> void:
	name = "Voix"


static func prechauffer() -> void:
	if pret:
		return
	for groupe in [VOMI, DJ, LANCEUR, REPLIQUES, FAHHH, JETONS, ORDRES.values(),
			[MISSILE, ACCROCHE, CARBO, GLISSE, MARTEAU, ARBRE]]:
		for chemin: String in groupe:
			Sons.flux("voix/" + chemin)
	pret = true


func _ready() -> void:
	prechauffer()
	for i in MAX_VOIX:
		lecteurs.append(_lecteur())
	Commandes.voix_enregistrees_changees.connect(_regler_voix)
	pouvoirs.voix_effet.connect(_effet)
	pouvoirs.ordre_donne.connect(_ordre)
	pouvoirs.replique_sbire.connect(func(id: int): _kart(id, REPLIQUES.pick_random()))
	get_parent().get_node("Venerarbre").charge_ramassee.connect(
		func(point: Vector3): _jouer(get_parent(), ARBRE, 0, point))
	set_physics_process(false)


func _regler_voix() -> void:
	if Commandes.voix_enregistrees:
		return
	# Les lecteurs peuvent avoir été reparentés aux karts ou au décor.
	for lecteur in lecteurs:
		if is_instance_valid(lecteur):
			lecteur.stop()
	glisses.clear()
	set_physics_process(false)


func _lecteur() -> AudioStreamPlayer3D:
	var lecteur := AudioStreamPlayer3D.new()
	lecteur.bus = "Voix"
	# Conserver la spatialisation et seulement la pente linéaire de max_distance.
	lecteur.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	lecteur.area_mask = 0
	add_child(lecteur)
	return lecteur


func _jouer(parent: Node3D, chemin: String, db: float, point := Vector3.ZERO) -> AudioStreamPlayer3D:
	if not Commandes.voix_enregistrees or not parent:
		return null
	var camera := get_viewport().get_camera_3d()
	var globale := chemin == ARBRE or chemin == MARTEAU or chemin in JETONS
	if not globale and camera and camera.global_position.distance_to(parent.to_global(point)) >= PORTEE:
		return null
	# Garder deux places pour notre pilote même dans une mêlée.
	var reserve := 0 if parent is Kart and str(parent.name) == str(moi) else 2
	for i in lecteurs.size() - reserve:
		# Un kart déconnecté ou une carte déchargée emporte ses lecteurs.
		if not is_instance_valid(lecteurs[i]):
			lecteurs[i] = _lecteur()
		var lecteur := lecteurs[i]
		if lecteur.playing:
			continue
		if lecteur.get_parent() != parent:
			lecteur.reparent(parent, false)
		lecteur.max_distance = 0.0 if globale else PORTEE
		lecteur.position = point
		lecteur.reset_physics_interpolation()
		lecteur.stream = Sons.flux("voix/" + chemin)
		lecteur.volume_db = db
		lecteur.play()
		return lecteur
	return null


func _kart(id: int, chemin: String, db := 0.0) -> AudioStreamPlayer3D:
	return _jouer(pouvoirs.kart(id), chemin, db + (3 if id == moi else 0))


func _ordre(id: int, ordre: int) -> void:
	# La voix suit Rémy accroché à la victime, comme l'affichage de l'ordre.
	_kart(id, ORDRES[ordre])


func _effet(n: int, fahhh: bool) -> void:
	var e: Dictionary = pouvoirs.effets[n]
	match e.type:
		"flaque": _kart(e.source, VOMI.pick_random())
		"onde": _kart(e.source, DJ.pick_random())
		"missile": _kart(e.source, MISSILE)
		"ordres_remy": _kart(e.cible, ACCROCHE, -6) # Le premier ordre arrive en même temps.
		"leve_pied": _ordre(e.cible, Kart.OrdreRemy.FREIN)
		"sbire": _kart(e.source, LANCEUR.pick_random())
		"carbo":
			_kart(e.source, CARBO)
			var lecteur := _kart(e.source, GLISSE, -4)
			if lecteur:
				glisses[n] = {"lecteur": lecteur, "flux": lecteur.stream, "db": lecteur.volume_db, "gain": 1.0}
				set_physics_process(true)
	if fahhh:
		_kart(e.source, FAHHH.pick_random(), -3)


func _physics_process(delta: float) -> void:
	for n: int in glisses.keys():
		var g: Dictionary = glisses[n]
		if not is_instance_valid(g.lecteur):
			glisses.erase(n)
			continue
		var lecteur: AudioStreamPlayer3D = g.lecteur
		if not lecteur.playing or lecteur.stream != g.flux:
			glisses.erase(n)
			continue
		# Suivre la fin réelle de l'effet, y compris une interruption anticipée.
		if pouvoirs.effets.has(n):
			g.gain = clampf(pouvoirs.effets[n].restant / .18, 0, 1)
		else:
			g.gain = maxf(0, g.gain - delta / .08)
		if g.gain <= 0:
			lecteur.stop()
			glisses.erase(n)
		elif g.gain < 1:
			lecteur.volume_db = g.db + linear_to_db(g.gain)
	set_physics_process(not glisses.is_empty())


func jetons(main: Node3D) -> void:
	_jouer(main, JETONS.pick_random(), 0)


func marteau(tete: Node3D, point: Vector3) -> void:
	_jouer(tete, MARTEAU, 0, point)
