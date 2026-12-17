extends SceneTree
## Réenregistrement déterministe, mêmes réglages et vraie physique.
## Arguments : circuit sortie_absolue [--pose] [--file] [--origine fichier_res].
const Trace := preload("res://bots/trace.gd")

func _initialize() -> void:
	lancer.call_deferred()

func lancer() -> void:
	var args := OS.get_cmdline_user_args()
	assert(args.size() >= 2 and args[1].is_absolute_path())
	var circuit := args[0]
	var seconde := "--file" in args
	var pose := "--pose" in args
	var origine := Trace.chemin(circuit, 1000, seconde)
	if "--origine" in args:
		origine = args[args.find("--origine") + 1]
	var source: Resource = load(origine)
	assert(source and not source.secteurs.is_empty())
	seed(441)
	RenderingServer.render_loop_enabled = false
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.joueurs_min = 1
	root.add_child(partie)
	partie.sauvegardes_autorisees = false
	partie.charger_course("res://modes/course/%s/%s.tscn" % [circuit, circuit], 1000, true)
	var course: Node = partie.course
	course.balade_s = 0
	await physics_frame
	partie.bot_or = true
	partie.remplir_bots(0)
	var kart: Kart = partie.get_node("Karts/" + str(partie.id_bot_or))
	partie.places[partie.id_bot_or] = int(seconde)
	partie._commencer(true)
	if pose:
		partie.fin_ms = 0
		for i in 30:
			await physics_frame
			if kart.is_on_floor():
				break
		assert(kart.is_on_floor())
		partie._commencer(true)
	var pilote = kart.commandes
	var trace := Trace.new()
	trace.secteurs = source.secteurs.duplicate()
	trace.profil = source.profil
	pilote.enregistrer = true
	pilote.trace = trace
	for i in 8:
		await physics_frame
	partie.fin_ms = 0
	var compte := [0]
	kart.replace.connect(func(): compte[0] += 1)
	var e: Dictionary = course.pilotes[partie.id_bot_or]
	for tick in 6500:
		await physics_frame
		if e.temps or compte[0] or e.abandon:
			break
	var bon: bool = e.temps > 0 and compte[0] == 0 and trace.portes.size() == course.tours * course.piste.portes.size()
	if bon:
		bon = ResourceSaver.save(trace, args[1], ResourceSaver.FLAG_COMPRESS) == OK
	print("ENREGISTREMENT ", JSON.stringify({"piste": circuit, "pose": pose, "case": int(seconde) + 1,
		"pas": trace.points.size(), "portes": trace.portes.size(), "replacements": compte[0], "valide": bon}))
	partie.queue_free()
	await process_frame
	await process_frame
	quit(0 if bon else 1)
