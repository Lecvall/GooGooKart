extends SceneTree
## nice -n 10 godot --fixed-fps 60 --resolution 1152x648 -s tests/capturer_bot_or.gd -- /var/tmp/ggor

func _initialize() -> void:
	capturer.call_deferred()

func capturer() -> void:
	if OS.get_cmdline_user_args().is_empty() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var dossier := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dossier)
	var grille: Control = load("res://ui/grille_depart.gd").new()
	root.add_child(grille)
	grille.size = root.get_visible_rect().size
	await grille.vitrine.prete
	grille.mode = "Course"
	grille.bot_or = true
	grille.nom_serveur = "La ruée vers l’or"
	grille.creation()
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(dossier.path_join("menu-or.png")) != OK:
		quit(1)
		return
	grille.queue_free()
	await process_frame

	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.joueurs_min = 1
	root.add_child(partie)
	partie.charger_course("res://modes/course/googoo/googoo.tscn", 150)
	partie.course.balade_s = 0
	await physics_frame
	partie.bot_or = true
	partie.remplir_bots(1)
	await physics_frame
	partie.fin_ms = 0
	var kart: Kart = partie.get_node("Karts/-1")
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.fov = 40
	for tick in 240:
		await physics_frame
		camera.position = kart.to_global(Vector3(2.4, 1.45, -3.4))
		camera.look_at(kart.position + Vector3.UP * 0.78)
		if kart.derape and kart.palier >= 1:
			await RenderingServer.frame_post_draw
			var erreur := root.get_texture().get_image().save_png(dossier.path_join("course-or.png"))
			partie.queue_free()
			await process_frame
			await RenderingServer.frame_post_draw
			quit(erreur)
			return
	quit(1)
