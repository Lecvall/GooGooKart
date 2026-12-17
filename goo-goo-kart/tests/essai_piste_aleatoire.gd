extends SceneTree
## Partie solo normale. Seules les commandes du joueur sont pilotées ici.
const PISTE := "res://modes/course/aleatoire/aleatoire.tscn"
const PHOTOS := [0, 27, 44, 77, 116, 152, 164, 220, 277, 319, 365, 402, 429, 442, 451, 496, 507, 542,
	578, 612, 655, 690, 724, 768, 782, 796, 805, 821, 855, 902, 953, 1019, 1040]
var erreurs := 0
var partie
var piste
var joueur: Kart
var dossier := ""
var photo := 0
var vitesse_max := 0.0

func _initialize() -> void:
	executer.call_deferred()

func verifier(ok: bool, texte: String) -> void:
	if not ok:
		erreurs += 1
		push_error(texte)

func executer() -> void:
	seed(441)
	var args := OS.get_cmdline_user_args()
	if "--photos" in args:
		if args.find("--photos") + 1 == args.size() or DisplayServer.get_name() == "headless":
			printerr("L'option --photos exige un dossier et un affichage.")
			quit(2)
			return
		dossier = args[args.find("--photos") + 1]
		DirAccess.make_dir_recursive_absolute(dossier)
		RenderingServer.render_loop_enabled = false
	partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.solo = true
	partie.pilote_solo = 0
	root.add_child(partie)
	seed(441) # Tirage reproductible du bot différé, même après un nouvel import.
	await physics_frame
	await physics_frame
	var course = partie.course
	if not course or course.chemin != PISTE or course.balade_s != 0:
		printerr("Lancer avec -- --mode course --piste " + PISTE + " --bots 1 --balade 0")
		quit(2)
		return
	piste = course.piste
	joueur = partie.get_node("Karts/1")
	while not course.aura_circuits.termine:
		await physics_frame
	verifier(piste._get_configuration_warnings().is_empty(), "Repères invalides")
	verifier(piste.get_meta("nom", "") == "Le Grand Tirage", "Nom dans le statut de la partie")
	verifier(piste.grille.size() == 8 and course.tours == 3, "Grille et tours")
	verifier(get_nodes_in_group("points_cubes").size() == 15, "Points de cubes")
	print("Le Grand Tirage · %d cc · %.2f m · %d portes" % [course.cylindree, piste.curve.get_baked_length(), piste.portes.size()])
	if dossier.is_empty():
		auditer()
	await rouler()
	if dossier.is_empty():
		await relancer()
	else:
		verifier(photo == PHOTOS.size(), "Série de captures incomplète")
	partie.queue_free()
	await process_frame
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await process_frame
	await process_frame
	for i in 12:
		OS.delay_msec(16)
		await process_frame
	print("Fin · %d erreur(s)" % erreurs)
	quit(int(erreurs > 0))

func piloter() -> void:
	var d: float = partie.course.abscisse(joueur.position)
	var avance := clampf(4.0 + joueur.vitesse_avant * 0.21, 6, 18)
	vitesse_max = maxf(vitesse_max, joueur.vitesse_avant)
	var but := joueur.to_local(piste.repere(d + avance).origin)
	var angle := atan2(but.x, -but.z)
	Input.action_press("p1_accelerer")
	if joueur.aura.en_vol and not joueur.aura.figure:
		Input.action_press("p1_deraper")
	else:
		Input.action_release("p1_deraper")
	Input.action_release("p1_gauche" if angle > 0 else "p1_droite")
	Input.action_press("p1_droite" if angle > 0 else "p1_gauche", minf(1, absf(angle) * 2.7))
	if not dossier.is_empty() and photo < PHOTOS.size() and d >= PHOTOS[photo] and d < PHOTOS[photo] + 5:
		capturer(PHOTOS[photo])
		photo += 1

func capturer(metre: int) -> void:
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var fichier := dossier.path_join("%04d.jpg" % metre)
	verifier(root.get_texture().get_image().save_jpg(fichier, 0.94) == OK, fichier)
	RenderingServer.render_loop_enabled = false

func rouler() -> void:
	var passages := {}
	var envols := {}
	var termine := {}
	var course = partie.course
	for id in partie.places:
		passages[id] = 0
		envols[id] = 0
		var kart: Kart = partie.get_node("Karts/" + str(id))
		kart.saut.connect(func(): envols[id] += 1)
		kart.replace.connect(func(): verifier(termine.has(id), "Replacement %s après %s portes" % [id, passages[id]]), CONNECT_ONE_SHOT)
	partie.fin_ms = Time.get_ticks_msec()
	for pas in 15000:
		await physics_frame
		if partie.phase == "depart":
			continue
		piloter()
		for id in passages:
			if termine.has(id):
				continue
			var e: Dictionary = course.pilotes[id]
			if e.porte != passages[id] % piste.portes.size():
				passages[id] += 1
				verifier(e.porte == passages[id] % piste.portes.size(), "Porte hors séquence")
			if e.temps > 0:
				verifier(e.tour == 3 and passages[id] == 3 * piste.portes.size(), "Trois tours incomplets")
				verifier(envols[id] >= 3, "Sauts non réalisés")
				print("Pilote %d · %d portes · %d sauts · %.2f s simulées" % [id, passages[id], envols[id], pas / 60.0])
				termine[id] = true
		if termine.size() == passages.size():
			break
	verifier(termine.size() == passages.size(), "Arrivées manquantes : %s" % [passages])
	verifier(joueur.aura.points > 0, "Aucune figure réussie en course")
	print("Joueur · %.2f m/s en pointe · %.0f points d’aura" % [vitesse_max, joueur.aura.points])
	for action in ["p1_deraper", "p1_accelerer", "p1_gauche", "p1_droite"]:
		Input.action_release(action)

