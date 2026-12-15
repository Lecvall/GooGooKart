extends SceneTree
## Vrai circuit, vrai kart et Jolt à 60 Hz. CSV par pas physique et bilan JSON.
## godot --headless --fixed-fps 120 --path goo-goo-kart -s res://tests/essai_pentes_alpinus.gd -- /tmp/alpinus
## Ajouter --mesure pour relever une référence sans les seuils de fluidité.

const Cylindree := preload("res://modes/course/cylindree.gd")
var piste: Path3D
var erreurs := 0
var resultats: Array[Dictionary] = []
var prefixe := "/tmp/alpinus"
var fichier: FileAccess

class Mesures extends Node:
	var kart: Kart
	var camera: KartCamera
	var rig: KartRig
	var precedente := PackedVector3Array()
	var base_precedente := Basis.IDENTITY
	var vitesses := PackedVector3Array()
	var sommes := PackedFloat64Array([0, 0, 0, 0])
	var maxima := PackedFloat64Array([0, 0, 0, 0])
	var nombre := 0
	var temps := 0.0
	var actif := false
	var region := ""
	var secteurs := {}

	func _ready() -> void:
		process_priority = 100
		rig = kart.get_node("KartRig")

	func _process(delta: float) -> void:
		if not actif:
			precedente.clear()
			vitesses.clear()
			return
		var t := kart.get_global_transform_interpolated()
		var modele := rig.get_global_transform_interpolated()
		var p := camera.unproject_position(modele * Vector3(0, .5, 0)) * (360.0 / get_viewport().get_visible_rect().size.y)
		var nouvelle := PackedVector3Array([t.origin, Vector3.ZERO, camera.global_position, Vector3(p.x, p.y, 0)])
		if not precedente.is_empty():
			var pas := PackedVector3Array()
			for i in 4:
				pas.append(nouvelle[i] - precedente[i])
				if i == 1:
					var q := (modele.basis * base_precedente.inverse()).get_rotation_quaternion()
					pas[i] = Vector3(q.x, q.y, q.z) * 2.0
				if not vitesses.is_empty():
					var valeur := (pas[i] - vitesses[i]).length()
					if i == 1:
						valeur = rad_to_deg(valeur)
					sommes[i] += valeur * valeur
					maxima[i] = maxf(maxima[i], valeur)
					if not secteurs.has(region):
						secteurs[region] = {"nombre": 0, "sommes": [0.0, 0.0, 0.0, 0.0], "maxima": [0.0, 0.0, 0.0, 0.0]}
					secteurs[region].sommes[i] += valeur * valeur
					secteurs[region].maxima[i] = maxf(secteurs[region].maxima[i], valeur)
			if not vitesses.is_empty():
				nombre += 1
				temps += delta
				secteurs[region].nombre += 1
			vitesses = pas
		precedente = nouvelle
		base_precedente = modele.basis

	func bilan() -> Dictionary:
		var rms: Array[float] = []
		for somme in sommes:
			rms.append(sqrt(somme / maxi(1, nombre)))
		var par_secteur := {}
		for cle: String in secteurs:
			var s: Dictionary = secteurs[cle]
			var valeurs: Array[float] = []
			for somme: float in s.sommes:
				valeurs.append(sqrt(somme / maxi(1, s.nombre)))
			par_secteur[cle] = {"images": s.nombre, "rms": valeurs, "max": s.maxima}
		return {"images": nombre, "fps": nombre / maxf(.001, temps), "rms_chassis_m_rig_deg_camera_m_ecran_px": rms, "secteurs": par_secteur,
				"max_chassis_m_rig_deg_camera_m_ecran_px": Array(maxima)}


func _initialize() -> void:
	essayer.call_deferred()


func essayer() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		prefixe = args[0]
	fichier = FileAccess.open(prefixe + ".csv", FileAccess.WRITE)
	if fichier == null:
		push_error("Impossible d'écrire " + prefixe + ".csv")
		quit(2)
		return
	fichier.store_csv_line(PackedStringArray(["cc", "tick", "distance", "x", "y", "z", "sol", "godot_sol", "vitesse", "approche", "ny", "pente", "hauteur", "camera_recul", "camera_pas", "rig_angle", "camera_angle", "secousse", "floor_ny"]))
	piste = load("res://modes/course/alpinus/alpinus.tscn").instantiate()
	root.add_child(piste)
	await physics_frame
	await physics_frame
	for cc in ([1000] if "--visuel" in args else [300, 500, 1000]):
		await tour(cc, "--visuel" in args)
		if "--visuel" in args:
			continue
		for distance in [250.0, 1408.0, 1040.0]:
			await sauter(cc, distance)
		await sauter(cc, 250.0, true)
		await pont_immobile(cc)
		for phase in [0.0, PI / 2, -PI / 2]:
			await traverser_pont(cc, phase)
	fichier.close()
	var sortie := FileAccess.open(prefixe + ".json", FileAccess.WRITE)
	if sortie == null:
		push_error("Impossible d'écrire " + prefixe + ".json")
		quit(2)
		return
	sortie.store_string(JSON.stringify(resultats, "\t"))
	print("Résultats : ", prefixe, ".json et .csv")
	quit(int(erreurs > 0))


