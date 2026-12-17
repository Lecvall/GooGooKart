extends SceneTree
## Contrôle local des deux bords. Voir design/audit-conduite.md pour les commandes.

const CIRCUITS := ["googoo", "hmigo", "blocus_2", "alpinus", "voie_lardon", "aleatoire", "empire"]
const CYLINDREE := preload("res://modes/course/cylindree.gd")
const TRAJECTOIRE := preload("res://bots/trajectoire.gd")
const TRACE_COURSE := preload("res://modes/course/trace_course.gd")
const DELTA := 1.0 / 60.0
const DUREE := 12

class KartMesure extends Kart:
	var avant_reaction: Vector3
	var contacts: Array
	var glisse_active := true

	func _traiter_chocs(approche: Vector3, delta: float) -> void:
		avant_reaction = velocity
		contacts = []
		for i in get_slide_collision_count():
			var choc := get_slide_collision(i)
			var corps := choc.get_collider() as Node
			contacts.append({
				"normale": choc.get_normal(), "point": choc.get_position(),
				"corps": str(corps.get_path()) if corps else "",
				"forme": choc.get_collider_shape_index(),
			})
		super._traiter_chocs(approche, delta)

	func _reprendre_glisse(approche: Vector3, delta: float) -> bool:
		return glisse_active and super._reprendre_glisse(approche, delta)

var piste
var kart: KartMesure
var espace: PhysicsDirectSpaceState3D
var longueur: float
var circuit: String
var photo := PackedStringArray()
var compte: Dictionary
var banc := ""
var dossier_banc := ""
var tour := false
var erreurs := 0
var sans_glisse := false

func _initialize() -> void:
	executer.call_deferred()

func executer() -> void:
	var args := OS.get_cmdline_user_args()
	if "--sans-glisse" in args:
		sans_glisse = true
		args.remove_at(args.find("--sans-glisse"))
	if not args.is_empty() and args[0] == "--photo":
		if args.size() not in [5, 8] or args[1] not in CIRCUITS or DisplayServer.get_name() == "headless":
			printerr("--photo CIRCUIT MÈTRE CÔTÉ FICHIER.jpg [X Y Z] (avec affichage)")
			quit(2)
			return
		photo = args
		args = PackedStringArray([photo[1]])
	elif not args.is_empty() and args[0] == "--banc":
		if args.size() not in [2, 3] or (args.size() == 3 and DisplayServer.get_name() == "headless"):
			printerr("--banc FICHIER-TRACE [DOSSIER-PHOTOS]")
			quit(2)
			return
		banc = args[1]
		if args.size() == 3:
			dossier_banc = args[2]
		args = PackedStringArray(["googoo"])
	elif args == PackedStringArray(["--tour"]):
		tour = true
		args = PackedStringArray(["aleatoire"])
	elif args.is_empty():
		args = PackedStringArray(CIRCUITS)
	for nom in args:
		if nom not in CIRCUITS:
			printerr("Circuit inconnu : ", nom)
			quit(2)
			return
		await controler(nom)
	quit(int(erreurs > 0))