func relancer() -> void:
	partie._commencer(true)
	verifier(partie.phase == "depart" and joueur.position.is_equal_approx(piste.grille[0].position), "Retour en grille")
	partie.fin_ms = Time.get_ticks_msec()
	await physics_frame
	await physics_frame
	verifier(partie.phase == "en_cours", "Relance du départ")
	# Franchir deux portes puis sortir physiquement du viaduc, au-delà
	# du rail mais en deçà de la distance de replacement latéral.
	var e: Dictionary = partie.course.pilotes[1]
	for i in 300:
		piloter()
		await physics_frame
		if e.porte >= 2 and joueur.au_sol:
			break
	verifier(e.porte == 2, "Deux portes après la relance")
	var retour: Vector3 = partie.course._retour(e).origin
	joueur.reapparaitre(piste.repere(piste.distances[2] + 4).translated_local(Vector3(9, 0, 0)))
	joueur.aura.points = 40
	Input.action_release("p1_accelerer")
	var chute := false
	for i in 90:
		await physics_frame
		chute = chute or joueur.position.y < retour.y - 3.0
		if joueur.position.distance_to(retour) < 0.4:
			break
	verifier(chute and e.porte == 2 and joueur.position.distance_to(retour) < 0.4 and joueur.aura.points == 30, "Chute, pénalité et replacement")
	Input.action_press("p1_accelerer")
	for i in 150:
		await physics_frame
		if e.porte == 3:
			break
	Input.action_release("p1_accelerer")
	verifier(e.porte == 3, "Reprise après chute")
	var plaques := 0
	for plaque in piste.get_node("Viaduc").get_children():
		if plaque is Area3D:
			plaques += 1
			joueur.reapparaitre(plaque.global_transform.translated_local(Vector3.UP * 0.08))
			for i in 4:
				await physics_frame
			verifier(joueur.turbo_actif(), "Plaque turbo inactive à %s" % plaque.position)
	verifier(plaques == 3, "Nombre de plaques")
	print("Relance, chute, reprise et plaques contrôlées")

func auditer() -> void:
	var espace := joueur.get_world_3d().direct_space_state
	var viaduc = piste.get_node("Viaduc")
	var longueur: float = piste.curve.get_baked_length()
	var pente := 0.0
	var rayon := INF
	var erreur := 0.0
	var rayons := 0
	var requete := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1)
	for rampe in partie.course.aura_circuits.rampes:
		for enfant in rampe.get_children():
			if enfant is StaticBody3D:
				var exceptions := requete.exclude
				exceptions.append(enfant.get_rid())
				requete.exclude = exceptions
	for metre in ceili(longueur):
		var pose: Transform3D = piste.repere(metre)
		pente = maxf(pente, absf(pose.basis.z.y))
		var angle := pose.basis.z.angle_to(piste.repere(metre + 4).basis.z)
		rayon = minf(rayon, 4.0 / maxf(angle, 0.001))
		for x in [-4.5, 0, 4.5]:
			var p := pose * Vector3(x, 0, 0)
			requete.from = p + Vector3.UP
			requete.to = p + Vector3.DOWN
			var touche := espace.intersect_ray(requete)
			rayons += 1
			if touche.is_empty() or touche.collider != viaduc or touche.normal.y < 0.98:
				verifier(false, "Chaussée interrompue au mètre %d, x=%s" % [metre, x])
				return
			erreur = maxf(erreur, absf(touche.position.y - p.y))
	verifier(erreur < 0.05, "Écart vertical excessif")
	var ecart_mur := 0.0
	for metre in ceili(longueur):
		var pose: Transform3D = piste.repere(metre)
		for cote in [-1, 1]:
			requete.from = pose * Vector3(0, 0.24, 0)
			requete.to = pose * Vector3(cote * (viaduc.rive + 0.5), 0.24, 0)
			var touche := espace.intersect_ray(requete)
			if touche.is_empty() or touche.collider != viaduc or absf(touche.normal.y) > 0.2:
				verifier(false, "Glissière interrompue au mètre %d, côté %d" % [metre, cote])
				return
			var largeur := absf((pose.affine_inverse() * touche.position).x)
			ecart_mur = maxf(ecart_mur, absf(largeur - viaduc.rive))
	verifier(ecart_mur < 0.025, "Écart latéral des glissières : %.3f m" % ecart_mur)
	for d in piste.distances:
		var repere: Transform3D = piste.repere(d)
		requete.from = repere * Vector3(0, 1.0, -1.0)
		requete.to = repere * Vector3(0, -1.0, -1.0)
		var touche := espace.intersect_ray(PhysicsRayQueryParameters3D.create(requete.from, requete.to, 1))
		verifier(not touche.is_empty() and touche.collider == viaduc, "Replacement sur un obstacle")
	print("%d rayons · écart vertical %.3f m · pente %.1f° · rayon min. sur 4 m %.1f m" % [rayons, erreur, rad_to_deg(asin(pente)), rayon])
