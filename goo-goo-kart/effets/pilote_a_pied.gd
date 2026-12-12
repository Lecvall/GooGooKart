## Silhouette à l'échelle du monde, origine entre les semelles, avant sur -Z.
extends Node3D

const TENUE := preload("res://assets/venerarbre/tenue.glb")
const PILOTES := preload("res://karts/pilotes.gd")
const FUSIL := preload("res://effets/fusil_venerarbre.gd")
const PLANCHE := preload("res://assets/pilotes/aleatoire/pilote.png")
const MAIN_DROITE := Vector3(0.155, -0.133, -0.219)

var _tenue := TENUE.instantiate() as Node3D
var _buste: MeshInstance3D
var _bras: MeshInstance3D
var _cuisses: Array[Node3D] = []
var _bottes: Array[Node3D] = []
var _tete := Node3D.new()
var _pixels: Sprite3D
var _fusil := FUSIL.new()
var _coupe := KartSkin.new()
var _pilote := -1
var _pas := 0.0
var _allure := 0.0
var _hausse := 0.0
var _inclinaison_bras := 0.0
var _impact := 0.0


func _init() -> void:
	add_child(_tenue)
	_buste = _tenue.get_node("Buste")
	_bras = _tenue.get_node("Manches")
	for cote in ["G", "D"]:
		var cuisse := _tenue.get_node("Cuisse" + cote) as Node3D
		_cuisses.append(cuisse)
		_bottes.append(cuisse.get_node("Botte" + cote))
	_tete.name = "Tete"
	_buste.add_child(_tete)
	_fusil.name = "Fusil"
	_bras.add_child(_fusil)
	_fusil.position = MAIN_DROITE
	_fusil.configurer(false)


func _ready() -> void:
	if _pilote == -1:
		configurer(0, Color(PILOTES.FICHES[0].combinaison))


func configurer(pilote_id: int, couleur: Color) -> void:
	var indice := pilote_id if PILOTES.valide(pilote_id) else 0
	var fiche: Dictionary = PILOTES.FICHES[indice]
	var combinaison := Color(fiche.combinaison).lerp(couleur, 0.4)
	_coupe.couleurs = {"Tenue": combinaison}
	_coupe.appliquer(_tenue)
	if _pilote == indice:
		return
	_pilote = indice
	for ancienne in _tete.get_children():
		ancienne.free()
	_pixels = null
	if fiche.id == &"aleatoire":
		_pixels = Sprite3D.new()
		_pixels.texture = PLANCHE
		_pixels.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_pixels.pixel_size = 0.0145
		_pixels.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_pixels.region_enabled = true
		_pixels.region_rect = Rect2(22, 3, 52, 38)
		_pixels.position.y = 1.535
		_pixels.rotation.y = PI
		_tete.add_child(_pixels)
		return
	# Les pilotes sculptés construisent Head dès l'instanciation. Les GLB
	# conservent ici aussi leurs accessoires (lunettes, bouteilles, toque).
	var kart := (fiche.modele as PackedScene).instantiate()
	var visage := kart.get_node("Body/Driver/Head") as Node3D
	visage.get_parent().remove_child(visage)
	kart.free()
	visage.position = Vector3.ZERO
	var boite := AABB()
	var morceaux := visage.find_children("*", "MeshInstance3D", true, false)
	if visage is MeshInstance3D:
		morceaux.append(visage)
	for morceau: MeshInstance3D in morceaux:
		var repere := Transform3D.IDENTITY
		var branche: Node3D = morceau
		while branche != visage:
			repere = branche.transform * repere
			branche = branche.get_parent_node_3d()
		var limites := repere * morceau.get_aabb()
		boite = limites if not boite.has_volume() else boite.merge(limites)
	var taille := 0.55 / maxf(boite.size.y, 0.01)
	visage.scale = Vector3.ONE * taille
	visage.position = Vector3(-boite.get_center().x * taille, 1.80 - boite.end.y * taille, 0)
	_tete.add_child(visage)


func animer(vitesse: float, vise: bool, delta: float) -> void:
	var intensite := clampf(absf(vitesse) / 4.0, 0.0, 1.0)
	_allure = move_toward(_allure, intensite, delta * 6.0)
	_hausse = move_toward(_hausse, float(vise), delta * 6.0)
	_pas = fmod(_pas + delta * lerpf(5.5, 10.5, _allure), TAU)
	var foule := sin(_pas) * _allure
	for i in 2:
		var foulee := foule if i == 0 else -foule
		_cuisses[i].rotation.x = foulee * 0.58
		_bottes[i].rotation.x = -maxf(0.0, -foulee) * 0.70
	var rebond := (1.0 - absf(cos(_pas))) * _allure * 0.035
	_buste.position.y = rebond - _hausse * 0.015
	_buste.rotation.z = foule * 0.035
	_bras.position.y = 1.191 + _buste.position.y
	_inclinaison_bras = lerpf(-0.19, 0.065, _hausse) + foule * 0.035
	_impact = move_toward(_impact, 0.0, delta * 7.0)
	_bras.rotation.x = _inclinaison_bras + _impact * 0.12
	_fusil.viser(vise)
	if _pixels and is_inside_tree():
		var camera := get_viewport().get_camera_3d()
		if camera:
			var vue := camera.global_basis.z if camera.projection == Camera3D.PROJECTION_ORTHOGONAL else camera.global_position - _pixels.global_position
			var direction := _tete.global_basis.orthonormalized().inverse() * vue
			var secteur := posmod(roundi(atan2(direction.x, -direction.z) / (PI / 4.0)), 8)
			_pixels.region_rect.position.x = 96 * secteur + 22
			_pixels.rotation.y = PI - secteur * PI / 4.0


func tirer() -> void:
	_impact = 1.0
	_bras.rotation.x = _inclinaison_bras + 0.12
	_fusil.tirer()
