extends SceneTree
## Banc natif solo avec les quatre fantômes du jeu et un humain immobile par défaut.
const ControlePont := preload("res://tests/controle_pont.gd")
const MEDAILLES := ["diamant", "or", "argent", "bronze"]
var replacements := {}
var evenements_replacement := []
var erreurs: Array[String] = []

## Le kart humain freine sur les premières lattes au deuxième tour. Les fantômes
## sont incorporels, mais la présence du joueur retarde réellement la fermeture.
class JoueurPont extends "res://bots/medaille.gd":
	func lire(delta: float) -> void:
		remettre_a_zero()
		if partie.phase != "en_cours":
			return
		var v: Node = course.variante
		var pos: Vector3 = v.to_local(kart.global_position)
		var d: float = v.PONT.get_closest_offset(pos)
		if course.pilotes[id].tour == 2 and v.sur_pont(pos, d) and (v.phase < 3 or v.age_phase < 4.5):
			frein = float(kart.vitesse_avant > 2.0)
			return
		super.lire(delta)

func _initialize() -> void:
	create_timer(330).timeout.connect(func():
		print("QUATUOR ", JSON.stringify({"valide": false, "erreurs": ["timeout du banc"]}))
		quit(2))
	lancer.call_deferred()

func verifier(condition: bool, message: String) -> void:
	if not condition and message not in erreurs:
		erreurs.append(message)

func commandes_normales(c: KartInput) -> bool:
	return is_finite(c.direction) and absf(c.direction) <= 1 and is_finite(c.gaz) and c.gaz >= 0 and c.gaz <= 1 and is_finite(c.frein) and c.frein >= 0 and c.frein <= 1 and not c.retour_appui and not c.objet_appui

