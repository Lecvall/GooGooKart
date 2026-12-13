## Présente le modèle d'origine du pilote et son arme à l'échelle du monde.
extends Node3D

const PILOTES := preload("res://karts/pilotes.gd")
const FUSIL := preload("res://effets/fusil_venerarbre.gd")

var _corps := Node3D.new()
var _fusil := FUSIL.new()
var _pilote := -1
var _pas := 0.0
var _allure := 0.0
var _hausse := 0.0
var _impact := 0.0


func _init() -> void:
	_corps.name = "SkinPilote"
	add_child(_corps)
	_fusil.name = "Fusil"
	add_child(_fusil)
	_fusil.configurer(false)


func _ready() -> void:
	if _pilote == -1:
		configurer(0)


func configurer(pilote_id: int) -> void:
	var indice := pilote_id if PILOTES.valide(pilote_id) else 0
	if _pilote == indice:
		return
	_pilote = indice
	for ancien in _corps.get_children():
		ancien.free()
	var kart := (PILOTES.FICHES[indice].modele as PackedScene).instantiate()
	var pilote := kart.get_node("Body/Driver") as Node3D
	pilote.get_parent().remove_child(pilote)
	kart.free()
	pilote.transform = Transform3D.IDENTITY
	var boite := AABB()
	for morceau: VisualInstance3D in pilote.find_children("*", "VisualInstance3D", true, false):
		var repere := Transform3D.IDENTITY
		var branche: Node3D = morceau
		while branche != pilote:
			repere = branche.transform * repere
			branche = branche.get_parent_node_3d()
		var limites := repere * bornes_visuel(morceau)
		boite = limites if boite == AABB() else boite.merge(limites)
	var taille := 1.75 / maxf(boite.size.y, 0.01)
	pilote.scale = Vector3.ONE * taille
	pilote.position = -Vector3(boite.get_center().x, boite.position.y, boite.get_center().z) * taille
	_corps.add_child(pilote)


static func bornes_visuel(morceau: VisualInstance3D) -> AABB:
	if morceau is Sprite3D:
		var sprite := morceau as Sprite3D
		var cadre := sprite.get_item_rect()
		return AABB(Vector3(cadre.position.x, -cadre.end.y, 0) * sprite.pixel_size,
			Vector3(cadre.size.x, cadre.size.y, 0) * sprite.pixel_size)
	return morceau.get_aabb()


func animer(vitesse: float, vise: bool, delta: float) -> void:
	_allure = move_toward(_allure, clampf(vitesse / 10.0, 0.0, 1.0), delta * 6.0)
	_hausse = move_toward(_hausse, float(vise), delta * 6.0)
	_pas = fmod(_pas + delta * lerpf(5.5, 14.0, _allure), TAU)
	_corps.position.y = absf(sin(_pas)) * _allure * 0.08
	_corps.rotation.z = sin(_pas) * _allure * 0.08
	_impact = move_toward(_impact, 0.0, delta * 7.0)
	_fusil.position = Vector3(0.35, 1.15 + _corps.position.y + _hausse * 0.06, -0.5)
	_fusil.rotation.x = lerpf(-0.19, 0.065, _hausse) + _impact * 0.12
	_fusil.viser(vise)


func tirer() -> void:
	_impact = 1.0
	_fusil.rotation.x += 0.12
	_fusil.tirer()
