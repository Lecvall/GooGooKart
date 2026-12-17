extends SceneTree
## Cas géométriques : accès fermé avec tablier intact et évacuation ouverte.
## Les poses synthétiques concernent seulement les bots de cette scène de test.

func _initialize() -> void:
	create_timer(10).timeout.connect(func(): quit(2))
	lancer.call_deferred()

func lancer() -> void:
	RenderingServer.render_loop_enabled = false
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.joueurs_min = 1
	root.add_child(partie)
	partie.charger_course("res://modes/course/googoo/googoo.tscn", 1000, true)
	partie.fantomes = true
	partie.remplir_bots(0)
	partie.set_physics_process(false)
	var course: Node = partie.course
	var v: Node3D = course.variante
	partie._commencer(true)
	var cas := 0
	for kart: Kart in partie.get_node("Karts").get_children():
		if kart.get_meta("bot_medaille", "") not in ["or", "argent", "bronze"]:
			continue
		var pilote = kart.commandes
		for phase in [1, 2, 3]:
			for rampe in [0.0, 1.0, 2.0]:
				pilote.reglage.w = rampe
				v.appliquer([phase, 5.0, 0.0, phase == 3, false, 0.0])
				kart.global_position = v.to_global(v.PONT.sample_baked(8))
				var d: float = course.abscisse_kart(kart)
				var cible: Vector3 = v.to_local(pilote.cible(d, 6))
				var chemin: Curve3D = course.piste.curve if phase == 3 else v.PONT
				assert(chemin.get_closest_point(cible).distance_squared_to(cible) < 0.001,
					"Le choix légal du passage doit primer sur le réglage de rampe")
				cas += 1
		# Avant fermeture, un kart déjà engagé peut encore sortir du pont.
		v.appliquer([3, 1.0, 0.0, false, false, 0.0])
		kart.global_position = v.to_global(v.PONT.sample_baked(30))
		var cible: Vector3 = v.to_local(pilote.cible(course.abscisse_kart(kart), 6))
		assert(v.PONT.get_closest_point(cible).distance_squared_to(cible) < 0.001)
		cas += 1
	print("CIBLES_PONT ", cas, " cas légaux, trois pilotes, tablier intact compris")
	partie.queue_free()
	await process_frame
	await process_frame
	quit()
