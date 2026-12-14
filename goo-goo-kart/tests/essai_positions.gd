extends SceneTree

const Tampon := preload("res://karts/tampon_positions.gd")
const Balayage := preload("res://partie/balayage.gd")
var erreurs := 0

func verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		printerr("ÉCHEC : ", message)

func _initialize() -> void:
	executer.call_deferred()

func executer() -> void:
	var tampon := Tampon.new()
	tampon.ajouter(1.0, Transform3D(Basis.IDENTITY, Vector3(40, 0, 0)), Vector3(40, 0, 0), 1.06)
	tampon.ajouter(1.1, Transform3D(Basis.IDENTITY, Vector3(44, 0, 0)), Vector3(40, 0, 0), 1.28)
	verifier(is_equal_approx(tampon.pose_a(1.05).origin.x, 42.0), "interpoler deux états en temps source")
	verifier(tampon.pose_a(3.0).origin.x <= 46.001, "borner l'extrapolation à deux mètres")
	tampon.ajouter(1.05, Transform3D.IDENTITY, Vector3.ZERO, 1.3)
	verifier(tampon.etats.size() == 2, "ignorer un état ancien")
	tampon.vider()
	verifier(tampon.etats.is_empty() and tampon.lecture < 0, "vider aussi l'horloge après téléportation")
	mesurer_gigue()
	await essayer_collisions()
	await essayer_apparition()
	await essayer_apparition_course()
	await essayer_eau()
	await essayer_noyade()
	print("Positions et projectiles : %d erreur(s)" % erreurs)
	quit(int(erreurs > 0))

func mesurer_gigue() -> void:
	var tampon := Tampon.new()
	var file: Array[Dictionary] = []
	var livraison := 0.0
	for i in 600:
		var t := i / 60.0
		livraison = maxf(livraison, t + 0.06 + (0.12 if i % 53 == 0 else 0.0))
		file.append({"temps": t, "arrivee": livraison})
	var avant := Vector3.ZERO
	var apres := Vector3.ZERO
	var cible := Vector3.ZERO
	var recu := -1.0
	var saut_avant := 0.0
	var saut_apres := 0.0
	var indice := 0
	for i in 1200:
		var maintenant := i / 120.0
		while indice < file.size() and file[indice].arrivee <= maintenant:
			var t: float = file[indice].temps
			cible = Vector3(t * 48.0, 0, 0)
			recu = maintenant
			tampon.ajouter(t, Transform3D(Basis.IDENTITY, cible), Vector3(48, 0, 0), maintenant)
			indice += 1
		if recu < 0:
			continue
		var destination := cible
		if avant.distance_squared_to(cible) < 9.0:
			destination.x += 48.0 * minf(maintenant - recu, 0.033)
		var ancien := avant
		avant = avant.lerp(destination, 1.0 - exp(-50.0 / 120.0))
		var rendu := tampon.avancer(1.0 / 120.0, maintenant).origin
		if maintenant > 2.0:
			saut_avant = maxf(saut_avant, avant.distance_to(ancien))
			saut_apres = maxf(saut_apres, rendu.distance_to(apres))
		apres = rendu
	print("Gigue TCP, 48 m/s : pas maximal avant %.3f m, après %.3f m ; tampon %.0f ms" % [saut_avant, saut_apres, tampon.retard * 1000])
	verifier(saut_apres < saut_avant * 0.8, "absorber les réceptions en rafale à grande vitesse")
	verifier(tampon.retard <= Tampon.RETARD_MAX, "borner le retard du tampon")

func essayer_collisions() -> void:
	var cible := StaticBody3D.new()
	cible.collision_layer = 2
	var forme := CollisionShape3D.new()
	forme.shape = SphereShape3D.new()
	forme.shape.radius = 0.42
	cible.add_child(forme)
	root.add_child(cible)
	await physics_frame
	await physics_frame
	var espace: PhysicsDirectSpaceState3D = root.world_3d.direct_space_state
	var depart := Vector3(-3, 0.5, 0)
	var fin := Vector3(3, 0.5, 0)
	verifier(espace.intersect_ray(PhysicsRayQueryParameters3D.create(depart, fin, 2)).is_empty(), "reproduire le rayon qui manque le bord du kart")
	verifier(not Balayage.impact(espace, depart, fin, 0.12).is_empty(), "balayer le volume de la Knacki entre les deux positions")
	verifier(not Balayage.impact(espace, Vector3.ZERO, fin, 0.12).is_empty(), "détecter un départ dans une cible")
	verifier(Balayage.croise(Vector3(-2, 0, 0), Vector3(2, 0, 0), Vector3(0, 0, -2), Vector3(0, 0, 2), 0.54), "cible rapide qui traverse le projectile")
	cible.free()