func controler(nom: String) -> void:
	circuit = nom
	seed(441)
	piste = load("res://modes/course/%s/%s.tscn" % [nom, nom]).instantiate()
	root.add_child(piste)
	# Les scènes avec tablier mobile sont mesurées à leur état de départ.
	# PROCESS_MODE_DISABLED retirerait les corps du monde physique.
	for corps in piste.find_children("*", "CollisionObject3D", true, false):
		corps.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	piste.process_mode = Node.PROCESS_MODE_DISABLED
	var scene := preload("res://karts/kart.tscn").instantiate()
	kart = KartMesure.new()
	kart.glisse_active = not sans_glisse
	kart.collision_layer = 0
	kart.collision_mask = 1
	kart.add_child(scene.get_node("Collision").duplicate())
	if not dossier_banc.is_empty():
		kart.skin = preload("res://karts/pilotes.gd").skin(0)
		kart.add_child(scene.get_node("KartRig").duplicate())
	scene.free()
	kart.commandes = KartInput.new()
	kart.add_child(kart.commandes)
	root.add_child(kart)
	kart.set_physics_process(false)
	if piste.gravite_piste:
		kart.piste_gravite = piste
	longueur = piste.curve.get_baked_length()
	espace = piste.get_world_3d().direct_space_state
	await physics_frame
	await physics_frame
	if not photo.is_empty():
		await photographier(float(photo[2]), int(photo[3]), photo[4])
	elif not banc.is_empty():
		await comparer()
	elif tour:
		tour_complet()
	else:
		compte = {"stations": 0, "mur": 0, "sol_absent": 0, "lancements": 0, "contacts": 0}
		var reglages := {}
		for cc in [300, 500, 1000]:
			reglages[cc] = CYLINDREE.reglages(cc)
		for i in ceili(longueur):
			var d := i * longueur / ceili(longueur)
			for cote in [-1, 1]:
				compte.stations += 1
				var repere := pose(d)
				var profil := rive(d, cote, repere)
				if not profil.mur.is_empty():
					compte.mur += 1
				var x: float = profil.x
				var p := repere * Vector3(x, 0, 0)
				var sol := appui(p, repere.basis.y)
				if sol.is_empty():
					compte.sol_absent += 1
					signalement("sol absent près du bord", d, cote, p, {})
					continue
				verifier_sol(d, cote, repere, sol)
				for cc in reglages:
					kart.stats = reglages[cc]
					for drift: bool in [false, true]:
						rouler(d, cote, repere, profil.mur, sol, cc, drift)
		var guides := 0
		var compatibles := 0
		for cc in [300, 500, 1000]:
			for medaille in TRAJECTOIRE.MEDAILLES:
				var guide = TRAJECTOIRE.charger(circuit, cc, medaille)
				if guide:
					guides += 1
					compatibles += int(guide.compatible(piste, piste.tours))
		print("BILAN ", JSON.stringify({"circuit": circuit, "longueur": longueur, "comptes": compte,
			"guides": guides, "compatibles": compatibles, "geometrie": TRAJECTOIRE.geometrie(piste)}))
	kart.free()
	piste.free()
	await process_frame

func pose(d: float) -> Transform3D:
	return piste.global_transform * piste.repere(d)

func rayon(a: Vector3, b: Vector3) -> Dictionary:
	return espace.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))

func appui(p: Vector3, haut: Vector3) -> Dictionary:
	var sol := rayon(p + haut * 1.35, p - haut * 1.35)
	return sol if not sol.is_empty() and sol.normal.dot(haut) > 0.57 else {}

func rive(d: float, cote: int, repere: Transform3D) -> Dictionary:
	var largeur: float = piste.largeur * 0.5
	match circuit:
		"googoo":
			var l: Vector2 = piste.get_node("Variante/Jardin").largeurs(piste.curve, d)
			largeur = l.x if cote < 0 else l.y
		"voie_lardon":
			largeur = 9.6
		"hmigo":
			largeur = 19.0 # Les planchers débordent des portes de course.
	var mur := {}
	for h: float in [0.24, 0.47]:
		var touche := rayon(repere * Vector3(0, h, 0), repere * Vector3(cote * (largeur + 1.5), h, 0))
		if not touche.is_empty() and touche.normal.dot(repere.basis.x * cote) < -0.25 and absf(touche.normal.dot(repere.basis.y)) < 0.68:
			if mur.is_empty() or repere.origin.distance_squared_to(touche.position) < repere.origin.distance_squared_to(mur.position):
				mur = touche
	var x := largeur - 0.67
	if not mur.is_empty():
		x = absf((repere.affine_inverse() * mur.position).x) - 0.58
		if circuit == "aleatoire":
			var retrait := largeur - x - 0.58
			compte["retrait_max"] = maxf(compte.get("retrait_max", 0.0), retrait)
			if retrait > 0.10:
				signalement("surépaisseur", d, cote, mur.position, {"retrait": retrait})
	return {"x": x * cote, "mur": mur}

