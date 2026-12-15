extends "res://tests/essai_aura.gd"
## godot --audio-driver Dummy --path goo-goo-kart --resolution 1280x720 -s res://tests/capturer_aura.gd -- /tmp/aura
var dossier := ""

func executer() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Un affichage est nécessaire pour les captures d'aura.")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	dossier = args[0] if not args.is_empty() else "/tmp/ggk-aura-captures"
	DirAccess.make_dir_recursive_absolute(dossier)
	root.size = Vector2i(1280, 720)
	for circuit in (args.slice(1) if args.size() > 1 else CIRCUITS):
		await capturer(circuit)
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	for i in 8:
		await RenderingServer.frame_post_draw
	print("AURA CAPTURES : ", dossier)
	quit(int(erreurs > 0))

func photo(nom: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	verifier(root.get_texture().get_image().save_png(dossier.path_join(nom + ".png")) == OK, "capture " + nom)

func capturer(circuit: String) -> void:
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	root.add_child(partie)
	partie.set_physics_process(false)
	partie.charger_course("res://modes/course/%s/%s.tscn" % [circuit, circuit], 300, true, false)
	partie.course.set_process(false)
	while not partie.course.aura_circuits.termine:
		await physics_frame
	if partie.course.aura_circuits.rampes.is_empty():
		verifier(false, circuit + " sans rampe")
		partie.queue_free()
		await process_frame
		return
	partie._inscrire_kart(1, "Aura", 0)
	partie.course.balade_s = 0
	# Éviter les accès aux records d'un annuaire externe pendant la capture.
	partie.course.speedrun = false
	partie.course.commencer()
	partie._changer_phase("en_cours", 0)
	partie.course.publier()
	var rampe: Node3D = partie.course.aura_circuits.rampes[0]
	var kart: Kart = partie.get_node("Karts/1")
	var entree := Pedale.new()
	kart.add_child(entree)
	kart.commandes = entree
	kart.set_physics_process(false)
	kart.reapparaitre(rampe.global_transform.translated_local(Vector3(0, 0.1, 7)))
	var camera := Camera3D.new()
	partie.add_child(camera)
	var recul := Vector3(9, 7, 13)
	if circuit == "googoo":
		recul = Vector3(-8, 6, 12)
	elif circuit == "blocus_2":
		recul = Vector3(5, 4, 6)
	camera.global_position = rampe.global_transform * recul
	camera.look_at(rampe.global_transform * Vector3(0, 1, -3))
	camera.make_current()
	for i in 3:
		await process_frame
	await photo(circuit + "-rampe")
	kart.velocity = -rampe.global_basis.z * 26
	kart.set_physics_process(true)
	var figure := false
	for i in 150:
		await physics_frame
		if kart.aura.en_vol and not kart.aura.figure:
			entree.impulsion = true
		if kart.aura.figure and kart.aura.age > kart.aura.duree * 0.35 and not figure:
			figure = true
			kart.set_physics_process(false)
			await photo(circuit + "-figure")
			kart.set_physics_process(true)
		if figure and not kart.aura.en_vol:
			kart.set_physics_process(false)
			await photo(circuit + "-reception")
			break
	verifier(figure and kart.aura.points == 20, circuit + " figure et réception")
	partie.queue_free()
	await process_frame
	await physics_frame
