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
	main._tirage.seed = 12
	main._physics_process(main.PREMIERE_ATTENTE)
	verifier(main._pile == pile and main._cases[main._case] == cible, "Le même tirage choisit la même pile et la même case.")
	for _pas in 6:
		main._physics_process(main._duree)
	await physics_frame
	await physics_frame
	verifier(touche_decor(cible) == main._corps[pile], "Le décor de la grille bloque le passage après la pose.")
	partie.get_node("Arene").reinitialiser_decor()
	await physics_frame
	await physics_frame
	verifier(touche_decor(cible) == null and touche_decor(source) == main._corps[pile], "Une nouvelle manche restaure le muret.")
	partie.queue_free()
	await process_frame
	print("Croupier du casino : %d échec(s)" % echecs)
	quit(int(echecs > 0))
