extends Node3D
## Un seul MultiMesh de gouttes pour relier visuellement le pilote aux flaques.

var longueur := 7.2
var age := 0.0
var gouttes := MultiMeshInstance3D.new()

func configurer(parametres: Dictionary) -> void:
	longueur = parametres.get("longueur", longueur)

func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 6
	sphere.rings = 3
	sphere.radius = 1
	sphere.height = 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#a5cf38")
	mat.roughness = .4
	sphere.material = mat
	var nuage := MultiMesh.new()
	nuage.transform_format = MultiMesh.TRANSFORM_3D
	nuage.mesh = sphere
	nuage.instance_count = 28
	gouttes.multimesh = nuage
	gouttes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gouttes)
	_process(0)

func _process(delta: float) -> void:
	age += delta
	for i in 28:
		var u := fposmod(age * 2.8 + i / 28.0, 1.0)
		var largeur := .12 + u * .9
		var point := Vector3(sin(i * 5.3) * largeur, .9 * (1 - u) + sin(u * PI) * .85, -u * longueur)
		var taille := (.09 + .08 * sin(i * 1.7)) * minf(1, maxf(0, (.65 - age) * 7))
		gouttes.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(taille, taille, taille * 2)), point))
