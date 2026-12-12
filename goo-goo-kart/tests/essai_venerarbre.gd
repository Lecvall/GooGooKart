extends SceneTree

var echecs := 0

func verifier(condition: bool, texte: String) -> void:
	if not condition:
		echecs += 1
		push_error(texte)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	root.add_child(partie)
	await physics_frame
	await physics_frame
	partie.set_physics_process(false)
	partie.phase = "en_cours"
	partie._inscrire_kart(-101, "Essai A", 0)
	partie._inscrire_kart(-102, "Essai B", 1)
	var v = partie.get_node("Venerarbre")
	var combat = partie.get_node("Combat")
	v.set_physics_process(false)
	combat.set_physics_process(false)
	partie.get_node("Pouvoirs").set_physics_process(false)
	for kart in partie.get_node("Karts").get_children():
		kart.set_physics_process(false)
	for x in [0.0, 20.0]:
		var spot := Marker3D.new()
		partie.add_child(spot)
		spot.position = Vector3(x, 0, 0)
		spot.add_to_group("emplacements_venerarbre")
	v.choisir_arbre()
	var ancien: Vector3 = v.position_arbre
	verifier(v.collecter(-101), "Collecte initiale")
	verifier(not v.collecter(-101) and v.charges.size() == 1, "Charge non cumulable")
	verifier(v.retour == 60.0 and not v.arbre_visible, "Retour à 60 secondes")
	v.retour = 0.01
	v._physics_process(0.02)
	verifier(v.arbre_visible and v.position_arbre != ancien, "Autre emplacement au retour")
	# Le bot conserve sa charge pendant le délai de sa difficulté.
	verifier(not v.est_actif(-101), "Pas d'activation immédiate du bot")
	for i in 60:
		v._physics_process(0.02)
	verifier(v.est_actif(-101), "Activation automatique du bot")
	if not v.est_actif(-101):
		partie.queue_free()
		await process_frame
		quit(1)
		return
	verifier(v.cerveaux.has(-101), "Le bot utilise les décisions de sa difficulté")
	v.commander(-101, Vector2(100, 100), 200.0, 100.0, true, true)
	verifier(v.actifs[-101].marche.length() <= 1.001 and absf(v.actifs[-101].tangage) <= 1.45, "Entrées bornées serveur")
	var parking: Transform3D = v.actifs[-101].parking
	v.actifs[-101].restant = 0.01
	v._physics_process(0.02)
	verifier(not v.est_actif(-101), "Expiration du personnage")
	verifier(partie.get_node("Karts/-101").transform.is_equal_approx(parking), "Retour au parking")
	v.charges[-101] = true
	v.activer(-101)
	verifier(is_equal_approx(v.secondes_restantes(-101), 15.0), "Durée de quinze secondes")
	v.personnages[-101].position = Vector3.ZERO
	v.actifs[-101].lacet = 0.0
	v.actifs[-101].tangage = 0.0
	partie.get_node("Karts/-102").position = Vector3(0, 1.1, -10)
	combat.etats[-102].protection = 0
	combat.etats[-102].pv = 100
	v.historiques.clear()
	v.horloge += 1.0
	v.tirer(-101)
	verifier(combat.etats[-102].pv == 92, "Huit dégâts sur kart")
	v.tirer(-101)
	verifier(combat.etats[-102].pv == 92, "Cadence refuse le second tir immédiat")
	for i in 9:
		v.horloge += 0.1
		v.tirer(-101)
	verifier(combat.etats[-102].pv == 20, "Dix tirs en une seconde")
	combat.etats[-102].pv = 100
	v.charges[-102] = true
	v.activer(-102)
	v.personnages[-101].position = Vector3.ZERO
	v.personnages[-102].position = Vector3(0, 0, -10)
	v.actifs[-101].prochain_tir = v.horloge
	v.horloge += 0.1
	v.tirer(-101)
	verifier(combat.etats[-102].pv == 92, "Huit dégâts sur piéton")
	v.actifs[-101].tangage = atan2(-0.65, 10.0)
	v.horloge += 0.1
	v.tirer(-101)
	verifier(combat.etats[-102].pv == 84, "Capsule piéton touchée au torse")
	combat.blesser(-102, -101, 100, "vénérarbré")
	verifier(not v.est_actif(-102) and combat.etats[-102].pv == 0, "Mort à pied et retour au combat existant")
	verifier(combat.etats[-101].eliminations == 1, "Score de la mort à pied")
	print("Essai Vénérarbre : %d échec(s)" % echecs)
	partie.queue_free()
	await process_frame
	quit(0 if echecs == 0 else 1)