func essayer_apparition() -> void:
	var partie := (load("res://partie/partie.tscn") as PackedScene).instantiate()
	root.add_child(partie)
	verifier(partie._inscrire_kart(-1, "Placement", 0), "créer le kart d'essai")
	var kart: Kart = partie.get_node("Karts/-1")
	kart.set_physics_process(false)
	await physics_frame
	await physics_frame
	var depart := kart.global_position
	var combat := partie.get_node("Combat")
	var maintenant := Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
	var centre := kart.position + Vector3.UP * 0.42
	combat.historiques[kart.name] = [[maintenant - 0.1, centre - Vector3.RIGHT * 10.0], [maintenant, centre]]
	var visee: Vector3 = combat.position_visee(kart.name, centre)
	verifier(is_equal_approx(visee.distance_to(centre), 2.0), "borner à deux mètres le recul de vue serveur")
	kart.position.y = -4
	partie._surveillance_apparitions()
	verifier(kart.global_position.distance_to(depart) < 0.01, "replacer sous le sol juste après apparition")
	verifier(not combat.historiques.has(kart.name), "effacer l'historique de visée après téléportation")
	kart.position.x = 500
	partie._surveillance_apparitions()
	verifier(kart.global_position.distance_to(depart) < 0.01, "replacer hors limites juste après apparition")
	var sync := kart.get_node("Synchronisation")
	var generation: int = sync.generation_attendue
	sync.cible = Transform3D(Basis.IDENTITY, Vector3(500, -30, 500))
	sync.generation = generation - 1
	sync._recevoir()
	verifier(kart.global_position.distance_to(depart) < 0.01 and sync.tampon.etats.is_empty(), "rejeter l'état en transit avant téléportation")
	sync.generation = generation
	partie.free()

func essayer_apparition_course() -> void:
	var partie := (load("res://partie/partie.tscn") as PackedScene).instantiate()
	root.add_child(partie)
	partie.charger_course("res://modes/course/piste_test.tscn", 1000)
	verifier(partie._inscrire_kart(-1, "Grille", 0), "créer un kart sur la grille de course")
	await physics_frame
	await physics_frame
	partie._surveillance_apparitions()
	var kart: Kart = partie.get_node("Karts/-1")
	verifier(kart.position.is_finite(), "surveiller une course dont la piste remplace Arene")
	# La détection utilise la cible de Vénérarbre et requiert donc une vraie partie.
	var pouvoirs := partie.get_node("Pouvoirs")
	verifier(is_equal_approx(partie.course.ultis.vitesse_remy, 63.0), "Rémy doit rattraper un kart à 1000cc")
	verifier(pouvoirs.touche({"type":"missile", "position_precedente":kart.position - Vector3.RIGHT * 4,
		"position":kart.position + Vector3.RIGHT * 4}, kart), "Rémy traverse sa cible entre deux pas")
	partie.free()

func essayer_eau() -> void:
	var lac := (load("res://arenes/lac/lac.tscn") as PackedScene).instantiate()
	root.add_child(lac)
	var kart := (load("res://karts/kart.tscn") as PackedScene).instantiate() as Kart
	# Même si le dernier point mémorisé est au fond, retrouver la rive.
	kart.position = Vector3(0, -1.4, 0)
	root.add_child(kart)
	kart.set_physics_process(false)
	await physics_frame
	await physics_frame
	lac._tomber_a_l_eau(kart)
	await process_frame
	verifier(kart.position.y >= 0.0 and Vector2(kart.position.x / 20.0, kart.position.z / 15.5).length() > 1.0, "replacer sur une rive sûre hors du bassin")
	kart.free()
	lac.free()

func essayer_noyade() -> void:
	var partie := (load("res://partie/partie.tscn") as PackedScene).instantiate()
	partie.choisir_arene_initiale("lac")
	root.add_child(partie)
	partie._inscrire_kart(-1, "Noyade", 0)
	partie.phase = "en_cours"
	var kart: Kart = partie.get_node("Karts/-1")
	kart.set_physics_process(false)
	var lac := partie.get_node("Arene")
	lac.get_node("Eau").body_entered.disconnect(lac._tomber_a_l_eau)
	await physics_frame
	await physics_frame
	kart.position = Vector3(0, -1.4, 0)
	# Reproduit un état déjà dans l'eau sans nouveau signal body_entered.
	await create_timer(0.35).timeout
	verifier(partie.get_node("Combat").etats[-1].pv == 0, "détecter la noyade côté serveur même sans body_entered")
	await create_timer(3.2).timeout
	verifier(partie.get_node("Combat").etats[-1].pv == 100 and kart.position.y >= 0.0,
		"réapparition de combat vivante hors du bassin")
	partie.free()
