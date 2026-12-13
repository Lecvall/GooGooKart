extends SceneTree
## godot --path goo-goo-kart --resolution 1600x1000 -s res://tests/capturer_googoo.gd -- /tmp/captures-googoo

const PISTE := preload("res://modes/course/googoo/googoo.tscn")


func _initialize() -> void:
	capturer.call_deferred()


func capturer() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Fournir le dossier des captures et lancer avec un écran.")
		quit(2)
		return
	var dossier := args[0]
	DirAccess.make_dir_recursive_absolute(dossier)
	var piste := PISTE.instantiate() as Path3D
	root.add_child(piste)
	var variante: Node = piste.get_node("Variante")
	var camera := Camera3D.new()
	camera.fov = 49
	camera.far = 370
	piste.add_child(camera)
	camera.global_position = Vector3(54, 172, 142)
	camera.look_at(Vector3(-4, 0, -4))
	camera.make_current()
	for i in 3:
		var etat: Array = [[1, 0.0, 0.0, false, false, 0.0], [2, 11.0, 11.0, false, false, 0.0],
			[3, 12.0, 45.0, true, true, 3.0]][i]
		variante.appliquer(etat)
		for j in 8:
			await RenderingServer.frame_post_draw
		var chemin := dossier.path_join("tour-%d.png" % (i + 1))
		if root.get_texture().get_image().save_png(chemin) != OK:
			quit(1)
			return
	quit()
