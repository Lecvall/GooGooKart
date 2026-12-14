extends SceneTree

const PISTE := "res://modes/course/hmigo/hmigo.tscn"

func _initialize() -> void:
	essayer.call_deferred()

func essayer() -> void:
	if "--vues" in OS.get_cmdline_user_args():
		await vues()
		return
	seed(441)
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.solo = true
	partie.serveur = true
	root.add_child(partie)
	await physics_frame
	await physics_frame
	var course = partie.course
	assert(course and course.chemin == PISTE and partie._bots().size() == 1)
	var id = partie._bots()[0]
	var kart: Kart = partie.get_node("Karts/" + str(id))
	print(course.piste.curve.get_baked_length(), " m, ", course.piste.portes.size(), " portes")
	mesurer(course.piste)
	var porte := 0
	var remplacements := [0]
	kart.replace.connect(func(): remplacements[0] += 1)
	for tick in 20000:
		if partie.phase in ["balade", "depart"]:
			partie.fin_ms = Time.get_ticks_msec()
		await physics_frame
		var fiche: Dictionary = course.pilotes.get(id, {})
		if fiche.is_empty() or partie.phase == "depart":
			continue
		if tick % 180 == 0:
			print(tick," ",fiche.porte," ",kart.position)
		if fiche.porte != porte:
			assert(fiche.porte == (porte + 1) % course.piste.portes.size())
			porte = fiche.porte
		if fiche.temps > 0:
			print("%d tours en %.2f s simulées, %d replacements" % [fiche.tour, tick / 60.0, remplacements[0]])
			partie.queue_free()
			await process_frame
			await process_frame
			# Laisser au mixeur le temps réel de libérer les flux Ogg.
			for i in 24:
				OS.delay_msec(8)
				await process_frame
			quit(int(remplacements[0] > 0))
			return
	quit(1)

func vues() -> void:
	var dossier := OS.get_cmdline_user_args()[-1]
	DirAccess.make_dir_recursive_absolute(dossier)
	var piste = load(PISTE).instantiate()
	root.add_child(piste)
	var kart := preload("res://karts/kart.tscn").instantiate() as Kart
	kart.commandes = KartInput.new()
	kart.add_child(kart.commandes)
	piste.add_child(kart)
	var camera := KartCamera.new()
	camera.cible = kart
	piste.add_child(camera)
	camera.make_current()
	var stations := {
		"00-maison": Vector3(10,0,86),
		"01-dehors": Vector3(-14,0,78), "02-facade": Vector3(55,0,61),
		"03-rampe": Vector3(57,6,25), "04-toilettes": Vector3(57,12,-13),
		"05-statue": Vector3(31,12,-114), "06-escalier": Vector3(-57,9,-77),
		"07-banquet": Vector3(-37,0,-16), "08-descente": Vector3(57,-8,-73),
		"09-cave": Vector3(24,-12,-114), "10-cachots": Vector3(-57,-12,-80),
		"11-garage": Vector3(-57,-12,-6)}
	for nom in stations:
		var pose: Transform3D = piste.repere(piste.curve.get_closest_offset(stations[nom]))
		if nom == "00-maison":
			pose.origin.z = 86
			pose = pose.looking_at(Vector3(0,0,0))
		kart.global_transform = pose.translated_local(Vector3(0,0.12,0))
		kart.velocity = Vector3.ZERO
		kart.reset_physics_interpolation()
		kart.replace.emit()
		for f in 6:
			await physics_frame
		await RenderingServer.frame_post_draw
		var chemin := dossier.path_join(nom + ".jpg")
		print(chemin," ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		root.get_texture().get_image().save_jpg(chemin, 0.94)
	quit()

func mesurer(piste) -> void:
	var espace: PhysicsDirectSpaceState3D = piste.get_world_3d().direct_space_state
	var libre := INF
	var minimum := INF
	var bords: Array[Node] = []
	for volume in piste.get_node("Collisions").get_children():
		var taille: Vector3 = volume.shape.size
		if is_equal_approx(taille.x, 0.6) and taille.y >= 6.0:
			bords.append(volume)
	# Les glissières sont émises par paire dans le sens du tour.
	for i in range(0, bords.size(), 2):
		var largeur: float = bords[i].position.distance_to(bords[i+1].position) - 0.6
		minimum = minf(minimum, largeur)
	assert(minimum >= 16 and not bords.is_empty())
	for i in ceili(piste.curve.get_baked_length() * 2):
		var pose: Transform3D = piste.repere(i * 0.5)
		var centre := pose.origin + Vector3.UP
		var couloir := 0.0
		for sens in [-1, 1]:
			var bout: Vector3 = centre + pose.basis.x * 26 * sens
			var mur := espace.intersect_ray(PhysicsRayQueryParameters3D.create(centre, bout, 1))
			assert(not mur.is_empty(), "Glissière manquante à %s" % centre)
			couloir += centre.distance_to(mur.position)
		libre = minf(libre, couloir)
		var sol := espace.intersect_ray(PhysicsRayQueryParameters3D.create(centre, centre - 2*Vector3.UP, 1))
		assert(not sol.is_empty() and absf(sol.position.y - pose.origin.y) < 0.04, "Sol à %s" % centre)
	assert(libre >= 16.0)
	print("Chaussée minimale %.3f m, voie libre minimale mesurée %.2f m" % [minimum, libre])