func creer(cc: int, distance: float) -> Kart:
	var kart: Kart = load("res://karts/kart.tscn").instantiate()
	kart.stats = Cylindree.reglages(cc)
	kart.commandes = KartInput.new()
	kart.add_child(kart.commandes)
	var pose: Transform3D = piste.repere(distance)
	var avant := (-pose.basis.z).slide(Vector3.UP).normalized()
	kart.transform = Transform3D(Basis.looking_at(avant), pose.origin + Vector3.UP * 0.06)
	root.add_child(kart)
	return kart


func tour(cc: int, visuel := false) -> void:
	# Même phase du pont pour chaque classe ; aucun danger ne modifie les entrées.
	var club := piste.get_node("Bifurcation")
	club.temps = 0.0
	club._animer()
	var depart := 2050.0 if visuel else 0.0
	var kart := creer(cc, depart)
	var rig := kart.get_node("KartRig") as KartRig
	var camera := KartCamera.new()
	camera.cible = kart
	root.add_child(camera)
	camera.make_current()
	var mesures := Mesures.new()
	mesures.kart = kart
	mesures.camera = camera
	root.add_child(mesures)
	var longueur := piste.curve.get_baked_length()
	var precedent := depart
	var parcours := 0.0
	var air := 0
	var contacts := 0
	var pertes := 0.0
	var ancienne_vitesse := 0.0
	var camera_precedente := Vector3.ZERO
	var rig_precedent := Basis.IDENTITY
	var vue_precedente := Basis.IDENTITY
	var pas_camera_max := 0.0
	var recul_min := INF
	var hauteur_max := 0.0
	var ticks := 0
	var capture := false
	for tick in 12000:
		var d := piste.curve.get_closest_offset(kart.position)
		parcours += wrapf(d - precedent, -longueur / 2, longueur / 2)
		precedent = d
		var pose: Transform3D = piste.repere(d)
		mesures.actif = tick > 30 and absf(pose.basis.z.y) > 0.02
		mesures.region = "montee" if -pose.basis.z.y > 0 else "descente"
		var avance := clampf(kart.velocity.length() * 0.33, 5, 12)
		var cible: Transform3D = piste.repere(d + avance)
		var angle := pose.basis.z.angle_to(piste.repere(d + 18).basis.z)
		var vitesse := lerpf(kart.stats.vitesse_max, 15.0 + cc * 0.006, smoothstep(0.10, 0.65, angle))
		var cmd := kart.commandes
		cmd.gaz = minf(1, vitesse / kart.stats.vitesse_max)
		cmd.frein = 1.0 if kart.velocity.length() > vitesse + 5 else 0.0
		var but := kart.to_local(cible.origin)
		cmd.direction = clampf(atan2(but.x, -but.z) * 3.3, -1, 1)
		await physics_frame
		await process_frame
		var requete := PhysicsRayQueryParameters3D.create(kart.position + Vector3.UP * 0.5,
				kart.position - Vector3.UP * 5, 1)
		var touche := kart.get_world_3d().direct_space_state.intersect_ray(requete)
		var hauteur: float = INF if touche.is_empty() else kart.position.y - touche.position.y
		var recul := (camera.global_position - kart.position).dot(kart.global_basis.z)
		var pas_camera := camera.global_position.distance_to(camera_precedente)
		var rig_angle := rad_to_deg(rig.global_basis.get_rotation_quaternion().angle_to(rig_precedent.get_rotation_quaternion()))
		var camera_angle := rad_to_deg(camera.global_basis.get_rotation_quaternion().angle_to(vue_precedente.get_rotation_quaternion()))
		if tick > 30:
			if not kart.au_sol:
				air += 1
			elif not kart.is_on_floor():
				contacts += 1
			if cmd.frein == 0 and kart.au_sol:
				pertes = maxf(pertes, ancienne_vitesse - kart.velocity.length())
			pas_camera_max = maxf(pas_camera_max, pas_camera)
			recul_min = minf(recul_min, recul)
			if hauteur != INF:
				hauteur_max = maxf(hauteur_max, hauteur)
		fichier.store_csv_line(PackedStringArray([str(cc), str(tick), str(d), str(kart.position.x), str(kart.position.y), str(kart.position.z), str(int(kart.au_sol)), str(int(kart.is_on_floor())), str(kart.velocity.length()), str(kart.vitesse_approche.length()), str(kart.normale_sol.y), str(-pose.basis.z.y), str(hauteur), str(recul), str(pas_camera), str(rig_angle), str(camera_angle), str(camera.v_offset), str(kart.get_floor_normal().y)]))
		ancienne_vitesse = kart.velocity.length()
		camera_precedente = camera.global_position
		rig_precedent = rig.global_basis
		vue_precedente = camera.global_basis
		ticks = tick + 1
		if visuel and not capture and d > 2124.0 and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(prefixe + ".png")
			capture = true
		if parcours >= (140.0 if visuel else longueur):
			break
		if kart.position.y < pose.origin.y - 5:
			break
	var termine := parcours >= (140.0 if visuel else longueur)
	var bilan := {"cc": cc, "tour": termine, "parcours_m": parcours,
			"temps_s": ticks / 60.0, "air_ticks": air, "contact_sonde_seule_ticks": contacts,
			"perte_vitesse_max_m_s_tick": pertes, "camera_pas_max_m": pas_camera_max,
			"camera_recul_min_m": recul_min, "hauteur_sol_max_m": hauteur_max}
	bilan["rendu_pentes"] = mesures.bilan()
	resultats.append(bilan)
	print(JSON.stringify(bilan))
	verifier(termine, "%d cc : parcours incomplet à %s" % [cc, kart.position])
	verifier(air == 0, "%d cc : %d pas sans contact pendant le tour" % [cc, air])
	if "--mesure" not in OS.get_cmdline_user_args():
		var rendu := mesures.bilan()
		if absf(rendu.fps - 120.0) < .1:
			verifier(mesures.maxima[0] < .08, "%d cc : correction de position trop brusque" % cc)
			verifier(mesures.maxima[1] < .8, "%d cc : orientation visuelle trop brusque" % cc)
			verifier(mesures.maxima[3] < 2.5, "%d cc : saccade du kart à l'écran" % cc)
	camera.free()
	mesures.free()
	kart.free()


