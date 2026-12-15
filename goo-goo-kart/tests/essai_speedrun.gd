extends SceneTree
## Lancé par outils/essai_speedrun.py avec un annuaire temporaire.
var captures := OS.get_environment("GGK_CAPTURES")

func _initialize() -> void:
	_essayer.call_deferred()

func _photo(nom: String) -> void:
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(captures.path_join(nom + ".png")) == OK)

# Trajectoire déterministe sur la ligne centrale, en passant toutes les portes.
static func _rouler(course: Node, id: int, pas_ms := 24) -> void:
	var pilote: Dictionary = course.pilotes[id]
	var piste: Path3D = course.piste
	var d: float = piste.distance_depart(course.partie.places[id])
	var instant: int = course.debut
	while d < piste.curve.get_baked_length() * course.tours + 3 and not pilote.temps:
		d += 0.6
		instant += pas_ms
		var point: Transform3D = piste.repere(d)
		course.mesurer(pilote,piste.to_global(point * (Vector3.UP * 0.5)),instant)
	assert(pilote.temps > 0)

func _essayer() -> void:
	root.get_node("Reseau").pseudo = "Camille"
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.solo = true
	partie.pilote_solo = 2
	root.add_child(partie)
	partie.set_physics_process(false)
	await process_frame
	await preload("res://tests/compte_essai.gd").identifier(partie)
	var course = partie.course
	var piste_id: String = course.chemin.get_file().get_basename()
	assert(course.speedrun and partie.get_node("Cubes").cubes.is_empty())
	partie._commencer()
	assert(partie.phase == "depart")
	partie.fin_ms = 0
	course.avancer()
	assert(partie.phase == "en_cours" and not partie.get_node("Combat").donner_arme(1))
	course.replacer(course.pilotes[1])
	if captures:
		Input.action_press("p1_accelerer")
		await _photo("chrono")
		Input.action_release("p1_accelerer")
	else:
		assert(partie.id_bot_or == -1)
		_rouler(course,-1)
		_rouler(course,-2)
	_rouler(course,1)
	course.avancer()
	assert(partie.phase == "scores")
	var limite := Time.get_ticks_msec() + 6000
	while course.bilan.is_empty() and Time.get_ticks_msec() < limite:
		await process_frame
	if OS.get_environment("GGK_TICKET").is_empty():
		assert(course.bilan.get("invite") and not course.bilan.has("erreur"))
		load("res://modes/course/affichage.gd").actualiser(partie.hud, partie, {"alerte":""})
		assert(partie.hud.get_node("%Titre").text.contains("Invité : temps non enregistré"))
		assert(not partie.hud.get_node("%Titre").text.contains("indisponible"))
		partie._commencer()
		assert(course.bilan.is_empty() and course.reference.is_empty())
		partie.free()
		for lecteur in root.get_node("Sons").get_children():
			lecteur.queue_free()
		await create_timer(2.5).timeout
		print("Speedrun invité terminé, bilan clair et relance sans sauvegarde")
		quit()
		return
	assert(course.bilan.get("record") and course.bilan.top.size() == (10 if captures else 1))
	print("Speedrun enregistré ", JSON.stringify(course.bilan))
	if captures:
		await _photo("arrivee")
	var total: int = course.bilan.temps
	partie._commencer()
	limite = Time.get_ticks_msec() + 6000
	while course.reference.is_empty() and Time.get_ticks_msec() < limite:
		await process_frame
	assert(course.reference.back() == total)
	partie.get_node("Karts/1/Pseudo").text = "Déconnexion"
	partie._commencer()
	partie.fin_ms = 0
	course.avancer()
	partie._depart(1)
	assert(course.pilotes[1].abandon and not course.actif(1))
	course.avancer()
	await create_timer(0.3).timeout
	partie.queue_free()
	await process_frame
	var menu = load("res://ui/grille_depart.gd").new()
	menu.url_annuaire = "http://127.0.0.1:" + OS.get_environment("GOOGOO_PORT_ANNUAIRE") + "/api/salons"
	root.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.pseudo = "Camille"
	menu.piste_id = piste_id
	if captures:
		await menu.vitrine.prete
		menu.nom_serveur = "La course de Camille"
		menu.mode = "Course"
		menu.speedrun = true
		menu.creation()
		await _photo("creation")
	else:
		menu.vitrine.chaude = true
		menu.vitrine.prete.emit()
	menu.classements()
	if captures:
		await _photo("classements")
	var departs := []
	menu.rejoindre.connect(func(adresse, pseudo): departs.append([adresse,pseudo]))
	await menu._creer(true)
	assert(menu.selection.speedrun and menu.selection.piste_id == menu.piste_id)
	assert(departs == [[menu.selection.adresse,"Camille"]] and not menu.secret_connexion.is_empty())
	menu.queue_free()
	await process_frame
	await create_timer(2.5).timeout
	quit()
