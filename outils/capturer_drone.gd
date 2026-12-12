## Icône d'objet dessinée avec le modèle du drone, sur fond transparent.
## godot --path goo-goo-kart -s ../outils/capturer_drone.gd
extends SceneTree

func _initialize() -> void:
	capturer.call_deferred()

func capturer() -> void:
	var vue := SubViewport.new()
	vue.size = Vector2i(384, 384)
	vue.transparent_bg = true
	vue.own_world_3d = true
	vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vue)
	var lumiere := DirectionalLight3D.new()
	lumiere.rotation_degrees = Vector3(-45, -35, 0)
	lumiere.light_energy = 1.8
	vue.add_child(lumiere)
	var ambiance := WorldEnvironment.new()
	ambiance.environment = Environment.new()
	ambiance.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiance.environment.ambient_light_color = Color.WHITE
	ambiance.environment.ambient_light_energy = .65
	vue.add_child(ambiance)
	var drone := preload("res://effets/margeniol_drone.tscn").instantiate()
	vue.add_child(drone)
	drone.set_process(false)
	var camera := Camera3D.new()
	vue.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.65
	camera.position = Vector3(3.2, 3.7, 4.5)
	camera.look_at(Vector3.ZERO)
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := vue.get_texture().get_image()
	image.resize(96, 96, Image.INTERPOLATE_LANCZOS)
	assert(image.save_webp("res://ui/hud/drone.webp", true) == OK)
	print("Icône du drone enregistrée")
	quit()
