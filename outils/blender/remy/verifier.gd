## Capture du vrai sélecteur, puis du kart local dans l'arène d'essai.
extends SceneTree

var dossier := OS.get_cmdline_user_args()[0]

func _initialize() -> void:
	call_deferred("_essayer")

func _sauver(nom: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))

func _essayer() -> void:
	var menu := load("res://ui/menu.tscn").instantiate() as Node
	root.add_child(menu)
	menu.interface.pilote = 3
	menu.interface.choix_pilote()
	await create_timer(.3).timeout
	await _sauver("vitrine")
	menu.free()
	var partie := load("res://partie/partie.tscn").instantiate() as Node
	partie.serveur = true
	partie.joueurs_min = 1
	root.add_child(partie)
	partie._inscrire_kart(1, "Rémy", 3)
	await create_timer(.8).timeout
	await _sauver("poursuite")
	var precedent := Time.get_ticks_usec()
	var pic := 0
	var pauses := 0
	for i in 120:
		await RenderingServer.frame_post_draw
		var instant := Time.get_ticks_usec()
		var duree := instant - precedent
		pic = maxi(pic, duree)
		pauses += int(duree > 50000)
		precedent = instant
	print("Poursuite sur 120 images : maximum %.2f ms, %d au-dessus de 50 ms" % [pic/1000.,pauses])
	partie.queue_free()
	await process_frame
	await process_frame
	quit()
