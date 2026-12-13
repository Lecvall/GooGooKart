extends SceneTree
## Depuis la racine du dépôt :
## godot --headless --fixed-fps 60 --path goo-goo-kart -s res://tests/essai_blocus_2.gd -- --mode course --piste res://modes/course/blocus_2/blocus_2.tscn --bots 1

const PISTE := "res://modes/course/blocus_2/blocus_2.tscn"

var erreurs := 0


func _initialize() -> void:
	essayer.call_deferred()


func verifier(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		erreurs += 1


func essayer() -> void:
	seed(441)
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.solo = true
	partie.serveur = true
	root.add_child(partie)
	await physics_frame
	await physics_frame
	if not partie.course or partie.course.chemin != PISTE or partie._bots().size() != 1:
		printerr("Lancer l’essai avec --mode course --piste " + PISTE + " --bots 1")
		quitter(partie, 2)
		return

	var course = partie.course
	var piste: Path3D = course.piste
	var trace := piste.curve
	var haut := trace.get_point_position(8)
	var bas := trace.get_point_position(19)
	var pont := piste.get_world_3d().direct_space_state
	var rayons := [
		PhysicsRayQueryParameters3D.create(haut + Vector3.UP, haut - Vector3.UP, 1),
		PhysicsRayQueryParameters3D.create(bas + Vector3.UP * 3, bas - Vector3.UP, 1),
	]
	for i in rayons.size():
		var touche := pont.intersect_ray(rayons[i])
		var altitude := haut.y if i == 0 else bas.y
		verifier(not touche.is_empty() and absf(touche.position.y - altitude) < 0.1
			and touche.collider.name == &"ChausseeEtPasserelle", "Altitude et collision de chaussée au croisement, niveau %d" % i)
	verifier(course.tours == 3,
		"La scène doit proposer trois tours.")
	verifier(piste.call("_get_configuration_warnings").is_empty(), "La scène doit fournir ses repères Course.")

	# Le bot du jeu doit garder la main sur le kart durant tout le parcours.
	var id: int = partie._bots()[0]
	var kart: Kart = partie.get_node("Karts/" + str(id))
	var passages := {1: [false, false], 2: [false, false], 3: [false, false]}
	var derniers := Vector2i(1, 0)
	var immobile := 0
	var precedent := kart.global_position
	if partie.phase == "depart":
		partie.fin_ms = Time.get_ticks_msec()
	for tick in 24000:
		await physics_frame
		var fiche: Dictionary = course.pilotes.get(id, {})
		if fiche.is_empty() or partie.phase == "depart":
			continue
		var tour: int = fiche.tour
		var position := kart.global_position
		if kart.au_sol:
			for niveau in 2:
				var passage := haut if niveau == 0 else bas
				if position.distance_to(passage) < 2.0 and not passages[tour][niveau]:
					passages[tour][niveau] = true
					print("Tour %d, niveau %d roulé à y=%.2f m" % [tour, niveau, position.y])
		if fiche.temps > 0:
			verifier(fiche.tour == 3 and fiche.porte == 0, "L’arrivée doit être validée à la fin du troisième tour.")
			for t in passages:
				verifier(passages[t] == [true, true], "Deux niveaux à franchir au tour %d." % t)
			print("Blocus 2 · %.1f m · %d portes · trois tours physiques en %.1f s simulées" %
				[trace.get_baked_length(), course.piste.portes.size(), tick / 60.0])
			quitter(partie, int(erreurs > 0))
			return
		var maintenant := Vector2i(tour, fiche.porte)
		if maintenant != derniers:
			print("Tour %d, porte %d, abscisse %.1f m" % [tour, fiche.porte, fiche.abscisse])
			derniers = maintenant
		immobile = immobile + 1 if position.distance_to(precedent) < 0.015 else 0
		precedent = position
		if immobile > 160:
			printerr("Bot bloqué à %s, tour %d, porte %d, abscisse %.2f" % [position, tour, fiche.porte, fiche.abscisse])
			quitter(partie, 1)
			return
	printerr("Le bot n’a pas terminé dans le temps imparti.")
	quitter(partie, 1)


func quitter(partie: Node, code: int) -> void:
	partie.queue_free()
	await process_frame
	await process_frame
	quit(code)
