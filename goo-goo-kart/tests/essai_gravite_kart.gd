extends SceneTree

const SCENE_KART := preload("res://karts/kart_reseau.tscn")
const TAMPON := preload("res://karts/tampon_positions.gd")
const LARGEUR := 8.0
const LONGUEUR_VRILLE := 75.0


class Ruban extends Path3D:
	var vrille: bool
	var largeur := LARGEUR

	func _init(vrille_: bool) -> void:
		vrille = vrille_
		curve = Curve3D.new()
		if vrille:
			curve.add_point(Vector3.ZERO)
			curve.add_point(Vector3(0, 0, -LONGUEUR_VRILLE))
			# Un autre tronçon du même chemin passe tout près du plafond.
			# Il sert à vérifier la projection, sans collision sur ce tronçon.
			curve.add_point(Vector3(12, -0.5, -81))
			curve.add_point(Vector3(0, -0.5, -LONGUEUR_VRILLE))
			curve.add_point(Vector3(0, -0.5, 0))
		else:
			for i in 106:
				var a := i * 0.05
				curve.add_point(Vector3(0, 13 * (1.0 - cos(a)), -13 * sin(a)))

	func repere(distance: float) -> Transform3D:
		var avant := (curve.sample_baked(distance + 0.03) -
				curve.sample_baked(distance - 0.03)).normalized()
		var haut := Vector3.RIGHT.cross(avant).normalized()
		if vrille:
			haut = haut.rotated(avant, PI * smoothstep(5.0, 27.0, distance) *
					(1.0 - smoothstep(LONGUEUR_VRILLE, LONGUEUR_VRILLE + 4.0, distance)))
		return Transform3D(Basis.looking_at(avant, haut), curve.sample_baked(distance))

	func construire() -> void:
		var faces := PackedVector3Array()
		var longueur := LONGUEUR_VRILLE - 1.0 if vrille else curve.get_baked_length()
		var sections := ceili(longueur / 0.25)
		var precedente := repere(0.0)
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(1, sections + 1):
			var suivante := repere(longueur * i / sections)
			# Les triangles suivent la torsion jusque sous les roues, au centre du ruban.
			for j in 16:
				var a := Vector3.RIGHT * (LARGEUR * (j / 16.0 - 0.5))
				var b := a + Vector3.RIGHT * LARGEUR / 16.0
				var gauche := precedente * a
				var droite := precedente * b
				var gauche_suivante := suivante * a
				var droite_suivante := suivante * b
				for sommet: Vector3 in [gauche, droite, gauche_suivante, droite, droite_suivante, gauche_suivante]:
					faces.append(sommet)
					surface.add_vertex(sommet)
			precedente = suivante
		var forme := ConcavePolygonShape3D.new()
		forme.backface_collision = true
		forme.set_faces(faces)
		var collision := CollisionShape3D.new()
		collision.shape = forme
		var sol := StaticBody3D.new()
		sol.add_child(collision)
		add_child(sol)
		var maillage := MeshInstance3D.new()
		var materiau := StandardMaterial3D.new()
		materiau.albedo_color = Color.DARK_CYAN
		materiau.cull_mode = BaseMaterial3D.CULL_DISABLED
		surface.generate_normals()
		maillage.mesh = surface.commit()
		maillage.material_override = materiau
		add_child(maillage)


var erreurs: Array[String] = []
var kart: Kart
var commandes: KartInput
var camera: KartCamera


func _initialize() -> void:
	_essayer.call_deferred()


func _essayer() -> void:
	var lumiere := DirectionalLight3D.new()
	lumiere.rotation_degrees = Vector3(-35, 25, 0)
	root.add_child(lumiere)
	camera = KartCamera.new()
	root.add_child(camera)
	camera.make_current()
	await _essai_boucle()
	await _essai_vrille()
	for erreur in erreurs:
		printerr(erreur)
	if erreurs.is_empty():
		print("OK : boucle verticale, vrille, arrêt inversé, saut, pilotage, sortie, replacement et caméra")
	quit(0 if erreurs.is_empty() else 1)


