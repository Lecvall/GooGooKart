extends SceneTree
## godot --headless --fixed-fps 60 --path goo-goo-kart -s res://tests/essai_googoo.gd -- --mode course --piste res://modes/course/googoo/googoo.tscn --bots 1

const PISTE := "res://modes/course/googoo/googoo.tscn"
var erreurs := 0


func _initialize() -> void:
	essayer.call_deferred()


func verifier(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		erreurs += 1


func essayer() -> void:
	seed(441)
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.solo = true
	partie.serveur = true
	root.add_child(partie)
	await physics_frame
	await physics_frame
	var course: Node = partie.course
	if not course or course.chemin != PISTE or partie._bots().size() != 1:
		printerr("Lancer avec --mode course --piste %s --bots 1" % PISTE)
		quit(2)
		return
	var variante: Node = course.variante
	var piste: Path3D = course.piste
	var id: int = partie._bots()[0]
	var kart: Kart = partie.get_node("Karts/" + str(id))
	var bois_premier := "--bois" in OS.get_cmdline_user_args()
	kart.commandes.preferer_pont = bois_premier
	verifier(course.tours == 3, "Trois tours")
	verifier(get_nodes_in_group("points_cubes").size() == 18, "Six rangées de cubes")
	for p: Vector3 in [Vector3(45, 0, 28), Vector3(65, 0, 30), Vector3(75, 0, 30)]:
		verifier(not sol(piste, p).is_empty(), "La plaine doit porter plusieurs lignes : %s" % p)
	var b: Vector3 = variante.PONT.sample_baked(variante.BARRIERE + 7.0)
	verifier(sol(piste, b).get("collider") == variante.jardin.tablier, "Collision du pont ouvert")
	imprimer_distances(piste, variante)
	var dernier := Vector2i(1, 0)
	var tour_sur_bois := [false, false, false]
	var debut_branche := 0
	var remplacements := [0]
	kart.replace.connect(func(): remplacements[0] += 1)
	partie.fin_ms = Time.get_ticks_msec()
	for tick in 22000:
		await physics_frame
		var fiche: Dictionary = course.pilotes.get(id, {})
		if fiche.is_empty() or partie.phase == "depart":
			continue
		var pos := kart.global_position
		var tour: int = fiche.tour
		if variante.sur_pont(pos, variante.PONT.get_closest_offset(pos)):
			tour_sur_bois[tour - 1] = true
		var etat := Vector2i(tour, fiche.porte)
		if dernier != etat:
			print("%.2f s · tour %d porte %d · %s" % [tick / 60.0, tour, fiche.porte, pos])
			if fiche.porte == variante.FOURCHE:
				debut_branche = tick
			elif fiche.porte == variante.JONCTION:
				print("Branche %s %.3f s" % ["bois" if tour_sur_bois[tour - 1] else "intérieur", (tick - debut_branche) / 60.0])
			kart.commandes.preferer_pont = bois_premier if tour == 1 else not bois_premier
			dernier = etat
		if fiche.temps > 0:
			verifier(tour == 3 and fiche.porte == 0, "Les trois tours terminent sur la ligne")
			verifier(tour_sur_bois == [bois_premier, not bois_premier, false], "Branche roulée à chaque tour")
			verifier(variante.phase == 3 and variante.acces_ferme and variante.pont_fondu, "Accès fermé, passerelle fondue")
			verifier(sol(piste, b).is_empty(), "Collision retirée au milieu du tablier")
			verifier(remplacements[0] == 0, "Parcours complet sans replacement")
			imprimer_distances(piste, variante)
			await essayer_fermeture(course, kart, fiche, b)
			print("Trois tours physiques en %.2f s simulées" % (tick / 60.0))
			partie.queue_free()
			await process_frame
			quit(int(erreurs > 0))
			return
	printerr("Bot bloqué : ", kart.global_position, " ", dernier)
	quit(1)


func imprimer_distances(piste: Path3D, variante: Node) -> void:
	print("%.2f m le tour · %.2f m le bois · %.2f m le détour" % [
		piste.curve.get_baked_length(), variante.PONT.get_baked_length(), variante.fin_branche - variante.debut_branche])


func sol(piste: Path3D, p: Vector3) -> Dictionary:
	return piste.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(p + Vector3.UP, p - Vector3.UP * 3, 1))


func essayer_fermeture(course: Node, kart: Kart, fiche: Dictionary, b: Vector3) -> void:
	var variante: Node = course.variante
	var piste: Path3D = course.piste
	variante.reinitialiser()
	fiche.tour = 1
	fiche.porte = variante.FOURCHE
	fiche.temps = 0
	kart.global_position = b + Vector3.UP * 0.15
	variante.appliquer([3, 4.0, 29.0, false, false, 0.0])
	variante.avancer(3, course)
	await physics_frame
	verifier(variante.acces_ferme and not variante.pont_fondu, "Le retardataire déjà engagé garde le tablier")
	verifier(sol(piste, b).get("collider") == variante.jardin.tablier, "Le tablier porte encore le retardataire")
	var porte: Marker3D = piste.portes[variante.JONCTION]
	fiche.precedent = porte.to_global(Vector3(0, 0.15, 0.5))
	course.mesurer(fiche, porte.to_global(Vector3(0, 0.15, -0.5)), Time.get_ticks_msec())
	verifier(fiche.tour == 1 and fiche.porte == variante.JONCTION, "Jonction validée au premier tour pendant la phase 3")
	kart.global_position = porte.to_global(Vector3(0, 0.15, -2.0))
	variante.avancer(3, course)
	verifier(variante.pont_fondu, "Le tablier fond après le départ du dernier kart")
	fiche.porte = variante.FOURCHE
	fiche.precedent = porte.to_global(Vector3(0, -4.5, 0.5))
	course.mesurer(fiche, porte.to_global(Vector3(0, -3.2, -0.5)), Time.get_ticks_msec())
	verifier(fiche.porte == variante.FOURCHE, "Le passage sous la porte ne valide rien")
	variante.appliquer([3, 13.0, 40.0, true, false, 0.0])
	kart.global_position = b + Vector3.UP * 0.15
	variante.avancer(3, course)
	verifier(variante.pont_fondu and kart.global_position.distance_to(piste.portes[variante.FOURCHE].global_position) < 2.0,
		"Un kart arrêté est replacé sur le tronc commun avant la fonte")
	course.commencer()
	await physics_frame
	verifier(variante.phase == 1 and not variante.acces_ferme and not variante.pont_fondu, "Remise à zéro entre deux courses")
	verifier(sol(piste, b).get("collider") == variante.jardin.tablier, "Collision rétablie au départ suivant")
