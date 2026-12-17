extends MultiMeshInstance3D
## Une empreinte par kart proche, réunies en un seul appel de dessin. La
## projection sur le sol et les rampes permet de lire la hauteur du saut.
var karts: Node
var sonde := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1)

func _ready() -> void:
	karts = get_node_or_null("../../Karts")
	if not karts or DisplayServer.get_name() == "headless":
		set_process(false)
		return
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var plan := PlaneMesh.new()
	plan.size = Vector2(1.95, 2.45)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://modes/course/aleatoire/ombres.gdshader")
	plan.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = plan
	multimesh.instance_count = 8
	multimesh.visible_instance_count = 0

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var espace := get_world_3d().direct_space_state
	var nombre := 0
	for kart: Kart in karts.get_children():
		if kart.fantome or not kart.is_visible_in_tree() or kart.global_position.distance_squared_to(camera.global_position) > 2500.0:
			continue
		var t := kart.get_global_transform_interpolated()
		sonde.from = t.origin + Vector3.UP * 0.4
		sonde.to = t.origin + Vector3.DOWN * 3.2
		var sol := espace.intersect_ray(sonde)
		if sol.is_empty() or sol.normal.y < 0.8:
			continue
		var avant := -t.basis.z.slide(sol.normal)
		var pose := Transform3D(Basis.looking_at(avant, sol.normal), sol.position + sol.normal * 0.038)
		var alpha := 0.68 - 0.16 * clampf(t.origin.y - sol.position.y, 0, 3)
		multimesh.set_instance_transform(nombre, global_transform.affine_inverse() * pose)
		multimesh.set_instance_color(nombre, Color(0, 0, 0, alpha))
		nombre += 1
		if nombre >= multimesh.instance_count:
			break
	multimesh.visible_instance_count = nombre
