extends SceneTree
## Parcours natif --solo --fantomes ; aucun pilote n'est injecté dans ce banc.
var replacements := {"or": 0, "argent": 0, "bronze": 0}

func _initialize() -> void:
	create_timer(310).timeout.connect(func(): quit(2))
	lancer.call_deferred()

func lancer() -> void:
	seed(441)
	RenderingServer.render_loop_enabled = false
	var args := OS.get_cmdline_user_args()
	var reel := "--reel-trio" in args
	var relance := "--relance-trio" in args
	var partie: Node
	if reel:
		change_scene_to_file("res://bots/demarrage.tscn")
		while not root.has_node("Accueil/Partie"):
			await process_frame
		partie = root.get_node("Accueil/Partie")
	else:
		# Les mesures accélérées chargent directement la partie native.
		# Le préchauffage graphique du menu utilise des tâches de fond qui
		# n'ont pas le temps de finir dans une course accélérée.
		partie = load("res://partie/partie.tscn").instantiate()
		partie.serveur = true
		partie.solo = true
		root.add_child(partie)
	while partie.phase not in ["balade", "depart"]:
		await physics_frame
	if partie.phase == "balade":
		partie.course.basculer_pret()
	while partie.phase != "depart":
		await physics_frame
	var course: Node = partie.course
	var karts := {}
	var fiches := {}
	for kart: Kart in partie.get_node("Karts").get_children():
		if not kart.fantome:
			continue
		var medaille: String = kart.get_meta("bot_medaille", "")
		assert(medaille in ["or", "argent", "bronze"])
		assert(not karts.has(medaille))
		karts[medaille] = kart
	assert(karts.size() == 3 and course.speedrun and course.cylindree == 1000)
	assert(partie.get_node("Karts").get_child_count() == 4)
	if relance:
		partie.fin_ms = 0
		for i in 30:
			await physics_frame
		assert(course.peut_recommencer())
		course.demander_recommencer()
		assert(partie.phase == "depart")
	for medaille: String in karts:
		var kart: Kart = karts[medaille]
		assert(kart.velocity == Vector3.ZERO and kart.collision_mask == 1)
		assert(kart.global_position.is_equal_approx(course.piste.grille[0].global_position))
		kart.replace.connect(func(): replacements[medaille] += 1)
		fiches[medaille] = course.pilotes[int(str(kart.name))]
	if not reel:
		partie.fin_ms = 0
	var portes := {"or": 0, "argent": 0, "bronze": 0}
	var chronos := {}
	var gaz_premier := {}
	var passages := {}
	var total: int = course.tours * course.piste.portes.size()
	var progression_valide := true
	var tick := -1
	while tick < 18000 and chronos.size() < 3:
		await physics_frame
		if partie.phase == "depart":
			continue
		tick += 1
		for medaille: String in karts:
			var kart: Kart = karts[medaille]
			var e: Dictionary = fiches[medaille]
			if tick == 1:
				gaz_premier[medaille] = kart.commandes.gaz
			var secteur: int = total if e.temps else (e.tour - 1) * course.piste.portes.size() + e.porte
			if secteur != portes[medaille] and secteur != portes[medaille] + 1:
				progression_valide = false
			portes[medaille] = secteur
			if not chronos.has(medaille) and e.temps:
				chronos[medaille] = {"ms": e.temps, "pas": tick, "simulation_ms": roundi(tick * 1000.0 / 60)}
				passages[medaille] = e.passages
		if partie.phase == "scores" and chronos.size() < 3:
			break
	var valide := chronos.size() == 3 and progression_valide
	if valide:
		valide = chronos.or.pas * 1.08 < chronos.argent.pas and chronos.argent.pas * 1.08 < chronos.bronze.pas
	for medaille: String in karts:
		valide = valide and replacements[medaille] == 0 and portes[medaille] == total and not fiches[medaille].abandon
		if medaille != "or":
			valide = valide and gaz_premier.get(medaille, 0) > 0
		if chronos.has(medaille):
			valide = valide and passages[medaille].size() == course.tours and passages[medaille][-1] == chronos[medaille].ms
			if reel:
				valide = valide and absi(chronos[medaille].ms - chronos[medaille].simulation_ms) <= 100
	print("TRIO ", JSON.stringify({"piste": course.chemin.get_file().get_basename(),
		"reel": reel, "relance": relance, "chronos": chronos, "portes": portes,
		"total_portes": total, "replacements": replacements, "gaz_premier": gaz_premier,
		"passages_ms": passages, "valide": valide}))
	multiplayer_poll = false
	for lecteur in root.find_children("*", "AudioStreamPlayer", true, false) + root.find_children("*", "AudioStreamPlayer3D", true, false):
		lecteur.stop()
		lecteur.stream = null
	if reel:
		current_scene.queue_free()
	else:
		partie.queue_free()
	await process_frame
	await process_frame
	root.multiplayer.multiplayer_peer.close()
	root.multiplayer.auth_callback = Callable()
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(2.5).timeout
	# Le mixeur audio reste en temps réel, même avec --fixed-fps.
	if not reel:
		OS.delay_msec(100)
		await process_frame
	quit(0 if valide else 1)
