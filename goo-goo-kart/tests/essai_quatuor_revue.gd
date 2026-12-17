extends SceneTree
## Vraie partie de revue et vrai HUD : quatre caméras, quatre arrivées, relance.
const Fantomes := preload("res://partie/fantomes.gd")
const Chronos := preload("res://tests/essai_speedrun.gd")

func _initialize() -> void:
	create_timer(20).timeout.connect(func(): quit(2))
	essayer.call_deferred()

func essayer() -> void:
	root.get_node("Compte").url_api = "http://127.0.0.1:1/api"
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.solo = true
	partie.revue = "googoo"
	partie.revue_medaille = "diamant"
	root.add_child(partie)
	partie.set_physics_process(false)
	await process_frame
	for kart: Kart in partie.get_node("Karts").get_children():
		kart.set_physics_process(false)
	partie._commencer(true)
	partie.fin_ms = 0
	partie.course.avancer()
	var bandeau: Control
	for n in partie.hud.find_children("*", "Control", true, false):
		if n.get_script() and n.get_script().resource_path == "res://ui/hud/revue.gd":
			bandeau = n
	assert(bandeau and bandeau.ordre == Fantomes.MEDAILLES)
	assert(partie.get_node("Karts").get_child_count() == 5)
	assert(bandeau.suivi == "diamant")
	for medaille: String in ["or", "argent", "bronze", "diamant"]:
		bandeau.changer(1)
		assert(bandeau.suivi == medaille)
		var kart: Kart = partie.get_node("Karts/" + str(partie.ids_bots_medailles[medaille]))
		assert(root.get_camera_3d().cible == kart and bandeau.commandes.kart == kart)
		assert(bandeau.commandes.couleur == Fantomes.COULEURS[medaille])
		assert(not kart.get_node("Pseudo").visible)
	# Le bilan attend le quatrième concurrent, même si les trois anciens arrivent.
	for medaille: String in ["or", "argent", "bronze"]:
		Chronos._rouler(partie.course, partie.ids_bots_medailles[medaille], 10)
		for tour in partie.course.tours:
			bandeau._physics_process(1.0 / 60.0)
	partie.course.publier()
	bandeau._process(0)
	assert(not bandeau.termine and bandeau.lignes.get_child_count() == 4)
	Chronos._rouler(partie.course, partie.ids_bots_medailles.diamant, 9)
	for tour in partie.course.tours:
		bandeau._physics_process(1.0 / 60.0)
	partie.course.publier()
	bandeau._process(0)
	assert(bandeau.termine and bandeau.lignes_bilan.get_child_count() == 4)
	assert(partie.phase == "en_cours")
	var revoir := [false]
	partie.revoir.connect(func(): revoir[0] = true)
	bandeau.bouton_revoir.pressed.emit()
	assert(revoir[0] and partie.revue_medaille == "diamant")
	partie.free()
	assert(Engine.time_scale == 1.0 and Engine.physics_ticks_per_second == 60)
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(2.5).timeout
	print("QUATUOR REVUE VALIDÉ : caméras, commandes, bilan, relance et vitesse")
	quit()
