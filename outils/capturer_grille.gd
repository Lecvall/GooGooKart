extends SceneTree
## Photo du peloton depuis le kart local, pendant le décompte Course.
## godot --path goo-goo-kart --fixed-fps 60 --resolution 900x540 -s ../outils/capturer_grille.gd -- --mode course --piste res://modes/course/blocus_2/blocus_2.tscn --bots 7 --qualite 2 /tmp/grille.png

func _initialize() -> void:
	capturer.call_deferred()

func capturer() -> void:
	seed(511)
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.solo = true
	partie.serveur = true
	root.add_child(partie)
	Input.action_press("p1_vue_arriere")
	for i in 30:
		await physics_frame
		# Le décompte suit l’horloge réelle, y compris pendant une compilation.
		if partie.phase == "depart":
			partie.fin_ms = Time.get_ticks_msec() + 3000
	await RenderingServer.frame_post_draw
	var fichier := OS.get_cmdline_user_args()[-1]
	if partie.phase != "depart" or partie.get_node("Karts").get_child_count() != 8:
		printerr("Décompte à huit karts requis")
		quit(1)
		return
	var erreur := root.get_texture().get_image().save_png(fichier)
	Input.action_release("p1_vue_arriere")
	partie.free()
	for lecteur in root.get_node("Sons").get_children():
		lecteur.stop()
	# Laisser le mixeur libérer les boucles Ogg avant la sortie en --fixed-fps.
	var fin_audio := Time.get_ticks_msec() + 400
	while Time.get_ticks_msec() < fin_audio:
		OS.delay_msec(8)
		await process_frame
	quit(int(erreur != OK))
