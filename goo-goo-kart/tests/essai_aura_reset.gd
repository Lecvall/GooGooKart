extends SceneTree
## Relance par le vrai point d'entrée Speedrun ; les rampes et la scène sont conservées.
func _initialize() -> void:
	executer.call_deferred()

func executer() -> void:
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	root.add_child(partie)
	partie.set_physics_process(false)
	partie.charger_course("res://modes/course/voie_lardon/voie_lardon.tscn", 300, true, false)
	partie._inscrire_kart(1, "Aura", 0)
	var course = partie.course
	while not course.aura_circuits.termine:
		await physics_frame
	var kart: Kart = partie.get_node("Karts/1")
	kart.set_physics_process(false)
	partie._commencer()
	var rampes: Array = course.aura_circuits.rampes.duplicate()
	for phase in ["balade", "depart", "en_cours", "scores"]:
		partie.phase = phase
		kart.aura.points = 80
		kart.aura.en_vol = true
		kart.aura.figure = true
		kart.aura.retour = 2.0
		kart.turbo_restant = 5
		partie.recommencer_speedrun()
		assert(partie.phase == "depart")
		assert(kart.aura.points == 0 and not kart.aura.en_vol and not kart.aura.figure)
		assert(kart.aura.retour == 0 and kart.aura.touche == INF)
		assert(course.aura_circuits.rampes == rampes)
		print("AURA RESET Speedrun ", phase, " : zéro, figure annulée, rampes conservées")
		await create_timer(0.1).timeout
	partie.queue_free()
	await process_frame
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(0.3).timeout
	quit()
