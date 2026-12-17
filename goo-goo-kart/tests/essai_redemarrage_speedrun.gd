extends SceneTree
## Vrai HUD, simulation et annuaire jetable via outils/essai_redemarrage_speedrun.py.
const EssaiCourse := preload("res://tests/essai_speedrun.gd")
var partie: Node
var course: Node
var hud: CanvasLayer

func _initialize() -> void:
	essayer.call_deferred()

func touche(code: Key, presse := true, echo := false) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = presse
	ev.echo = echo
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func appui(code: Key) -> void:
	touche(code)
	touche(code, false)

func croix_gauche(presse: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_DPAD_LEFT
	ev.pressed = presse
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func lancer() -> void:
	partie.fin_ms = 0
	course.avancer()
	assert(partie.phase == "en_cours")

func verifier_grille() -> void:
	assert(partie.phase == "depart" and not paused and not partie.commandes_locales_suspendues)
	assert(not hud.pause_menu.visible and not hud.get_node("%Tableau").visible)
	assert(course.debut == 0 and course.chrono == 0 and course.limite == 0 and course.bilan.is_empty())
	assert(partie.resultat.is_empty() and hud.passages.is_empty() and not hud.tableau_final_affiche)
	assert(not partie.get_node("Pouvoirs").appui_googoo_time and partie.get_node("Combat").charges.is_empty())
	for id: int in course.pilotes:
		var e: Dictionary = course.pilotes[id]
		assert(e.tour == 1 and e.porte == 0 and e.temps == 0 and e.meilleur == 0 and e.debut_tour == 0)
		assert(e.passages.is_empty() and not e.abandon and not e.inverse and e.gel == 0 and e.recul == 0)
		var kart: Kart = partie.get_node("Karts/" + str(id))
		assert(kart.global_position.is_equal_approx(course.piste.grille[partie.places[id]].global_position))
		assert(kart.velocity == Vector3.ZERO and kart.turbo_restant == 0 and kart.course_bloquee)

func bouton_restart() -> Button:
	for b in hud.pause_menu.liste.get_children():
		if b is Button and b.text == "Recommencer la course":
			return b
	return null

func essayer() -> void:
	create_timer(30).timeout.connect(func(): quit(2))
	root.get_node("Reseau").pseudo = "Relance"
	partie = load("res://partie/partie.tscn").instantiate()
	partie.solo = true
	partie.serveur = true
	partie.pilote_solo = 2
	root.add_child(partie)
	partie.set_physics_process(false)
	await process_frame
	await preload("res://tests/compte_essai.gd").identifier(partie)
	for kart in partie.get_node("Karts").get_children():
		kart.set_physics_process(false)
	hud = partie.hud
	course = partie.course
	partie._commencer()
	if not course or not course.speedrun:
		await hors_speedrun()
	else:
		await speedrun()
	partie.free()
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(2.5).timeout
	print("Redémarrage : OK")
	quit()

func hors_speedrun() -> void:
	appui(KEY_ESCAPE)
	assert(paused and bouton_restart() == null)
	hud.pause_menu.basculer(false)
	var manche: int = partie.get_node("Combat").manche
	partie.recommencer_speedrun()
	assert(partie.get_node("Combat").manche == manche)
	if course:
		course.demander_recommencer()
		assert(partie.get_node("Combat").manche == manche)
	touche(KEY_R)
	var kart: Kart = partie.get_node("Karts/1")
	kart.commandes.lire(0)
	assert(kart.commandes.retour_appui, "R doit toujours replacer hors Speedrun")
	touche(KEY_R, false)
	assert(partie.get_node("Combat").manche == manche)
	print("Hors Speedrun : raccourci et menu inchangés")

func speedrun() -> void:
	var piste: Node = course.piste
	var regles := [course.chemin, course.cylindree, course.facteur, course.tours, course.delai, course.balade_s, course.objets]
	var places: Dictionary = partie.places.duplicate()
	var pilotes: Dictionary = partie.get_node("Pouvoirs").pilotes.duplicate()
	# Le premier départ est déjà sur la grille malgré la balade configurée.
	assert(partie.phase == "depart" and course.balade_s > 0)
	appui(KEY_R)
	verifier_grille()
	var manche_depart: int = partie.get_node("Combat").manche
	croix_gauche(true)
	await create_timer(.15).timeout
	croix_gauche(false)
	assert(partie.get_node("Combat").manche == manche_depart)
	croix_gauche(true)
	await create_timer(.55).timeout
	assert(partie.get_node("Combat").manche == manche_depart + 1)
	await create_timer(.45).timeout
	assert(partie.get_node("Combat").manche == manche_depart + 1)
	croix_gauche(false)
	verifier_grille()
	for i in 5:
		lancer()
		var ancienne: Dictionary = course.pilotes[1]
		ancienne.merge({"tour":2, "porte":1, "temps":0, "meilleur":321, "debut_tour":321,
			"passages":[321], "abandon":true, "inverse":true, "recul":3.0, "gel":Time.get_ticks_msec()+500}, true)
		course.limite = Time.get_ticks_msec()+10000
		var kart: Kart = partie.get_node("Karts/1")
		kart.velocity = Vector3.ONE * 9
		kart.turbo_restant = 5
		partie.get_node("Pouvoirs").appui_googoo_time = true
		partie.get_node("Combat").charges[1] = Time.get_ticks_msec()
		hud.passages[Vector2i(2,1)] = {1:321}
		hud.tableau_final_affiche = true
		appui(KEY_R)
		assert(not Input.is_action_pressed("p1_retour"))
		assert(not is_same(course.pilotes[1], ancienne))
		verifier_grille()
		# Relance pendant le décompte, avec exactement la même phase.
		appui(KEY_R)
		verifier_grille()
	assert(course.piste == piste and partie.places == places and partie.get_node("Pouvoirs").pilotes == pilotes)
	assert(regles == [course.chemin, course.cylindree, course.facteur, course.tours, course.delai, course.balade_s, course.objets])
	# Menu réellement ouvert par Échap, puis signal du vrai bouton.
	lancer()
	appui(KEY_ESCAPE)
	assert(paused and hud.pause_menu.visible and bouton_restart() != null)
	await create_timer(.05).timeout
	bouton_restart().pressed.emit()
	verifier_grille()
	assert(partie.debut_pause == 0 and partie.fin_ms - Time.get_ticks_msec() <= 3000)
	# R depuis la pause fonctionne aussi, sans prolonger le nouveau décompte.
	appui(KEY_ESCAPE)
	appui(KEY_R)
	verifier_grille()
	# Pas d'écho clavier ni de redémarrage pendant un réglage/capture.
	var combat := partie.get_node("Combat")
	var manche: int = combat.manche
	touche(KEY_R, true, true)
	touche(KEY_R, false)
	assert(combat.manche == manche)
	appui(KEY_ESCAPE)
	hud.pause_menu.options()
	appui(KEY_R)
	assert(paused and combat.manche == manche)
	hud.pause_menu.capture = "objet"
	appui(KEY_R)
	assert(paused and combat.manche == manche and hud.pause_menu.capture.is_empty())
	hud.pause_menu.basculer(false)
	appui(KEY_R)
	assert(combat.manche == manche, "R réaffecté à Objet ne doit plus relancer")
	var remap := InputEventKey.new()
	remap.physical_keycode = KEY_T
	root.get_node("Commandes").changer("retour", remap)
	appui(KEY_T)
	assert(combat.manche == manche + 1)
	verifier_grille()
	# Doublon provenant d'anciennes préférences : priorité à la conduite.
	InputMap.action_add_event("p1_accelerer", remap)
	appui(KEY_T)
	assert(combat.manche == manche + 1)
	InputMap.action_erase_event("p1_accelerer", remap)
	# Le bouton de replacement ne doit jamais lancer une nouvelle tentative.
	var retour := InputEventAction.new()
	retour.action = "p1_retour"
	retour.pressed = true
	root.push_input(retour, true)
	assert(combat.manche == manche + 1)
	Input.action_release("p1_retour")
	# Aucun abandon ne doit avoir produit de record.
	await create_timer(.3).timeout
	assert(course.reference.is_empty() and course.bilan.is_empty())
	lancer()
	EssaiCourse._rouler(course, 1)
	for id: int in course.pilotes:
		if id < 0:
			EssaiCourse._rouler(course, id)
	course.avancer()
	assert(partie.phase == "scores")
	while course.bilan.is_empty():
		await process_frame
	assert(course.bilan.record)
	var record: int = course.bilan.temps
	# Le chemin menu fonctionne aussi après l'arrivée et conserve le record.
	appui(KEY_ESCAPE)
	assert(paused and bouton_restart() != null)
	bouton_restart().pressed.emit()
	verifier_grille()
	while course.reference.is_empty():
		await process_frame
	assert(course.reference.back() == record)
	# Arrivée valide, relance avant le retour HTTP différé : aucun bilan ancien.
	lancer()
	EssaiCourse._rouler(course, 1, 25)
	appui(KEY_T)
	verifier_grille()
	await create_timer(.5).timeout
	assert(course.bilan.is_empty() and course.reference.back() == record)
	print("Speedrun : R, menu, pause, arrivée, répétitions, remappage et records OK")