func verifier_sol(d: float, cote: int, repere: Transform3D, sol: Dictionary) -> void:
	var haut := repere.basis.y
	var p: Vector3 = sol.position
	var angle: float = sol.normal.dot(haut)
	var avance := (-repere.basis.z).slide(sol.normal).normalized() * 0.35
	var apres := appui(p + avance, haut)
	if not apres.is_empty():
		var hauteur: float = (apres.position - p).dot(haut)
		if absf(hauteur - avance.dot(haut)) > 0.14:
			signalement("marche à vérifier", d, cote, p, {"hauteur": hauteur,
				"appui": str(sol.collider.get_path()), "suivant": str(apres.collider.get_path()),
				"normale": xyz(sol.normal), "alignement": angle})

func rouler(d: float, cote: int, repere: Transform3D, mur: Dictionary, sol: Dictionary, cc: int, drift: bool) -> void:
	var haut: Vector3 = sol.normal
	var tangent := (-repere.basis.z).slide(haut).normalized()
	var vers_mur := repere.basis.x * cote
	if not mur.is_empty():
		vers_mur = -(mur.normal as Vector3).slide(haut).normalized()
		tangent = haut.cross(vers_mur) * cote
	var incident := (tangent + vers_mur * tan(deg_to_rad(6.0))).normalized()
	var cap := incident
	if drift:
		cap = cap.rotated(haut, -cote * atan(kart.stats.derapage_glisse))
	lancer(sol.position, haut, cap, incident, cote, drift)
	compte.lancements += 1
	var signales := {}
	var touche_mur := false
	var stagnation := 0
	for pas in DUREE:
		var p := kart.global_position
		var etait_au_sol := kart.au_sol
		kart._physics_process(DELTA)
		var ligne := kart.up_direction
		var entree := kart.vitesse_approche.slide(ligne)
		var vitesse := entree.length()
		var moteur := kart.avant_reaction.slide(ligne).length()
		var sortie := kart.velocity.slide(ligne).length()
		var mouvement := kart.global_position - p
		var murs := kart.contacts.filter(func(c): return absf(c.normale.dot(ligne)) < 0.57)
		touche_mur = touche_mur or not murs.is_empty()
		var types: Array[String] = []
		if vitesse > 8.0 and sortie < vitesse * 0.35:
			types.append("arrêt net")
		if touche_mur and mouvement.slide(ligne).length() < 0.035:
			stagnation += 1
			if stagnation == 3:
				types.append("blocage")
		else:
			stagnation = 0
		if murs.size() > 1 and (murs[0].normale as Vector3).dot(murs[-1].normale) < 0.999 and sortie < vitesse * 0.8:
			types.append("arête")
		if etait_au_sol and not kart.au_sol and kart.velocity.dot(ligne) > 1.5:
			types.append("décollage")
		if (mouvement - kart.vitesse_approche * DELTA).dot(ligne) > 0.14 and (kart.au_sol or not murs.is_empty()):
			types.append("saut vertical")
		var angle := 0.0
		for contact in murs:
			angle = maxf(angle, rad_to_deg(asin(clampf(-entree.normalized().dot(contact.normale), 0.0, 1.0))))
		for type in types:
			if signales.has(type):
				continue
			signales[type] = true
			signalement(type, d, cote, kart.global_position, {"cc": cc, "dérapage": drift, "pas": pas, "entrée": vitesse,
				"après glissement": moteur, "sortie": sortie, "trajet": xyz(mouvement), "angle": angle,
				"contacts": kart.contacts.map(func(c): return [c.corps, c.forme, xyz(c.normale), xyz(c.point)])})
	compte.contacts += int(touche_mur)

func lancer(p: Vector3, haut: Vector3, cap: Vector3, incident: Vector3, cote: int, drift: bool) -> void:
	kart.reapparaitre(Transform3D(Basis.looking_at(cap, haut), p + haut * 0.008))
	kart.force_update_transform()
	kart.au_sol = true
	kart.normale_sol = haut
	kart._contact_a_reprendre = false
	kart.derape = drift
	kart.sens_derapage = cote
	kart.velocity = incident * kart.stats.vitesse_max
	kart.commandes.gaz = 1.0
	kart.commandes.derapage = drift
	kart.commandes.direction = -cote if drift else 0

