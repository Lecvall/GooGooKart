extends SceneTree
func _initialize() -> void:
	rendre.call_deferred()
func rendre() -> void:
	var vue := SubViewport.new()
	vue.size = Vector2i(256,256)
	vue.transparent_bg = true
	vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vue)
	var arbre = load("res://assets/decors/arbre_meme/arbre_meme.glb").instantiate()
	vue.add_child(arbre)
	var boite := AABB()
	for mesh in arbre.find_children("*", "MeshInstance3D", true, false):
		boite = boite.merge(mesh.global_transform * mesh.get_aabb())
	var centre: Vector3 = boite.get_center()
	var camera := Camera3D.new()
	vue.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(boite.size.y, boite.size.x) * 1.12
	camera.position = centre + Vector3(0,0,boite.size.length()*2)
	camera.look_at(centre)
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-30,-25,0)
	vue.add_child(soleil)
	var monde := WorldEnvironment.new()
	monde.environment = Environment.new()
	monde.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	monde.environment.ambient_light_color = Color.WHITE
	monde.environment.ambient_light_energy = .7
	vue.add_child(monde)
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	vue.get_texture().get_image().save_png("res://ui/hud/venerarbre.png")
	quit()