func _installer(vrille: bool, distance: float) -> Ruban:
	var piste := Ruban.new(vrille)
	# Vérifie aussi le passage de la normale locale à la normale monde.
	piste.rotation.y = 0.43
	piste.position = Vector3(3, -30, 2)
	root.add_child(piste)
	piste.construire()
	kart = SCENE_KART.instantiate()
	kart.piste_gravite = piste
	kart.en_course = true
	commandes = KartInput.new()
	kart.commandes = commandes
	kart.add_child(commandes)
	kart.transform = _pose(piste, distance)
	root.add_child(kart)
	camera.cible = kart
	return piste


func _pose(piste: Ruban, distance: float, cote := 0.0) -> Transform3D:
	return piste.global_transform * piste.repere(distance).translated_local(Vector3(cote, 0.14, 0.0))


func _essai_boucle() -> void:
	var piste := _installer(false, 2.0)
	commandes.gaz = 1.0
	var contacts := 0
	var verticale := false
	var inversee := false
	var avance := 0.0
	var precedent := camera.global_basis
	var camera_continue := true
	for _i in 270:
		await physics_frame
		contacts += int(kart.is_on_floor())
		verticale = verticale or absf(kart.global_basis.z.y) > 0.98
		inversee = inversee or kart.global_basis.y.y < -0.97
		avance = maxf(avance, piste.curve.get_closest_offset(piste.to_local(kart.global_position)))
		camera_continue = camera_continue and camera.global_transform.is_finite()
		camera_continue = camera_continue and camera.global_basis.y.dot(precedent.y) > 0.9
		precedent = camera.global_basis
	_verifier(verticale and inversee and avance > 49.0, "Boucle : le kart franchit la verticale et le sommet inversé")
	_verifier(contacts >= 258, "Boucle : contacts physiques %d/270" % contacts)
	_verifier(camera_continue, "Boucle : la caméra conserve un roulis continu")
	print("Boucle : %.1f m, %d/270 contacts" % [avance, contacts])
	var mur := _pose(piste, 20.0)
	kart.reapparaitre(mur)
	for _i in 28:
		await physics_frame
	commandes.direction = 0.4
	for _i in 25:
		await physics_frame
	_verifier(kart.is_on_floor() and (kart.global_position - mur.origin).dot(mur.basis.x) > 0.3,
			"Boucle : braquage vers la droite en roulant sur le mur")
	kart.queue_free()
	piste.queue_free()
	await process_frame