func hauteur_sol(kart: Kart) -> float:
	var touche := kart.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(kart.position + Vector3.UP * .5,
			kart.position - Vector3.UP * 8, 1))
	return INF if touche.is_empty() else kart.position.y - float(touche.position.y)


func sauter(cc: int, distance: float, propulsion := false) -> void:
	var kart := creer(cc, distance)
	kart.bloque = true
	for i in 30:
		await physics_frame
	verifier(kart.au_sol, "Saut : départ sans appui à %.1f m" % distance)
	var reference := hauteur_sol(kart)
	kart.bloque = false
	kart.commandes.gaz = .6
	kart.velocity = -piste.repere(distance).basis.z * kart.stats.vitesse_max * .6
	var receptions := [0]
	kart.atterrissage.connect(func(_force: float): receptions[0] += 1)
	if propulsion:
		kart.propulser(kart.velocity + Vector3.UP * kart.stats.saut * 2)
	else:
		kart.commandes.derapage_appui = true
	var air := 0
	var hauteur := 0.0
	var recu := false
	for i in 180:
		await physics_frame
		kart.commandes.derapage_appui = false
		if not kart.au_sol:
			air += 1
		var h := hauteur_sol(kart)
		if h != INF:
			hauteur = maxf(hauteur, h - reference)
		if air > 0 and kart.au_sol:
			recu = true
			break
	var bilan := {"cc": cc, "essai": "propulsion" if propulsion else "saut",
			"distance_m": distance, "air_ticks": air, "hauteur_gain_m": hauteur,
			"reception": recu, "signaux_reception": receptions[0]}
	resultats.append(bilan)
	print(JSON.stringify(bilan))
	verifier(recu and air >= 4 and hauteur > .18 and receptions[0] > 0,
			"%d cc saut/propulsion à %.1f m : %s" % [cc, distance, bilan])
	kart.free()


func caler_pont(phase: float) -> void:
	var club := piste.get_node("Bifurcation")
	club.temps = (TAU + phase) / 1.35
	club._animer()
	await physics_frame
	await physics_frame


func pont_immobile(cc: int) -> void:
	await caler_pont(0.0)
	var kart := creer(cc, 1915.0)
	kart.position = Vector3(185, 56.2, -418)
	var club := piste.get_node("Bifurcation")
	var ecart := 0.0
	var air := 0
	for tick in 600:
		await physics_frame
		if tick > 30:
			var hauteur: float = club.retour(kart.transform, false).origin.y - .25
			ecart = maxf(ecart, absf(kart.position.y - hauteur))
			air += int(not kart.au_sol)
	var bilan := {"cc": cc, "essai": "pont_immobile", "duree_s": 10,
			"ecart_max_m": ecart, "air_ticks": air}
	resultats.append(bilan)
	print(JSON.stringify(bilan))
	verifier(ecart < .1 and air == 0, "%d cc : maintien sur pont %s" % [cc, bilan])
	kart.free()


func traverser_pont(cc: int, phase: float) -> void:
	await caler_pont(phase)
	var kart := creer(cc, 1850.0)
	kart.commandes.gaz = 1.0
	kart.velocity = -kart.global_basis.z * kart.stats.vitesse_max * .8
	var air := 0
	var ecart := 0.0
	var termine := false
	for tick in 600:
		await physics_frame
		if tick > 10:
			air += int(not kart.au_sol)
			ecart = maxf(ecart, hauteur_sol(kart))
		if kart.position.z > -307:
			termine = true
			break
	var bilan := {"cc": cc, "essai": "pont_traversee", "phase_rad": phase,
			"termine": termine, "air_ticks": air, "ecart_max_m": ecart}
	resultats.append(bilan)
	print(JSON.stringify(bilan))
	verifier(termine and air == 0 and ecart < .35, "%d cc : traversée pont %s" % [cc, bilan])
	kart.free()


func verifier(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		erreurs += 1
