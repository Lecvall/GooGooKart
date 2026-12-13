extends SceneTree

var echecs := 0


func _initialize() -> void:
	essayer.call_deferred()


func verifier(condition: bool, message: String) -> void:
	if not condition:
		echecs += 1
		printerr(message)


func touche_decor(point: Vector3) -> Object:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 4.0, point + Vector3.UP * 0.1, 1)
	return root.world_3d.direct_space_state.intersect_ray(query).get("collider")


func essayer() -> void:
	var partie = (load("res://partie/partie.tscn") as PackedScene).instantiate()
	partie.serveur = true
	partie.choisir_arene_initiale("casino")
	root.add_child(partie)
	partie.set_physics_process(false)
	var main = partie.get_node("Arene/MainCroupier")
	main.set_physics_process(false)
	await physics_frame
	await physics_frame
	verifier(main._corps.size() == 16 and main._cases.size() == 36, "La scène doit fournir 16 piles et 36 cases.")
	for i in main._cases.size():
		verifier(main._case_libre(i), "La case %d doit être libre en début de manche." % (i + 1))

	partie.phase = "en_cours"
	main._tirage.seed = 12
	main._physics_process(main.PREMIERE_ATTENTE)
	var pile: int = main._pile
	if pile < 0:
		quit(1)
		return
	var source: Vector3 = main._sources[pile]
	var cible: Vector3 = main._cases[main._case]
	verifier(touche_decor(source) == main._corps[pile], "La pile bloque le passage avant d’être prise.")
	for _pas in 2:
		main._physics_process(main._duree)
	await physics_frame
	await physics_frame
	verifier(touche_decor(source) == null, "Le passage se libère dès le levage de la pile.")

	partie.phase = "scores"
	main._physics_process(1.0 / 60.0)
	await physics_frame
	await physics_frame
	verifier(touche_decor(source) == main._corps[pile], "Une pile en vol retourne à son emplacement à la fin de la manche.")

	partie.phase = "en_cours"
	partie.get_node("Arene").reinitialiser_decor()
	var karts := {}
	var combat: Node = partie.get_node("Combat")
	var arbre: Node = partie.get_node("Venerarbre")
	combat.set_physics_process(false)
	arbre.set_physics_process(false)
	partie.get_node("Pouvoirs").set_physics_process(false)
	for id in [-101, -102, -103, -104, -105, -106, -107]:
		if not partie._inscrire_kart(id, "Pilote %d" % id, 0):
			printerr("Impossible d’inscrire le pilote d’essai %d." % id)
			quit(1)
			return
		var kart: Kart = partie.get_node("Karts").get_node(str(id))
		kart.set_physics_process(false)
		karts[id] = kart
		kart.global_rotation = Vector3.ZERO
		kart.global_position = main.to_global(cible + Vector3.FORWARD * (4.0 + abs(id + 101) * 2.0))
	for id in [-103, -104]:
		arbre.charges[id] = true
		arbre.activer(id)
		verifier(arbre.est_actif(id), "Le pilote %d doit passer à pied." % id)
	for kart: Kart in karts.values():
		kart.set_physics_process(false)
	if echecs:
		quit(1)
		return
	partie.get_node("Admin").invincibles[-106] = true
	karts[-101].global_position = main.to_global(cible)
	karts[-104].global_position = main.to_global(cible)
	karts[-105].global_position = main.to_global(cible + Vector3.UP * 5.2)
	await physics_frame
	await physics_frame

	main._tirage.seed = 12
	main._physics_process(main.PREMIERE_ATTENTE)
	verifier(main._pile == pile and main._cases[main._case] == cible, "Un kart sur la case ne modifie pas le tirage.")
	if main._visuel:
		var voyant: Node3D = main._visuel.get_node("CaseAnnoncee")
		verifier(voyant.visible and voyant.position.is_equal_approx(cible + Vector3.UP * 0.034),
			"Le voyant annonce la case dès le début du transfert.")
	for _pas in 5:
		main._physics_process(main._duree)
	verifier(main._etape == main.Etape.DESCENTE, "La main amorce la descente malgré le kart.")
	verifier(combat.etats[-101].pv == 100 and touche_decor(cible) == null, "Le survol est sans dégâts et sans collision de pile.")
	karts[-101].global_position = main.to_global(cible + Vector3.RIGHT * 1.8)
	karts[-102].global_position = main.to_global(cible)
	arbre.personnages[-103].global_position = main.to_global(cible)
	karts[-106].global_position = main.to_global(cible)
	karts[-107].global_position = main.to_global(cible + Vector3.LEFT * 1.65)
	await physics_frame
	await physics_frame
	main._physics_process(main._duree * 0.9)
	verifier(combat.etats[-102].pv == 100, "La descente ne blesse pas avant la pose.")
	main._physics_process(main._duree * 0.11)
	await physics_frame
	await physics_frame
	for id in [-102, -103]:
		verifier(combat.etats[id].pv == 0 and combat.etats[id].morts == 1 and combat.etats[id].eliminations == 0,
			"Le pilote %d est éliminé une fois par le décor." % id)
	verifier(not arbre.est_actif(-103), "L’élimination met fin au mode piéton.")
	for id in [-101, -104, -105, -106, -107]:
		verifier(combat.etats[id].pv == 100 and combat.etats[id].morts == 0,
			"Le pilote %d esquive, est hors du volume ou est protégé par le mode admin." % id)
	verifier(touche_decor(cible) == main._corps[pile], "Le décor de la grille bloque le passage après la pose.")
	var choc := KinematicCollision3D.new()
	var approche := Transform3D(Basis.IDENTITY, main.to_global(cible + Vector3.RIGHT * 3.0 + Vector3.UP * 0.1))
	verifier(karts[-101].test_move(approche, Vector3.LEFT * 3.0, choc) and choc.get_collider() == main._corps[pile],
		"Un kart en mouvement bute sur la pile posée.")
	verifier(not main._case_libre(main._case), "La pile posée occupe physiquement la case.")
	if main._visuel:
		verifier(not main._visuel.get_node("CaseAnnoncee").visible, "Le voyant s’éteint à la pose.")
	await create_timer(3.2).timeout
	for id in [-102, -103]:
		verifier(combat.etats[id].pv == 100 and combat.etats[id].morts == 1,
			"Le pilote %d réapparaît avec sa mort comptabilisée." % id)
	partie.get_node("Arene").reinitialiser_decor()
	await physics_frame
	await physics_frame
	verifier(touche_decor(cible) == null and touche_decor(source) == main._corps[pile], "Une nouvelle manche restaure le muret.")
	partie.queue_free()
	await process_frame
	print("Croupier du casino : %d échec(s)" % echecs)
	quit(int(echecs > 0))