func lancer() -> void:
	seed(441)
	RenderingServer.render_loop_enabled = false
	root.get_node("Compte").url_api = "http://127.0.0.1:1/api"
	var args := OS.get_cmdline_user_args()
	var occuper := "--pont-occupe" in args
	var reel := "--reel-quatuor" in args
	var relance := "--relance-quatuor" in args
	verifier(Engine.time_scale == 1.0 and Engine.physics_ticks_per_second == 60, "cadence physique différente de 60 Hz")
	var partie: Node
	if reel:
		change_scene_to_file("res://bots/demarrage.tscn")
		while not root.has_node("Accueil/Partie"):
			await process_frame
		partie = root.get_node("Accueil/Partie")
	else:
		# Comme le banc trio : éviter le préchauffage graphique du menu en accéléré.
		partie = load("res://partie/partie.tscn").instantiate()
		partie.serveur = true
		partie.solo = true
		root.add_child(partie)
	while partie.phase not in ["balade", "depart"]:
		await physics_frame
	if partie.phase == "balade":
		partie.course.basculer_pret()
	while partie.phase != "depart":
		await physics_frame
	var course: Node = partie.course
	if occuper and not course.variante:
		push_error("--pont-occupe exige le Circuit GooGoo")
		quit(2)
		return
	var karts := {}
	var humain: Kart
	for kart: Kart in partie.get_node("Karts").get_children():
		if not kart.fantome:
			verifier(humain == null, "plus d'un humain")
			humain = kart
			kart.commandes.suspendu = true
			if occuper:
				kart.commandes = JoueurPont.new()
				kart.add_child(kart.commandes)
			continue
		var medaille: String = kart.get_meta("bot_medaille", "")
		verifier(medaille in MEDAILLES and not karts.has(medaille), "identité fantôme inattendue: " + medaille)
		karts[medaille] = kart
	verifier(karts.size() == 4 and humain != null, "effectif différent d'un humain et quatre fantômes")
	verifier(course.speedrun and course.nombre_humains() == 1, "mode Speedrun solo attendu")
	verifier(partie.identites.is_empty(), "identité authentifiée interdite dans le banc")
	var identites := {}
	for medaille: String in karts:
		identites[medaille] = karts[medaille].get_instance_id()
	var depart_preparation := {}
	if relance:
		# Rouler une demi-seconde avant le vrai RPC local de relance Speedrun.
		# Seul le décompte est court-circuité dans le mode accéléré.
		if not reel:
			partie.fin_ms = 0
		while partie.phase == "depart":
			await physics_frame
		for i in 30:
			await physics_frame
		for medaille: String in karts:
			depart_preparation[medaille] = {"au_sol": karts[medaille].is_on_floor(), "pas": course.pas}
		verifier(course.peut_recommencer(), "relance refusée par le jeu")
		course.demander_recommencer()
		verifier(partie.phase == "depart", "relance sans retour au départ")
	var fiches := {}
	var pilotes := {}
	var lectures := {}
	var lecture_pas := {}
	var piste: String = course.chemin.get_file().get_basename()
	var hybride_attendu: bool = piste != "googoo" and (piste != "empire" or course.cylindree == 1000) and "--fantomes-physiques" not in args
	var portes := {}
	var progression := {}
	var barrieres := {}
	var positions := {}
	var franchissements := []
	var commandes_valides := {}
	for medaille: String in karts:
		var kart: Kart = karts[medaille]
		verifier(kart.get_instance_id() == identites[medaille], "kart remplacé à la relance: " + medaille)
		verifier(kart.velocity == Vector3.ZERO and kart.collision_mask == 1, "état grille invalide: " + medaille)
		verifier(partie.places[int(str(kart.name))] == 0 and kart.global_position.is_equal_approx(course.piste.grille[0].global_position), "départ commun case 1 absent: " + medaille)
		replacements[medaille] = 0
		kart.replace.connect(func():
			replacements[medaille] += 1
			var e: Dictionary = course.pilotes[int(str(kart.name))]
			evenements_replacement.append({"medaille": medaille, "pas": course.pas - 1, "course_pas": course.pas, "temps_arrivee_ms": e.temps,
				"apres_arrivee": e.temps > 0, "tour": e.tour, "porte": e.porte, "position": str(kart.global_position)}))
		fiches[medaille] = course.pilotes[int(str(kart.name))]
		portes[medaille] = 0
		progression[medaille] = true
		commandes_valides[medaille] = true
		barrieres[medaille] = 0
		positions[medaille] = kart.global_position
		var c: Node = kart.commandes
		pilotes[medaille] = {"script": c.get_script().resource_path}
		lectures[medaille] = kart.trajectoire_active()
		lecture_pas[medaille] = 0
		verifier(lectures[medaille] == hybride_attendu, "mode de conduite inattendu: " + medaille)
		for propriete in ["trace", "trace_grille", "trace_relance", "guide", "guide_humain"]:
			if propriete in c:
				var ressource: Resource = c.get(propriete)
				pilotes[medaille][propriete] = ressource.resource_path if ressource else ""
	if not reel:
		partie.fin_ms = 0
	var origine: Vector3 = humain.global_position if humain else Vector3.ZERO
	var mouvement_humain := 0.0
	var chronos := {}
	var gaz_premier := {}
	var passages := {}
	var total: int = course.tours * course.piste.portes.size()
	var tick := -1
	var fermeture := -1.0
	var derive_horloge_max_ms := 0.0
	while tick < 18000 and chronos.size() < karts.size():
		await physics_frame
		if partie.phase == "depart":
			continue
		tick = course.pas - 1
		if reel and tick >= 0:
			derive_horloge_max_ms = maxf(derive_horloge_max_ms, absf(Time.get_ticks_msec() - course.debut - tick * 1000.0 / 60))
		if humain:
			var ecart := humain.global_position - origine
			mouvement_humain = maxf(mouvement_humain, Vector2(ecart.x, ecart.z).length())
			if course.variante and course.variante.acces_ferme and fermeture < 0:
				fermeture = course.variante.age_phase
			if not occuper:
				verifier(humain.commandes.gaz == 0 and humain.commandes.frein == 0, "humain reçoit des commandes")
		for medaille: String in karts:
			var kart: Kart = karts[medaille]
			var e: Dictionary = fiches[medaille]
			if kart.trajectoire_active():
				lecture_pas[medaille] += 1
			verifier(kart.trajectoire_active() == hybride_attendu, "bascule de conduite inattendue: " + medaille)
			commandes_valides[medaille] = commandes_valides[medaille] and commandes_normales(kart.commandes)
			if course.variante and course.chemin.contains("/googoo/"):
				var nombre := ControlePont.franchissements(course.variante, positions[medaille], kart.global_position)
				barrieres[medaille] += nombre
				if nombre:
					var saut_physique: bool = not kart.is_on_floor() and positions[medaille].distance_to(kart.global_position) < 8 and commandes_normales(kart.commandes)
					for evenement: Dictionary in evenements_replacement:
						if evenement.medaille == medaille and evenement.pas >= tick - 1:
							saut_physique = false
					if medaille == "diamant":
						verifier(saut_physique, "franchissement Diamant sans saut physique normal")
					franchissements.append({"medaille": medaille, "pas": tick, "saut_physique": saut_physique, "exception_diamant": medaille == "diamant" and saut_physique, "au_sol": kart.is_on_floor(), "direction": kart.commandes.direction, "gaz": kart.commandes.gaz, "frein": kart.commandes.frein, "tour": e.tour, "porte": e.porte, "nombre": nombre,
						"avant": str(positions[medaille]), "apres": str(kart.global_position), "temps_arrivee_ms": e.temps, "apres_arrivee": e.temps > 0})
			positions[medaille] = kart.global_position
			if tick >= 1 and not gaz_premier.has(medaille):
				gaz_premier[medaille] = kart.commandes.gaz
			var secteur: int = total if e.temps else (e.tour - 1) * course.piste.portes.size() + e.porte
			if secteur != portes[medaille] and secteur != portes[medaille] + 1:
				progression[medaille] = false
			portes[medaille] = secteur
			if not chronos.has(medaille) and e.temps:
				chronos[medaille] = {"ms": e.temps, "pas": tick, "simulation_ms": roundi(tick * 1000.0 / 60)}
				passages[medaille] = e.passages.duplicate()
		if partie.phase == "scores":
			break
	var etats_finaux := {}
	var remises_avant := {}
	var remises_apres := {}
	for medaille: String in karts:
		var kart: Kart = karts[medaille]
		etats_finaux[medaille] = {"position": str(kart.global_position), "tour": fiches[medaille].tour, "porte": fiches[medaille].porte, "gaz": kart.commandes.gaz, "vitesse": kart.velocity.length()}
		verifier(chronos.has(medaille), "arrivée absente: " + medaille)
		verifier(progression[medaille] and portes[medaille] == total, "portes invalides: " + medaille)
		remises_avant[medaille] = 0
		remises_apres[medaille] = 0
		for evenement: Dictionary in evenements_replacement:
			if evenement.medaille == medaille:
				if evenement.apres_arrivee:
					remises_apres[medaille] += 1
				else:
					remises_avant[medaille] += 1
		verifier(remises_avant[medaille] == 0, "replacements avant arrivée: %s (%d)" % [medaille, remises_avant[medaille]])
		verifier(remises_apres[medaille] == 0, "replacements après arrivée: %s (%d)" % [medaille, remises_apres[medaille]])
		verifier(commandes_valides[medaille], "commandes anormales: " + medaille)
		if medaille != "diamant":
			verifier(barrieres[medaille] == 0, "barrières fermées franchies: %s (%d)" % [medaille, barrieres[medaille]])
		verifier(not fiches[medaille].abandon, "abandon: " + medaille)
		if chronos.has(medaille):
			verifier(passages[medaille].size() == course.tours and passages[medaille][-1] == chronos[medaille].ms, "passages invalides: " + medaille)
			if reel:
				verifier(absi(chronos[medaille].ms - chronos[medaille].simulation_ms) <= 100, "horloge serveur éloignée du temps physique: " + medaille)
	if occuper:
		verifier(fermeture > course.variante.AVERTISSEMENT + 1, "fermeture insuffisamment retardée")
	else:
		verifier(mouvement_humain <= 0.1, "humain déplacé horizontalement de %.3f m" % mouvement_humain)
	var ecarts := []
	for i in MEDAILLES.size() - 1:
		var rapide: String = MEDAILLES[i]
		var lent: String = MEDAILLES[i + 1]
		if not chronos.has(rapide) or not chronos.has(lent):
			continue
		var cle := "ms" if reel else "simulation_ms"
		var a: int = chronos[rapide][cle]
		var b: int = chronos[lent][cle]
		ecarts.append({"rapide": rapide, "lent": lent, "delta_ms": b - a, "pourcent": 100.0 * (b - a) / maxf(a, 1), "ordre": a < b})
		verifier(a < b, "ordre inversé ou égal: %s >= %s" % [rapide, lent])
	if reel:
		verifier(derive_horloge_max_ms <= 100, "surcharge ou dérive horloge supérieure à 100 ms")
	var erreurs_course := erreurs.filter(func(e: String): return not e.begins_with("replacements après arrivée:"))
	print("QUATUOR ", JSON.stringify({"piste": course.chemin.get_file().get_basename(), "cc": course.cylindree,
		"reel": reel, "relance": relance, "chronos": chronos, "lectures": lectures, "lecture_pas": lecture_pas, "derive_horloge_max_ms": derive_horloge_max_ms, "portes": portes, "progression": progression,
		"total_portes": total, "tours": course.tours, "replacements": replacements, "gaz_premier": gaz_premier,
		"commandes_valides": commandes_valides, "replacements_avant_arrivee": remises_avant, "replacements_apres_arrivee": remises_apres, "valide_course": erreurs_course.is_empty(), "erreurs_course": erreurs_course, "evenements_replacement": evenements_replacement, "etats_finaux": etats_finaux, "passages_ms": passages, "barrieres_fermees": barrieres, "franchissements": franchissements, "pilotes": pilotes, "preparation_relance": depart_preparation,
		"fermeture_s": fermeture, "humain_deplacement_m": mouvement_humain, "ecarts": ecarts, "erreurs": erreurs, "valide": erreurs.is_empty()}))
	multiplayer_poll = false
	for lecteur in root.find_children("*", "AudioStreamPlayer", true, false) + root.find_children("*", "AudioStreamPlayer3D", true, false):
		lecteur.stop()
		lecteur.stream = null
	if reel:
		current_scene.queue_free()
	else:
		partie.queue_free()
	await process_frame
	await process_frame
	root.multiplayer.multiplayer_peer.close()
	root.multiplayer.auth_callback = Callable()
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(2.5).timeout
	if not reel:
		OS.delay_msec(250)
		await process_frame
	quit(0 if erreurs.is_empty() else 1)