func comparer() -> void:
	kart.stats = CYLINDREE.reglages(500)
	var repere := pose(25.99409)
	var profil := rive(25.99409, -1, repere)
	var p: Vector3 = appui(repere * Vector3(profil.x, 0, 0), Vector3.UP).position
	var normal: Vector3 = profil.mur.normal
	var tangent := Vector3.UP.cross(normal)
	var incident := (tangent - normal * tan(deg_to_rad(6.0))).normalized()
	var progressions := {}
	var traces := {}
	for variante in ["rasant-avant", "rasant-apres", "libre", "face-avant", "face-apres"]:
		kart.glisse_active = not variante.ends_with("avant")
		var cap := -normal if variante.begins_with("face") else incident
		var origine := p
		if variante == "libre":
			origine += normal * 5.0
			cap = tangent
		lancer(origine, Vector3.UP, cap, cap, -1, false)
		var trace = TRACE_COURSE.new()
		var minimum := INF
		var contacts := 0
		for pas in range(31):
			if pas % TRACE_COURSE.PAS == 0:
				trace.ajouter(kart)
			if pas == 30:
				break
			kart._physics_process(DELTA)
			var vitesse := kart.velocity.slide(Vector3.UP).length()
			minimum = minf(minimum, vitesse)
			contacts += int(kart.contacts.any(func(c): return absf(c.normale.y) < 0.57))
			if variante.begins_with("rasant") and pas == 9:
				print("ARÊTE ", JSON.stringify({"cas": variante, "entrée": kart.vitesse_approche.length(),
					"après glissement": kart.avant_reaction.length(), "sortie": vitesse, "xyz": xyz(kart.global_position)}))
				if not dossier_banc.is_empty():
					await photographier_banc(p + tangent * 5.0, repere.basis, variante, vitesse)
		progressions[variante] = (kart.global_position - origine).dot(cap if variante.begins_with("face") else tangent)
		traces[variante] = TRAJECTOIRE.empreinte(trace.octets)
		print("BANC ", JSON.stringify({"cas": variante, "min_v": minimum, "contacts": contacts,
			"progression": progressions[variante], "trace": traces[variante]}))
		if variante == "rasant-avant":
			if not FileAccess.file_exists(banc):
				var fichier := FileAccess.open(banc, FileAccess.WRITE)
				if fichier:
					fichier.store_buffer(trace.octets)
				else:
					echouer("Écriture impossible : " + banc)
		if variante == "rasant-apres":
			var ancien = TRACE_COURSE.depuis(FileAccess.get_file_as_bytes(banc))
			if not ancien:
				echouer("Trace illisible : " + banc)
				continue
			ancien.appliquer(kart, 30, 60)
			print("RECORD ", JSON.stringify({"point_final": xyz(kart.global_position),
				"trace": TRAJECTOIRE.empreinte(ancien.octets)}))
	if progressions["rasant-apres"] <= progressions["rasant-avant"] or progressions["rasant-apres"] >= progressions.libre:
		echouer("La progression après correction doit rester entre le blocage initial et la voie libre.")
	if traces["face-apres"] != traces["face-avant"]:
		echouer("La trace du choc de face a changé.")

