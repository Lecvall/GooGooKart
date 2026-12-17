## Aperçu vivant : vrais modèles et matériaux, sans simulation de conduite.
extends SubViewportContainer

const PILOTES := preload("res://karts/pilotes.gd")
var vue := SubViewport.new()
var modele: Node3D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	vue.transparent_bg = true
	vue.own_world_3d = true
	vue.handle_input_locally = false
	vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vue)
	var camera := Camera3D.new()
	vue.add_child(camera)
	camera.set_perspective(26, 0.05, 100)
	camera.position = Vector3(-3.55, 2.06, -4.5)
	camera.look_at(Vector3(0, 0.54, 0))
	var environnement := Environment.new()
	environnement.background_mode = Environment.BG_CLEAR_COLOR
	environnement.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environnement.ambient_light_color = Color("f0f7ff")
	environnement.ambient_light_energy = 0.44
	camera.environment = environnement
	_lumiere(Vector3(3, 5, -4), 0.94, Color("fff1dd"))
	_lumiere(Vector3(-5, 2, -3), 0.43, Color("d4ecff"))
	_lumiere(Vector3(1, 3, 4), 1.22, Color("fff6e2"))
	_disque(1.13, 1.10, -0.165, -0.138, "111c21")
	_disque(1.17, 1.13, -0.138, -0.115, "263c40")
	_disque(1.17, 1.17, -0.115, -0.064, "14252a")
	_disque(1.17, 1.17, -0.064, -0.052, "d6ff4b")
	_disque(1.17, 1.17, -0.052, -0.03, "223539")
	_disque(1.14, 1.17, -0.03, -0.006, "4b6061")
	var dessus := _disque(1.14, 1.14, -0.006, 0, "162320")
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://ui/refonte/selections/plateau.gdshader")
	dessus.material_override = surface

func _lumiere(point: Vector3, energie: float, couleur: Color) -> void:
	var source := DirectionalLight3D.new()
	vue.add_child(source)
	source.position = point
	source.look_at(Vector3.ZERO)
	source.light_energy = energie
	source.light_color = couleur

func _disque(haut: float, bas: float, y1: float, y2: float, couleur: String) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = haut
	mesh.bottom_radius = bas
	mesh.height = y2 - y1
	mesh.radial_segments = 128
	n.mesh = mesh
	n.position.y = (y1 + y2) * 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(couleur)
	mat.roughness = 0.5
	mat.metallic = 0.25
	n.material_override = mat
	vue.add_child(n)
	return n

func afficher(indice: int, apparence := "standard") -> void:
	if modele:
		vue.remove_child(modele)
		modele.queue_free()
	var skin: KartSkin = PILOTES.skin(indice)
	if apparence == "standard":
		skin.couleurs["Paint"] = Color("#007a68")
	modele = skin.instancier()
	modele.position.y = -0.001
	vue.add_child(modele)
	if apparence == "or":
		for piece: MeshInstance3D in modele.get_node("Body").find_children("*", "MeshInstance3D", true, false):
			for surface in piece.mesh.get_surface_count():
				piece.set_surface_override_material(surface, preload("res://karts/or.tres"))
	else:
		preload("res://karts/livrees/selection.gd").appliquer(modele, apparence)
