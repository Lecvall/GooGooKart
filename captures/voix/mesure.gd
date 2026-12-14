## Capture stéréo du Master après les effets. Voir README.md pour la commande.
extends SceneTree

func _initialize() -> void:
	mesurer.call_deferred()

func mesurer() -> void:
	var dossier := OS.get_cmdline_user_args()[0]
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 4
	AudioServer.add_bus_effect(0, capture)
	print("Hz ", AudioServer.get_mix_rate())
	var mode := OS.get_cmdline_user_args()[1]
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.choisir_arene_initiale("palais")
	root.add_child(partie)
	partie.set_physics_process(false)
	if mode == "course":
		partie.charger_course("res://modes/course/googoo/googoo.tscn")
	await physics_frame
	await physics_frame
	partie._inscrire_kart(-1, "Source", 0)
	var kart = partie.get_node("Pouvoirs").kart(-1)
	kart.set_physics_process(false)
	partie.get_node("Pouvoirs").set_physics_process(false)
	var voix = load("res://partie/voix.gd").new()
	partie.add_child(voix)
	var bruits = load("res://partie/bruitages.gd").new()
	bruits.partie = partie
	partie.add_child(bruits)
	bruits.set_process(false)
	var camera := Camera3D.new()
	partie.add_child(camera)
	camera.make_current()
	partie._demarrer_musique()
	print(partie.musique.stream.resource_path)
	partie.musique.stop()
	for cas in ["musique", "bruit", "voix", "mix", "huit"]:
		for d in [0, 10, 20, 30]:
			if cas in ["musique", "huit"] and d != 0:
				continue
			camera.global_position = kart.global_position + Vector3.BACK * d
			camera.reset_physics_interpolation()
			await create_timer(.15).timeout
			capture.clear_buffer()
			if cas in ["musique", "mix", "huit"]:
				partie.musique.play(8)
			if cas in ["voix", "mix", "huit"]:
				voix.moi = -1 if cas == "huit" else 1
				for i in (8 if cas == "huit" else 1):
					var lecteur = voix._kart(-1, voix.CARBO)
					assert(lecteur)
			if cas in ["bruit", "mix", "huit"]:
				seed(812)
				bruits._sur_effet("carbo", {"source": -1, "cible": -1, "position": kart.global_position}, -5.0)
			await create_timer(1.55).timeout
			partie.musique.stop()
			var sortie := FileAccess.open("%s/%s-%s-%d.raw" % [dossier, mode, cas, d], FileAccess.WRITE)
			assert(capture.get_discarded_frames() == 0)
			sortie.store_buffer(capture.get_buffer(capture.get_frames_available()).to_byte_array())
			sortie.close()
			print(mode, " ", cas, " ", d, " m")
	partie.free()
	await create_timer(.3).timeout
	quit()
