## Lance-glands. L'origine se pose dans la paume et le canon pointe vers -Z.
extends Node3D

const MODELE := preload("res://assets/venerarbre/lance_glands.glb")
const BOUCHE := Vector3(0, 0.119, -0.509)
const DUREE_ECLAIR := 0.085

var _arme := Node3D.new()
var _gants: MeshInstance3D
var _eclair := MeshInstance3D.new()
var _fps := false
var _vise := false
var _alignement := 0.0
var _recul := 0.0
var _phase := 0.0
var _amplitude := 0.0
var _temps_eclair := 0.0


func _init() -> void:
	_arme.name = "Arme"
	add_child(_arme)
	var modele := MODELE.instantiate()
	_arme.add_child(modele)
	_gants = modele.get_node("GantsFPS")
	_gants.hide()
	var pointe := PrismMesh.new()
	pointe.size = Vector3(0.13, 0.22, 0.12)
	var lumiere := StandardMaterial3D.new()
	lumiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lumiere.albedo_color = Color("#fff3a8")
	pointe.material = lumiere
	_eclair.name = "Eclair"
	_eclair.mesh = pointe
	_eclair.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eclair.rotation.x = -PI / 2.0
	_eclair.position = BOUCHE + Vector3.FORWARD * 0.1
	_eclair.hide()
	_arme.add_child(_eclair)
	set_process(false)


func configurer(premiere_personne: bool) -> void:
	_fps = premiere_personne
	_gants.visible = _fps
	for piece: MeshInstance3D in _arme.find_children("*", "MeshInstance3D", true, false):
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_poser()


func viser(valeur: bool) -> void:
	if _vise != valeur:
		_vise = valeur
		set_process(true)


func marcher(intensite: float, delta: float) -> void:
	_amplitude = move_toward(_amplitude, intensite, delta * 6.0)
	_phase = fmod(_phase + delta * 9.0 * _amplitude, TAU)
	_poser()


func bouche() -> Vector3:
	return _arme.to_global(BOUCHE)


func tirer() -> void:
	_recul = 1.0
	_temps_eclair = DUREE_ECLAIR
	_eclair.scale = Vector3.ONE
	_eclair.show()
	_poser()
	set_process(true)
	if _fps and "--mesure-visee" in OS.get_cmdline_user_args():
		print("Visée éclair")


func _process(delta: float) -> void:
	_alignement = move_toward(_alignement, float(_vise), delta * 7.5)
	_recul = move_toward(_recul, 0.0, delta * 6.5)
	_temps_eclair = maxf(0.0, _temps_eclair - delta)
	_eclair.visible = _temps_eclair > 0.0
	_eclair.scale = Vector3.ONE * (0.25 + 0.75 * _temps_eclair / DUREE_ECLAIR)
	_poser()
	set_process(_recul > 0.0 or _alignement != float(_vise))


func _poser() -> void:
	# Le parent garde sa place dans la main ou sur le support de la caméra.
	_arme.position = Vector3(-0.235, 0.015, -0.18) * _alignement if _fps else Vector3.ZERO
	if _fps:
		var amplitude := _amplitude * (1.0 - 0.78 * _alignement)
		_arme.position.x += sin(_phase) * 0.012 * amplitude
		_arme.position.y += cos(2 * _phase) * 0.007 * amplitude
		_arme.rotation.y = lerpf(0.29, 0.085, _alignement)
	_arme.position.z += _recul * (0.075 if _fps else 0.027)
	_arme.rotation.x = _recul * (0.105 if _fps else 0.065)
