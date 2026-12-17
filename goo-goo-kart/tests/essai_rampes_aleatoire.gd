extends "res://tests/essai_aura.gd"

## Réutilise les essais de réception ordinaires et ceux à pleine aura + turbo.
func executer() -> void:
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	root.add_child(partie)
	partie.set_physics_process(false)
	partie.charger_course("res://modes/course/aleatoire/aleatoire.tscn", 300, false, false)
	while not partie.course.aura_circuits.termine:
		await physics_frame
	partie.phase = "en_cours"
	var rampes: Array = partie.course.aura_circuits.rampes
	verifier(rampes.size() == 4, "Quatre tremplins sur les lignes droites")
	var kart := load("res://karts/kart_reseau.tscn").instantiate() as Kart
	kart.name = "-101"
	kart.en_course = true
	var entree := Pedale.new()
	kart.add_child(entree)
	kart.commandes = entree
	partie.get_node("Karts").add_child(kart)
	kart.set_physics_process(false)
	for rampe in rampes:
		for cc in [300, 500, 1000]:
			for points in [20, 100]:
				await rouler(kart, rampe, entree, true, "aleatoire", cc, points)
				var pose: Transform3D = partie.course.piste.repere(partie.course.abscisse(kart.position))
				var reception := pose.affine_inverse() * kart.position
				verifier(kart.au_sol and absf(reception.x) < 1.0, "Réception centrée à %d m" % rampe.distance)
		await rouler(kart, rampe, entree, false, "aleatoire", 300)
	kart.free()
	partie.queue_free()
	await process_frame
	await physics_frame
	print("Rampes du Grand Tirage · %d vérifications, %d erreur(s)" % [compteur, erreurs])
	quit(int(erreurs > 0))
