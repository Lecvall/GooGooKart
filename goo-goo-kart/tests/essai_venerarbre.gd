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
	# Sol dégagé pour tester les collisions indépendamment de l'arène chargée.
	var origine := Vector3(0, 100, 0)
	var sol := StaticBody3D.new()
	var forme := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = Vector3(60, 1, 60)
	forme.shape = boite
	sol.add_child(forme)
	sol.position = origine + Vector3.DOWN * 0.5
	partie.add_child(sol)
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
	for kart: Kart in partie.get_node("Karts").get_children():
		kart.set_physics_process(false)
		kart.transform = Transform3D(Basis.IDENTITY, origine + Vector3(0, 0.1, 0 if str(kart.name) == "-101" else -6))
	await physics_frame
	for x in [0.0, 20.0]:
		var spot := Marker3D.new()
		partie.add_child(spot)
		spot.position = origine + Vector3(x, 0, 0)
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
	var marcheur = v.personnages[-101]
	var obstacle: Kart = partie.get_node("Karts/-102")
	# La publication d'une transformation peut réactiver le kart adverse.
	obstacle.set_physics_process(false)
	for _pas in 20:
		marcheur.avancer(Vector2.ZERO, 1.0 / 60.0)
		await physics_frame
	verifier(marcheur.is_on_floor(), "Le pilote est au sol avant le saut")
	marcheur.avancer(Vector2.UP, 1.0 / 60.0, true, true)
	verifier(marcheur.velocity.y > 0 and Vector2(marcheur.velocity.x, marcheur.velocity.z).length() > 9.0,
		"Le saut et la course peuvent être utilisés ensemble")
	marcheur.position = origine
	obstacle.position = origine + Vector3(0, 0, 0.3)
	v.historiques[-102] = [[v.horloge - 0.02, origine + Vector3(0, 0, 0.55)]]
	v.heurter_pieton(-101, marcheur, 0.02)
	verifier(marcheur.recul.z < -5.0, "Un kart lancé repousse le piéton")
	marcheur.recul = Vector3.ZERO
	marcheur.position = origine + Vector3(3, 0, 0)
	v.arbre_visible = false
	combat.etats[-102].arme = "Knacki froide"
	partie.get_node("Pouvoirs").recharge[-102] = Time.get_ticks_msec() + 60000
	obstacle.commandes.decider()
	verifier(obstacle.commandes.but.is_equal_approx(marcheur.position),
		"Le bot vise le pilote à pied et suit sa position")
	combat.etats[-102].arme = ""
	marcheur.position = origine
	v.actifs[-101].lacet = 0.0
	v.actifs[-101].tangage = 0.0
	obstacle.position = origine + Vector3(0, 1.1, -6)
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
	if not v.est_actif(-102):
		verifier(false, "Activation du second pilote sur le sol de test")
		partie.queue_free()
		await process_frame
		quit(1)
		return
	v.personnages[-101].position = origine
	v.personnages[-102].position = origine + Vector3(0, 0, -6)
	v.actifs[-101].tangage = atan2(-0.4, 6.0)
	v.actifs[-101].prochain_tir = v.horloge
	v.horloge += 0.1
	v.tirer(-101)
	verifier(combat.etats[-102].pv == 92, "Huit dégâts sur piéton")
	v.actifs[-101].tangage = atan2(-0.65, 6.0)
	v.horloge += 0.1
	v.tirer(-101)
	verifier(combat.etats[-102].pv == 84, "Capsule piéton touchée au torse")
	var bas := origine + Vector3(0, 0.8, -8)
	var haut := origine + Vector3(0, 2.4, -4)
	verifier(v.distance_projectile(-102, bas, haut, 0.42) < 0.05, "Trajectoire montante au niveau de la tête")
	combat.etats[-102].pv = 20
	await physics_frame
	await physics_frame
	combat.creer_roquette(1, -101, bas, bas.direction_to(haut))
	combat._physics_process(0.2)
	verifier(not v.est_actif(-102) and combat.etats[-102].pv == 0, "Mort à pied et retour au combat existant")
	verifier(combat.etats[-101].eliminations == 1, "Score de la mort à pied")
	print("Essai Vénérarbre : %d échec(s)" % echecs)
	partie.queue_free()
	await process_frame
	quit(0 if echecs == 0 else 1)
