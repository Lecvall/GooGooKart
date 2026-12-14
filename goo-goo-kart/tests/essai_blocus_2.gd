extends SceneTree
## Depuis la racine du dépôt :
## godot --headless --fixed-fps 60 --path goo-goo-kart -s res://tests/essai_blocus_2.gd -- --mode course --piste res://modes/course/blocus_2/blocus_2.tscn --bots 2 --balade 0

## Pour la géométrie seule, remplacer les arguments après -- par --audit.
## Pour les vues, enlever --headless et utiliser -- --vues /tmp/blocus.

const PISTE := "res://modes/course/blocus_2/blocus_2.tscn"

var erreurs := 0


func _initialize() -> void:
	essayer.call_deferred()


func verifier(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		erreurs += 1


func essayer() -> void:
	if OS.get_cmdline_user_args().has("--vues") or OS.get_cmdline_user_args().has("--audit"):
		var circuit = load(PISTE).instantiate()
		root.add_child(circuit)
		await physics_frame
		await physics_frame
		if OS.get_cmdline_user_args().has("--vues"):
			await vues(circuit)
		else:
			await audit(circuit)
		quitter(circuit, int(erreurs > 0))
		return
	seed(441)
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.solo = true
	partie.serveur = true
	root.add_child(partie)
	await physics_frame
	await physics_frame
	if not partie.course or partie.course.chemin != PISTE or partie._bots().size() not in [1, 2]:
		printerr("Lancer l’essai avec --mode course --piste " + PISTE + " --bots 2 --balade 0")
		quitter(partie, 2)
		return

	var course = partie.course
	var piste: Path3D = course.piste
	var trace := piste.curve
	var haut := trace.get_point_position(8)
	var bas := trace.get_point_position(19)
	var pont := piste.get_world_3d().direct_space_state
	var rayons := [
		PhysicsRayQueryParameters3D.create(haut + Vector3.UP, haut - Vector3.UP, 1),
		PhysicsRayQueryParameters3D.create(bas + Vector3.UP * 3, bas - Vector3.UP, 1),
	]
	for i in rayons.size():
		var touche := pont.intersect_ray(rayons[i])
		var altitude := haut.y if i == 0 else bas.y
		verifier(not touche.is_empty() and absf(touche.position.y - altitude) < 0.1
			and touche.collider.name == &"ChausseeEtPasserelle", "Altitude et collision de chaussée au croisement, niveau %d" % i)
	verifier(course.tours == 3,
		"La scène doit proposer trois tours.")
	verifier(piste.call("_get_configuration_warnings").is_empty(), "La scène doit fournir ses repères Course.")

	# Le bot du jeu doit garder la main sur le kart durant tout le parcours.
	var passages := {}
	var termines := {}
	var surveilles := {}
	for id in partie._bots():
		passages[id] = {1: [false, false], 2: [false, false], 3: [false, false]}
	if partie.phase in ["balade", "depart"]:
		partie.fin_ms = Time.get_ticks_msec()
	for tick in 24000:
		await physics_frame
		for id in passages:
			var fiche: Dictionary = course.pilotes.get(id, {})
			if fiche.is_empty() or partie.phase in ["balade", "depart"] or termines.has(id):
				continue
			var tour: int = fiche.tour
			var kart: Kart = partie.get_node("Karts/" + str(id))
			if not surveilles.has(id):
				surveilles[id] = kart.position
				kart.replace.connect(func(): verifier(false, "Replacement du bot %d après %s" % [id, surveilles[id]]))
			surveilles[id] = kart.position
			if kart.au_sol:
				for niveau in 2:
					var passage := haut if niveau == 0 else bas
					var ecart := kart.global_position - passage
					if absf(ecart.y) < 0.45 and ecart.length() < 5.9 and not passages[id][tour][niveau]:
						passages[id][tour][niveau] = true
						print("Bot %d, tour %d, niveau %d roulé à y=%.2f m" % [id, tour, niveau, kart.global_position.y])
			if fiche.temps > 0:
				verifier(fiche.tour == 3 and fiche.porte == 0, "Arrivée au troisième tour.")
				for t in passages[id]:
					verifier(passages[id][t] == [true, true], "Deux niveaux à franchir au tour %d." % t)
				print("Bot %d · %.1f m · %d portes · trois tours physiques en %.1f s simulées" %
					[id, trace.get_baked_length(), course.piste.portes.size(), tick / 60.0])
				termines[id] = true
		if termines.size() == passages.size():
			quitter(partie, int(erreurs > 0))
			return
	printerr("Le bot n’a pas terminé dans le temps imparti.")
	quitter(partie, 1)


func quitter(partie: Node, code: int) -> void:
	partie.queue_free()
	await process_frame
	await process_frame
	# En mode --fixed-fps, laisser au mixeur audio le temps réel de libérer les flux Ogg.
	var fin_audio := Time.get_ticks_msec() + 180
	while Time.get_ticks_msec() < fin_audio:
		OS.delay_msec(8)
		await process_frame
	quit(code)


func vues(piste) -> void:
	var dossier := OS.get_cmdline_user_args()[-1]
	verifier(DirAccess.make_dir_recursive_absolute(dossier) == OK, dossier)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 69
	camera.near = 0.15
	var stations: PackedFloat32Array = piste.get_node("Campus").stations
	var angles := {
		"grille": -13, "s3": stations[3] - 13, "dessus": stations[7] + 1,
		"s2": stations[10], "virage": stations[13], "dessous": stations[19] - 34, "approche": stations[19] - 61,
		"amphi": stations[22] + 8, "bu": stations[26] + 1, "entree": stations[26] - 20,
		"s1": stations[30], "parking": stations[32] - 20, "velos": stations[34] - 15
	}
	for nom in angles:
		var pose: Transform3D = piste.repere(angles[nom])
		camera.transform = pose.translated_local(Vector3(0, 1.48, 0))
		camera.look_at(piste.repere(angles[nom] + 13).origin + Vector3.UP * 1.22)
		await process_frame
		await RenderingServer.frame_post_draw
		var chemin := dossier.path_join(nom + ".jpg")
		verifier(root.get_texture().get_image().save_jpg(chemin, 0.94) == OK, chemin)
		print(nom, " ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " appels, ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " triangles")


func audit(piste) -> void:
	var espace: PhysicsDirectSpaceState3D = piste.get_world_3d().direct_space_state
	var route: StaticBody3D = piste.get_node("Campus/CampusConstruit/ChausseeEtPasserelle")
	var kart = load("res://karts/kart.tscn").instantiate()
	var capsule: CollisionShape3D = kart.get_node("Collision")
	var requete := PhysicsShapeQueryParameters3D.new()
	requete.shape = capsule.shape
	requete.exclude = [route.get_rid()]
	var longueur: float = piste.curve.get_baked_length()
	var n := ceili(longueur / 0.4)
	var stations: PackedFloat32Array = piste.get_node("Campus").stations
	var plis := 0
	var precedent: Transform3D = piste.repere(0)
	var max_pente := 0.0
	for i in range(1, n + 1):
		var pose: Transform3D = piste.repere(longueur * i / n)
		max_pente = maxf(max_pente, absf(pose.basis.z.y))
		for x in [-6.4, 6.4]:
			var bord := Vector3(x, 0, 0)
			if (pose * bord - precedent * bord).dot(-pose.basis.z) <= 0:
				if plis < 10:
					print("Pli ", longueur * i / n)
				plis += 1
		precedent = pose
	print("%d profils, %d inversions, inclinaison maximale %.2f°" % [n, plis, rad_to_deg(asin(max_pente))])
	# Vérifier les vrais triangles du maillage, y compris les bandes de peinture.
	for enfant in route.get_children():
		if not enfant is MeshInstance3D:
			continue
		var faces: PackedVector3Array = enfant.mesh.get_faces()
		var inversions := 0
		for i in range(0, faces.size(), 3):
			if (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).y >= 0:
				inversions += 1
				print(faces[i], " ", faces[i+1], " ", faces[i+2])
		print("%d triangles, %d inversions" % [faces.size() / 3, inversions])
		verifier(inversions == 0, "Triangle replié")
	verifier(max_pente < 0.235, "Pente excessive")
	verifier(piste.grille.size() == 8, "Nombre de karts sur la grille")
	verifier(plis == 0, "Inversion de rive")
	for x: float in [-6.28, -5.7, -5.3, -4.7, -3.8, -3.25, -2.35, -1.2, 0, 1.2, 2.35, 3.25, 3.8, 4.7, 5.3, 5.7, 6.28]:
		var trous := 0
		var contacts := 0
		var imprevus := 0
		var ecart := 0.0
		for i in n:
			var d := longueur * i / n
			var pose: Transform3D = piste.repere(d).translated_local(Vector3(x, 0, 0))
			var p := pose.origin
			var rayon := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.15, p - Vector3.UP * 0.15, 1)
			var hit := espace.intersect_ray(rayon)
			if hit.is_empty() or hit.collider != route:
				if trous < 3:
					print("Support ", d, " ", hit.get("collider"))
				trous += 1
			else:
				ecart = maxf(ecart, absf(hit.position.y - p.y))
			requete.transform = pose.translated_local(Vector3.UP * 0.04) * capsule.transform
			var hits := espace.intersect_shape(requete, 1)
			if not hits.is_empty():
				var attendu := false
				for station in [32, 33, 34, 35]:
					var cote := -1 if station in [32, 35] else 1
					if x * cote > 2.35 and absf(d - stations[station]) < 5.3:
						attendu = true
				if not attendu:
					if imprevus == 0:
						print("Contact imprévu à ", d, " m, x=", x)
					imprevus += 1
				contacts += 1
		print("x %.2f : %d supports manquants, %d contacts, écart %.4f" % [x, trous, contacts, ecart])
		verifier(trous == 0 and ecart < 0.016, "Surface irrégulière")
		verifier(imprevus == 0, "Trajectoire obstruée")
	for place in piste.grille:
		requete.transform = place.transform * capsule.transform
		verifier(espace.intersect_shape(requete).is_empty(), str(place.name))
		var p: Vector3 = place.position
		verifier(espace.intersect_ray(PhysicsRayQueryParameters3D.create(p, p - Vector3.UP)).get("collider") == route, str(place.name))
	print("Grille vérifiée sur %d places" % piste.grille.size())
	kart.free()
	await verifier_decor(piste, n, longueur)


