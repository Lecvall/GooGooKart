extends SceneTree
## Rend une image native depuis la caméra de poursuite, face aux caisses est.

func _initialize() -> void:
	capturer.call_deferred()

func capturer() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1:
		printerr("Indiquer le chemin du PNG après --.")
		quit(1)
		return
	var arene: Node = load("res://arenes/toits/toits.tscn").instantiate()
	root.add_child(arene)
	var kart := load("res://karts/kart.tscn").instantiate() as Kart
	kart.position = Vector3(16, 0.1, 17)
	root.add_child(kart)
	kart.set_physics_process(false)
	var camera := KartCamera.new()
	camera.cible = kart
	root.add_child(camera)
	camera.make_current()
	for i in 12:
		await RenderingServer.frame_post_draw
	var resultat := root.get_texture().get_image().save_png(arguments[0])
	quit(resultat)