func _essai_vrille() -> void:
	var piste := _installer(true, 2.0)
	commandes.gaz = 1.0
	var contacts := 0
	for _i in 210:
		await physics_frame
		contacts += int(kart.is_on_floor())
	_verifier(contacts > 200 and kart.global_basis.y.y < -0.99, "Vrille : inversion sous les roues")
	commandes.gaz = 0.0
	commandes.frein = 1.0
	for _i in 100:
		await physics_frame
		if kart.vitesse_avant < 0.5:
			break
	commandes.frein = 0.0
	for _i in 20:
		await physics_frame
	var arret := kart.global_position
	var stable := true
	for _i in 120:
		await physics_frame
		stable = stable and kart.is_on_floor() and kart.au_sol
	_verifier(stable and kart.global_position.distance_to(arret) < 0.03, "Plafond : contact réel et immobile durant 2 s")
	_verifier(camera.global_basis.y.dot(kart.global_basis.y) > 0.95 and
			(camera.global_position - kart.global_position).dot(kart.global_basis.y) > 1.0,
			"Plafond : la caméra est du même côté que le pilote")

	var haut := kart.global_basis.y
	commandes.derapage_appui = true
	await physics_frame
	commandes.derapage_appui = false
	var envol := 0.0
	var garde_branche := true
	for _i in 45:
		await physics_frame
		envol = maxf(envol, (kart.global_position - arret).dot(haut))
		garde_branche = garde_branche and kart.global_basis.y.dot(haut) > 0.99
	_verifier(envol > 0.25 and kart.is_on_floor(), "Plafond : saut dans le vide puis atterrissage")
	_verifier(garde_branche, "Plafond : pas de changement vers le tronçon voisin pendant le saut")
	print("Vrille : %d/210 contacts, saut de %.2f m" % [contacts, envol])

	var retour := _pose(piste, 44.0, 1.0)
	var droite := retour.basis.x
	kart.reapparaitre(retour.translated_local(Vector3.UP * 0.24))
	for _i in 25:
		await physics_frame
	_verifier(kart.is_on_floor() and kart.global_basis.y.dot(haut) > 0.99,
			"Replacement : la normale départage les deux tronçons voisins")
	kart.reapparaitre(retour)
	commandes.gaz = 1.0
	commandes.direction = 0.4
	for _i in 36:
		await physics_frame
	var lateral := (kart.global_position - retour.origin).dot(droite)
	_verifier(lateral > 0.3 and lateral < 2.8 and kart.is_on_floor(), "Plafond : direction droite et largeur libre")

	kart.reapparaitre(_pose(piste, 36.0))
	commandes.direction = 0.0
	for _i in 50:
		await physics_frame
	commandes.derapage_appui = true
	commandes.derapage = true
	commandes.direction = 0.4
	await physics_frame
	commandes.derapage_appui = false
	var derape_a_droite := false
	for _i in 28:
		await physics_frame
		derape_a_droite = derape_a_droite or (kart.derape and kart.sens_derapage == 1 and kart.is_on_floor())
	commandes.derapage = false
	_verifier(derape_a_droite, "Plafond : atterrissage en dérapage vers la droite")

	var bord := _pose(piste, 45.0, 3.3)
	bord.basis = bord.basis.rotated(haut, -PI * 0.5)
	kart.reapparaitre(bord)
	commandes.direction = 0.0
	for _i in 48:
		await physics_frame
	_verifier(not kart.is_on_floor() and (kart.global_position - bord.origin).dot(droite) > 1.2,
			"Bord : le kart peut quitter le ruban")
	commandes.gaz = 0.0
	var chute_ruban := await _mesurer_chute(piste, 45.0, 0.0)
	var chute_vide := await _mesurer_chute(piste, 45.0, LARGEUR * 0.5 + 1.0)
	_verifier(chute_vide > 0.1 and chute_vide < chute_ruban * 0.55 and chute_ruban > 1.4,
			"Chute : le vide ralentit la descente dans le repère inversé")
	print("Chute après 0,35 s : %.2f m au-dessus du ruban, %.2f m dans le vide" % [chute_ruban, chute_vide])
	kart._point_retour = retour
	commandes.retour_appui = true
	await physics_frame
	commandes.retour_appui = false
	commandes.gaz = 0.0
	for _i in 30:
		await physics_frame
	_verifier(kart.is_on_floor() and kart.global_basis.y.dot(haut) > 0.99 and
			kart.global_position.distance_to(retour.origin) < 0.2,
			"Replacement : retrouve le repère Course et le contact inversé")
	await _essai_camera_reseau(piste, retour)


func _mesurer_chute(piste: Ruban, distance: float, cote: float) -> float:
	var depart := _pose(piste, distance, cote).translated_local(Vector3.UP * 4.0)
	kart.reapparaitre(depart)
	for _i in 21:
		await physics_frame
	return (depart.origin - kart.global_position).dot(depart.basis.y)


func _essai_camera_reseau(piste: Ruban, retour: Transform3D) -> void:
	var decor := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var forme := BoxShape3D.new()
	forme.size = Vector3(6, 2.0, 0.4)
	collision.shape = forme
	decor.add_child(collision)
	decor.transform = retour.translated_local(Vector3(0, 1.5, 2.0))
	root.add_child(decor)
	for _i in 20:
		await physics_frame
	var recul := (camera.global_position - kart.global_position).dot(kart.global_basis.z)
	_verifier(recul > 0.0 and recul < 2.0, "Caméra inversée : le décor limite le recul")
	decor.queue_free()

	var distant := SCENE_KART.instantiate() as Kart
	distant.piste_gravite = piste
	distant.set_physics_process(false)
	distant.transform = _pose(piste, 19.0)
	root.add_child(distant)
	# Même interpolation de pose que sur les pairs non propriétaires du kart.
	var tampon := TAMPON.new()
	tampon.ajouter(1.0, distant.transform, Vector3.ZERO, 1.1)
	tampon.ajouter(1.1, retour, Vector3.ZERO, 1.2)
	distant.transform = tampon.pose_a(1.05)
	camera.cible = distant
	await process_frame
	await process_frame
	_verifier((distant.get_node("KartRig") as Node3D).global_basis.y.dot(distant.global_basis.y) > 0.999,
			"Kart distant : le visuel hérite du roulis du châssis")
	_verifier(camera.global_basis.y.dot(distant.global_basis.y) > 0.95,
			"Spectateur : la caméra utilise le repère du kart distant")


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs.append(message)
