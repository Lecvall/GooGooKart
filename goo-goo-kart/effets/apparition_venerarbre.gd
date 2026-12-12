## Balise persistante. L'origine correspond au sol sous le tronc.
extends Node3D

const CHEMIN_ARBRE := "res://assets/decors/arbre_meme/arbre_meme.glb"
const BALISE := preload("res://assets/venerarbre/balise.glb")
const COLONNE := preload("res://assets/venerarbre/colonne.gdshader")
const NOMBRE_ETINCELLES := 12

var _arbre: Node3D
var _balise := BALISE.instantiate() as Node3D
var _sceau: Node3D
var _graine: Node3D
var _colonne := MeshInstance3D.new()
var _etincelles := MultiMeshInstance3D.new()
var _present := false
var _ouverture := 0.0
var _temps := 0.0


func _init() -> void:
	# Le préréglage du serveur dédié exclut le modèle de décor.
	if OS.has_feature("dedicated_server"):
		_arbre = Node3D.new()
	else:
		_arbre = (load(CHEMIN_ARBRE) as PackedScene).instantiate()
	_arbre.name = "Arbre"
	add_child(_arbre)
	_arbre.scale = Vector3.ONE * 0.64
	add_child(_balise)
	_sceau = _balise.get_node("Sceau")
	_graine = _balise.get_node("Graine")
	var volume := CylinderMesh.new()
	volume.bottom_radius = 0.38
	volume.top_radius = 0.7
	volume.height = 13.0
	volume.radial_segments = 12
	volume.rings = 0
	volume.cap_top = false
	volume.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = COLONNE
	volume.material = mat
	_colonne.mesh = volume
	_colonne.name = "Colonne"
	add_child(_colonne)
	var lueur := StandardMaterial3D.new()
	lueur.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lueur.albedo_color = Color("#ffde89")
	var diamant := SphereMesh.new()
	diamant.radial_segments = 4
	diamant.rings = 1
	diamant.radius = 0.068
	diamant.height = 0.24
	diamant.material = lueur
	var lot := MultiMesh.new()
	lot.transform_format = MultiMesh.TRANSFORM_3D
	lot.mesh = diamant
	lot.instance_count = NOMBRE_ETINCELLES
	lot.custom_aabb = AABB(Vector3(-2.5, -0.5, -2.5), Vector3(5, 6, 5))
	_etincelles.name = "Etincelles"
	_etincelles.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_etincelles.multimesh = lot
	_etincelles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_etincelles)
	for partie: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		partie.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()
	set_process(false)


func afficher(present: bool) -> void:
	if _present == present:
		return
	_present = present
	if present:
		_poser()
		show()
	set_process(true)


func _process(delta: float) -> void:
	_temps = fmod(_temps + delta, 4096.0)
	_ouverture = move_toward(_ouverture, float(_present), delta * (2.1 if _present else 3.2))
	if not _present and _ouverture == 0.0:
		hide()
		set_process(false)
		return
	_poser()


func _poser() -> void:
	var t := smoothstep(0.0, 1.0, _ouverture)
	var rayon := maxf(t, 0.001)
	var pousse := t + sin(t * PI) * 0.24
	_arbre.scale = Vector3(0.64 * rayon, 0.64 * maxf(pousse, 0.001), 0.64 * rayon)
	_sceau.scale = Vector3.ONE * maxf(0.001, 1.0 - pow(1.0 - t, 3.0))
	_sceau.rotation.y = _temps * 0.14
	_colonne.scale = Vector3(rayon, rayon, rayon)
	_colonne.position.y = 6.5 * rayon
	_graine.scale = Vector3.ONE * rayon
	_graine.position.y = (8.2 + sin(_temps * 2.0) * 0.14) * rayon
	_graine.rotation.y = _temps * 0.9
	for i in NOMBRE_ETINCELLES:
		var phase := fposmod(_temps * 0.36 + i * 0.618, 1.0)
		var angle := i * 2.4 + phase * 1.7
		var distance := lerpf(2.15, 0.80, phase) * rayon
		var point := Vector3(cos(angle) * distance, (0.13 + phase * 4.65) * rayon, sin(angle) * distance)
		var taille := maxf(0.001, sin(phase * PI) * rayon)
		_etincelles.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * taille), point))