func tour_complet() -> void:
	kart.stats = CYLINDREE.reglages(300)
	var repere := pose(0)
	var meilleur_libre := INF
	var meilleur_mur := INF
	for x: float in [-5.9, 0.0, 5.9, -6.56, 6.56]:
		var bord := absf(x) > 6.0
		var sol := appui(repere * Vector3(x, 0, 0), repere.basis.y)
		var cap := (-repere.basis.z).slide(sol.normal).normalized()
		lancer(sol.position, sol.normal, cap, cap, int(signf(x)), false)
		var d := 0.0
		var abscisse := 0.0
		var ecart_max := 0.0
		var vitesse_min := INF
		var contacts := 0
		var pas := 0
		while abscisse < longueur and pas < 4800:
			var avance := clampf(2.5 + kart.velocity.length() * 0.14, 4.0, 7.0)
			var cible := kart.to_local(pose(d + avance) * Vector3(x, 0.0, 0.0))
			kart.commandes.direction = clampf(atan2(cible.x, -cible.z) * 2.8, -1, 1)
			kart.commandes.gaz = 1.0
			kart._physics_process(DELTA)
			pas += 1
			var suivante: float = piste.curve.get_closest_offset(piste.to_local(kart.global_position))
			abscisse += wrapf(suivante - d, -longueur / 2.0, longueur / 2.0)
			d = suivante
			var ecart := absf((pose(d).affine_inverse() * kart.global_position).x - x)
			ecart_max = maxf(ecart_max, ecart)
			vitesse_min = minf(vitesse_min, kart.velocity.length())
			contacts += int(kart.contacts.any(func(c): return absf(c.normale.y) < 0.57))
			if ecart > 2.0 or not kart.au_sol:
				break
		print("TOUR ", JSON.stringify({"décalage": x, "temps": pas * DELTA, "m": abscisse,
			"écart max": ecart_max, "vitesse min": vitesse_min, "contacts": contacts}))
		if abscisse < longueur or bord != (contacts > 0):
			echouer("Le tour au décalage %.2f m ne remplit pas les conditions de l'essai." % x)
		elif bord:
			meilleur_mur = minf(meilleur_mur, pas * DELTA)
		else:
			meilleur_libre = minf(meilleur_libre, pas * DELTA)
	if meilleur_mur < meilleur_libre:
		echouer("Le meilleur tour de bord dépasse la meilleure ligne sans contact.")

func echouer(message: String) -> void:
	erreurs += 1
	printerr(message)

func xyz(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]

func signalement(type: String, d: float, cote: int, p: Vector3, details: Dictionary) -> void:
	details.merge({"type": type, "circuit": circuit, "m": d, "côté": cote, "xyz": xyz(p)})
	compte[type] = compte.get(type, 0) + 1
	print("POINT ", JSON.stringify(details))

func photographier(d: float, cote: int, fichier: String) -> void:
	compte = {}
	var repere := pose(d)
	var profil := rive(d, cote, repere)
	var cible := repere * Vector3(profil.x, 0.0, 0.0)
	var sol := appui(cible, repere.basis.y)
	if not sol.is_empty():
		cible = sol.position
	var marque: MeshInstance3D
	if photo.size() == 8:
		cible = Vector3(float(photo[5]), float(photo[6]), float(photo[7]))
		marque = MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.16
		sphere.height = 0.32
		marque.mesh = sphere
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color.ORANGE_RED
		mat.no_depth_test = true
		marque.material_override = mat
		root.add_child(marque)
		marque.position = cible + repere.basis.y * 0.20
	await photographier_position(cible, repere.basis, cote, fichier)
	if marque:
		marque.free()

func photographier_banc(cible: Vector3, base: Basis, cas: String, vitesse: float) -> void:
	var texte := Label.new()
	texte.position = Vector2(24, 22)
	texte.add_theme_font_size_override("font_size", 22)
	texte.add_theme_constant_override("outline_size", 6)
	texte.text = "GooGoo · 500 cc · pas 10 · %s : %.1f m/s" % ["avant" if cas.ends_with("avant") else "après", vitesse]
	root.add_child(texte)
	await photographier_position(cible, base, -1, dossier_banc.path_join(cas + ".jpg"))
	texte.free()

func photographier_position(cible: Vector3, base: Basis, cote: int, fichier: String) -> void:
	var vue := Camera3D.new()
	vue.fov = 53
	root.add_child(vue)
	vue.look_at_from_position(cible + base * Vector3(-3.3 * cote, 3.2, 4.7),
		cible - base.z * 1.5, base.y)
	for i in 3:
		await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_jpg(fichier, 0.87) != OK:
		echouer("Écriture impossible : " + fichier)
	vue.free()
