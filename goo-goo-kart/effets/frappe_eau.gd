## Bouteille à ailettes et éclaboussure de bulles, maillages légers pour le web.
extends Node3D
@export var explosion := false
var age := 0.0
var bulles: Array[Node3D] = []
var anneau: MeshInstance3D
var rayon := 4.0

func demarrer(parametres: Dictionary) -> void:
	if explosion:
		rayon = parametres.get("rayon", 4.0)
	elif parametres.get("marque_course", false):
		var cercle := preload("res://effets/zone_sol.gd").new(Color("#ff593a"))
		add_child(cercle)
		cercle.actualiser(parametres.destination, parametres.rayon, global_basis.y)


func materiau(couleur: Color, brillant := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur
	m.roughness = .18 if brillant else .65
	m.metallic = .15 if brillant else 0
	return m

func piece(mesh: Mesh, position_piece: Vector3, couleur: Color) -> MeshInstance3D:
	var v := MeshInstance3D.new()
	v.mesh = mesh
	v.position = position_piece
	v.material_override = materiau(couleur, true)
	add_child(v)
	return v

func cylindre(rayon: float, haut: float, bas: float, hauteur: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = rayon * haut
	m.bottom_radius = rayon * bas
	m.height = hauteur
	m.radial_segments = 12
	return m

func _ready() -> void:
	if explosion:
		var tore := TorusMesh.new()
		tore.inner_radius = .85
		tore.outer_radius = 1.0
		anneau = piece(tore, Vector3.UP * .1, Color("#a8f4ff"))
		for i in 28:
			var boule := SphereMesh.new()
			boule.radius = .17 + (i % 4) * .055
			boule.height = boule.radius * 2
			boule.radial_segments = 10
			boule.rings = 5
			var v := piece(boule, Vector3.ZERO, [Color("#4cc7f5"), Color("#a7f5ff"), Color("#ecffff")][i % 3])
			bulles.append(v)
	else:
		# Le bouchon rouge pointe vers le sol, les ailettes olive restent au-dessus.
		piece(cylindre(.32, 1, 1, 1.15), Vector3.ZERO, Color("#58bced"))
		piece(cylindre(.32, 1, .4, .28), Vector3(0, -.71, 0), Color("#a6efff"))
		piece(cylindre(.15, 1, 1, .22), Vector3(0, -.95, 0), Color("#e55345"))
		piece(cylindre(.33, 1, 1, .42), Vector3(0, .03, 0), Color("#fff4d3"))
		for i in 3:
			var boite := BoxMesh.new()
			boite.size = Vector3(.1, .55, 1.05)
			var ailette := piece(boite, Vector3(0, .57, 0), Color("#626c3c"))
			ailette.rotation.y = TAU * i / 3
		var etiquette := Label3D.new()
		etiquette.text = "EAU"
		etiquette.font_size = 40
		etiquette.pixel_size = .006
		etiquette.position = Vector3(0, .02, .337)
		etiquette.modulate = Color("#125c89")
		add_child(etiquette)

func _process(delta: float) -> void:
	age += delta
	if not explosion:
		rotate_object_local(Vector3.UP, delta * 2.5)
		return
	var u := clampf(age / .8, 0, 1)
	anneau.scale = Vector3.ONE * maxf(.01, rayon * sqrt(u))
	anneau.scale.y = maxf(.01, 1 - u)
	for i in bulles.size():
		var angle := i * 2.39996
		var distance := (2.1 + (i % 5) * .36) * sqrt(u) * rayon / 4.0
		bulles[i].position = Vector3(cos(angle) * distance, .2 + sin(u * PI) * (1 + (i % 4) * .55), sin(angle) * distance)
		bulles[i].scale = Vector3.ONE * maxf(.01, 1 - pow(u, 3))
