extends Node
## Le record du compte est rejoué localement, en dehors des concurrents.

const Trace := preload("res://modes/course/trace_course.gd")
const Pilotes := preload("res://karts/pilotes.gd")
const Livrees := preload("res://karts/livrees/joueur.gd")

var course: Node
var pilote: Kart
var compte: Node
var piste: String
var cc: int
var meilleur := {}
var tentative := {}
var lecture: RefCounted
var fantome: Kart
var pas := 0
var requete := 0
var phase := ""

func _ready() -> void:
	piste = course.chemin.get_file().get_basename()
	cc = course.cylindree
	compte = get_node("/root/Compte")
	compte.change.connect(_changer_compte)
	changer_phase(course.partie.phase)
	actualiser_compte()

func _changer_compte() -> void:
	requete += 1
	meilleur = {}
	tentative = {}
	_retirer_fantome()
	actualiser_compte()

func actualiser_compte() -> void:
	if not compte.connecte():
		return
	requete += 1
	var numero := requete
	var pseudo: String = compte.pseudo
	var resultat: Dictionary = await compte.demander(Trace.route(piste, cc, pseudo), HTTPClient.METHOD_GET, {}, true)
	if numero != requete or not compte.connecte() or compte.pseudo != pseudo:
		return
	if resultat.ok:
		meilleur = Trace.decoder_course(resultat.donnees, piste, cc, pseudo)
	elif resultat.code == 404:
		meilleur = {}
	if phase == "depart":
		_preparer_depart()

func changer_phase(nouvelle: String) -> void:
	phase = nouvelle
	if phase == "en_cours":
		pas = 0
		tentative = meilleur
	elif phase == "depart":
		_preparer_depart()
	else:
		_retirer_fantome()
		tentative = {}

func _preparer_depart() -> void:
	_retirer_fantome()
	tentative = meilleur
	if tentative.has("trace") and tentative.passages.size() == course.tours:
		_creer_fantome()

func _physics_process(_delta: float) -> void:
	if phase != "en_cours" or not is_instance_valid(pilote):
		return
	if tentative.is_empty():
		tentative = meilleur
	if tentative.has("trace") and tentative.passages.size() == course.tours:
		if not fantome:
			_creer_fantome()
		if fantome and lecture:
			fantome.visible = pas <= (lecture.nombre() - 1) * Trace.PAS
			if fantome.visible:
				lecture.appliquer(fantome, pas, Engine.physics_ticks_per_second)
	pas += 1

func _creer_fantome() -> void:
	lecture = Trace.depuis(tentative.trace)
	if not lecture or not is_instance_valid(pilote):
		return
	fantome = Kart.new()
	fantome.name = "FantomePersonnel"
	fantome.fantome = true
	fantome.set_meta("record_personnel", true)
	fantome.rejoue = true
	fantome.hide()
	fantome.collision_layer = 0
	fantome.collision_mask = 0
	fantome.piste_gravite = pilote.piste_gravite
	fantome.position = pilote.position
	for i in Pilotes.FICHES.size():
		if Pilotes.id(i) == StringName(tentative.pilote):
			fantome.skin = Pilotes.skin(i)
			break
	var rig := KartRig.new()
	rig.name = "KartRig"
	fantome.add_child(rig)
	Livrees.appliquer_record(fantome, tentative)
	var etiquette := Label3D.new()
	etiquette.text = "Mon record"
	etiquette.font = preload("res://ui/polices/titre.tres")
	etiquette.font_size = 56
	etiquette.pixel_size = 0.0065
	etiquette.modulate = Color("#ffb9fa")
	etiquette.outline_size = 14
	etiquette.outline_modulate = Color("#32122d")
	etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiquette.position.y = 2.95
	fantome.add_child(etiquette)
	add_child(fantome)
	fantome.set_physics_process(false)

func _retirer_fantome() -> void:
	if fantome:
		remove_child(fantome)
		fantome.queue_free()
		fantome = null
	lecture = null

