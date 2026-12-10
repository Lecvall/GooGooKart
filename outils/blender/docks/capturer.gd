extends SceneTree
## Capture les deux angles en 1280 × 720.
func _initialize() -> void:
	capturer.call_deferred()

func capturer() -> void:
	var docks := load("res://arenes/docks/docks.tscn").instantiate() as Node3D
	root.add_child(docks)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0, 25, 66)
	camera.fov = 49
	camera.look_at(Vector3(0, 2, 0))
	var acteurs := Node3D.new()
	root.add_child(acteurs)
	for repere: Marker3D in get_nodes_in_group("points_cubes"):
		var cube := load("res://partie/cube_bonus.tscn").instantiate() as Node3D
		cube.position = repere.position
		acteurs.add_child(cube)
	for i in 4:
		var kart := load("res://karts/kart.tscn").instantiate() as Kart
		kart.couleur = [Color.CRIMSON, Color.GOLD, Color.SEA_GREEN, Color.MEDIUM_PURPLE][i]
		kart.position = [Vector3(-8,0,15), Vector3(12,0,20), Vector3(-17,0,1), Vector3(7,0,-6)][i]
		kart.rotation.y = 0.8 + i
		acteurs.add_child(kart)
		kart.set_physics_process(false)
	for angle in ["heros", "plan"]:
		if angle == "plan":
			acteurs.hide()
			camera.projection = Camera3D.PROJECTION_ORTHOGONAL
			camera.size = 78
			camera.position = Vector3(0, 110, 0)
			camera.rotation.x = -PI / 2
		for i in 12:
			await RenderingServer.frame_post_draw
		var chemin := OS.get_environment("DOCKS_CAPTURES").path_join(angle + ".png")
		root.get_texture().get_image().save_png(chemin)
	quit()