# Un corps de test indépendant permet aussi de détecter les décors sans collision.
func verifier_decor(piste, n: int, longueur: float) -> void:
	var campus = piste.get_node("Campus")
	var decor := StaticBody3D.new()
	decor.collision_layer = 8
	for liste in [campus.boites, campus.volumes]:
		for teinte in liste:
			for modele: Transform3D in liste[teinte]:
				if modele.origin.y > 10.9 or modele.origin.y < 0.05:
					continue
				campus.collision_boite(decor, modele.orthonormalized(), modele.basis.get_scale())
	root.add_child(decor)
	await physics_frame
	await physics_frame
	var espace := decor.get_world_3d().direct_space_state
	var gabarit := PhysicsShapeQueryParameters3D.new()
	gabarit.collision_mask = 8
	var boite := BoxShape3D.new()
	gabarit.shape = boite
	var intrusions := 0
	for i in n:
		var d := longueur * i / n
		var parking: bool = d > campus.stations[32] - 6 and d < campus.stations[35] + 6
		boite.size = Vector3(5.9 if parking else 12.74, 2.4, 0.42)
		gabarit.transform = piste.repere(d).translated_local(Vector3.UP * 1.29)
		var contacts := espace.intersect_shape(gabarit, 1)
		if not contacts.is_empty():
			if intrusions < 3:
				print("Intrusion à %.1f m, modèle en " % d, decor.get_child(contacts[0].shape).position)
			intrusions += 1
	print("%d profils avec intrusion visuelle" % intrusions)
	verifier(intrusions == 0, "Décor dans le gabarit")
	decor.queue_free()
