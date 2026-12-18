extends SceneTree
## Annuaire temporaire et captures de démonstration via outils/essai_speedrun.py --or.
const Annuaire := preload("res://modes/course/annuaire.gd")
var captures := OS.get_environment("GGK_CAPTURES")

func _initialize() -> void:
	essayer.call_deferred()

func photo(nom: String) -> void:
	RenderingServer.render_loop_enabled = true
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(captures.path_join(nom + ".png")) == OK)

func fantome(partie: Node) -> void:
	var bot: Kart = partie.get_node("Karts/-1")
	var joueur: Kart = partie.get_node("Karts/1")
	var combat := partie.get_node("Combat")
	assert(bot.fantome and not joueur.fantome)
	assert(not combat.donner_arme(-1) and -1 not in partie.get_node("Pouvoirs").adversaires(1))
	# Volume libre, à l'écart de la piste. Tester les deux sens et la
	# roquette réelle, y compris le balayage relatif de Combat.
	var centre := Vector3(0, 1000, 0)
	bot.position = centre
	joueur.position = centre + Vector3.LEFT * 3
	assert(not joueur.move_and_collide(Vector3.RIGHT * 6))
	assert(not bot.move_and_collide(Vector3.RIGHT * 6))
	bot.position = centre
	combat.positions_precedentes.clear()
	combat.creer_roquette(1, 1, centre + Vector3.UP * 0.42 + Vector3.BACK * 2, Vector3.FORWARD)
	combat._physics_process(4.0 / combat.VITESSE)
	assert(combat.roquettes.has(1))
	combat.vider_roquettes()

func essayer() -> void:
	RenderingServer.render_loop_enabled = false
	var Affichage = load("res://modes/course/affichage.gd")
	seed(441)
	root.get_node("Reseau").pseudo = "Camille"
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.solo = true
	root.add_child(partie)
	partie.set_physics_process(false)
	await process_frame
	await preload("res://tests/compte_essai.gd").identifier(partie)
	var course = partie.course
	partie._commencer()
	partie.fin_ms = 0
	course.avancer()
	fantome(partie)
	partie._commencer()
	partie.fin_ms = 0
	course.avancer()
	const Essai := preload("res://tests/essai_speedrun.gd")
	# Battre Or suffit même quand Diamant est devant ; Bronze reste DNF.
	for id in [1, -1, -2, -4]:
		Essai._rouler(course, id, {1: 10, -1: 11, -2: 14, -4: 9}[id])
	course.limite = 1
	course.avancer()
	assert(partie.phase == "scores")
	var lignes: Array = partie.resultat.lignes
	assert(lignes.size() == 5 and lignes[2].bot_or and lignes[2].pseudo == "Bot or")
	assert(lignes[0].bot_medaille == "diamant" and not lignes[0].bot_or)
	assert(lignes[4].temps == 0 and not lignes[4].points)
	await process_frame
	Affichage.actualiser(partie.hud, partie, {"alerte":""})
	var grille: GridContainer = partie.hud.get_node("%Lignes")
	for i in lignes.size():
		var e: Dictionary = lignes[i]
		var indice := 5 * (i + 1)
		assert(grille.get_child(indice + 1).text == e.pseudo)
		assert(grille.get_child(indice + 2).text == (Affichage.temps(e.temps) if e.temps else "Non classé"))
		assert(grille.get_child(indice + 3).text == (Affichage.temps(e.meilleur) if e.meilleur else "—"))
	var n := int(OS.get_environment("GGK_ETAPE"))
	var bilan: Dictionary
	for i in 30:
		bilan = await preload("res://tests/compte_essai.gd").demander(partie, "/api/or", {}, OS.get_environment("GGK_SESSION"), false)
		if bilan.circuits.size() == n:
			break
		await create_timer(.05).timeout
	assert(bilan.circuits.size() == n and bilan.debloque == (n == bilan.total))
	if n == bilan.total:
		assert(bilan.debloque)
		if captures:
			await photo("classement")
		partie._depart(1)
		partie.hud.free()
		assert(partie._inscrire_kart(1, "Camille", 0, true))
		var kart: Kart = partie.get_node("Karts/1")
		assert(kart.get_node("KartRig").dore and not kart.fantome and kart.collision_mask == 3)
		if captures:
			partie.hud.hide()
			var camera := Camera3D.new()
			root.add_child(camera)
			camera.current = true
			camera.fov = 40
			camera.position = kart.to_global(Vector3(2.4, 1.45, -3.4))
			camera.look_at(kart.position + Vector3.UP * 0.78)
			await photo("kart-or")
			camera.queue_free()
	partie.queue_free()
	await process_frame
	if n in [2, bilan.total]:
		RenderingServer.render_loop_enabled = true
		var menu = load("res://ui/grille_depart.gd").new()
		menu.url_annuaire = "http://127.0.0.1:" + OS.get_environment("GOOGOO_PORT_ANNUAIRE") + "/api/salons"
		root.add_child(menu)
		menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		menu.pseudo = "Camille"
		if captures:
			await menu.vitrine.prete
		else:
			menu.vitrine.chaude = true
			menu.vitrine.prete.emit()
		menu.selection = {"mode":"Course"}
		menu.choix_solo = true
		menu.choix_pilote()
		menu._valider_pilote(0)
		var karts: Control = menu.page.get_node("SelectionKarts")
		var limite := Time.get_ticks_msec() + 3000
		while karts.progression.is_empty() and Time.get_ticks_msec() < limite:
			await process_frame
		karts.boutons[6].grab_focus()
		assert(karts.confirmer.disabled == (n != bilan.total))
		assert(karts.cadenas.or.visible == (n != bilan.total))
		if captures:
			await photo("progression" if n == 2 else "choix")

		menu.queue_free()
		await process_frame
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(2.5).timeout
	print("Défi or validé ", bilan)
	quit()
