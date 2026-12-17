extends SceneTree
## Vrais fantômes et humain immobile, relances par les entrées du jeu.
## --essai-relances N, --pont-ferme (tablier intact), --pont-phase2.
## Ne pas employer un profil utilisateur réel ; annuaire local port 9.
var valide := true

func _initialize() -> void:
	create_timer(1600).timeout.connect(func(): quit(2))
	lancer.call_deferred()

func lancer() -> void:
	seed(441)
	RenderingServer.render_loop_enabled = false
	var args := OS.get_cmdline_user_args()
	var nombre := 2
	var option := args.find("--essai-relances")
	if option >= 0:
		nombre = int(args[option + 1])
	var reel := "--essai-reel" in args
	var coupures := PackedStringArray()
	if "--essai-coupures" in args:
		coupures = args[args.find("--essai-coupures") + 1].split(",")
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.solo = true
	root.add_child(partie)
	partie.sauvegardes_autorisees = false
	while partie.phase not in ["balade", "depart"]:
		await physics_frame
	if partie.phase == "balade":
		partie.course.basculer_pret()
	while partie.phase != "depart":
		await physics_frame
	var course: Node = partie.course
	var karts := {}
	for kart: Kart in partie.get_node("Karts").get_children():
		var medaille: String = kart.get_meta("bot_medaille", "")
		if medaille in ["or", "argent", "bronze"]:
			karts[medaille] = kart
	assert(karts.size() == 3)
	if "--essai-case2" in args:
		for medaille: String in karts:
			var kart: Kart = karts[medaille]
			partie.places[int(str(kart.name))] = 1
			kart.commandes.free()
			if medaille == "or" and course.cylindree == 1000:
				kart.commandes = preload("res://bots/or.gd").new()
			else:
				kart.commandes = preload("res://bots/medaille.gd").new()
				kart.commandes.medaille = medaille
			kart.add_child(kart.commandes)
		partie._commencer(true)
	for relance in nombre + 1:
		if relance:
			if course.speedrun:
				assert(course.peut_recommencer())
				course.demander_recommencer()
			else:
				# Entrée normale du serveur au départ d'une nouvelle Course.
				partie._commencer(true)
			if not coupures.is_empty():
				# Répéter une relance humaine au milieu d'un départ, d'une
				# dérive ou d'un saut, sans changer les commandes du joueur.
				partie.fin_ms = 0
				var restant := int(coupures[(relance - 1) % coupures.size()])
				while restant > 0:
					await physics_frame
					if partie.phase == "en_cours":
						restant -= 1
				if course.speedrun:
					course.demander_recommencer()
				else:
					partie._commencer(true)
		if not reel:
			partie.fin_ms = 0
		var fiches := {}
		var mesures := {}
		for medaille: String in karts:
			var kart: Kart = karts[medaille]
			fiches[medaille] = course.pilotes[int(str(kart.name))]
			mesures[medaille] = {"pas": 0, "portes": 0, "replacements": 0,
				"barriere_fermee": 0, "pont_ferme": 0, "pont_ouvert": 0,
				"gaz_depart": [], "abscisse_2s": 0.0, "progression": true,
				"commandes": true, "depart_pose": kart.is_on_floor(), "precedent": kart.global_position}
			kart.replace.connect(compter_replacement.bind(mesures[medaille]), CONNECT_ONE_SHOT)
		var tick := -1
		var total: int = course.tours * course.piste.portes.size()
		while tick < 18000:
			await physics_frame
			if partie.phase == "depart":
				continue
			tick += 1
			if tick == 0 and course.variante:
				if "--pont-ferme" in args:
					course.variante.appliquer([3, 5.0, 0.0, true, false, 0.0])
				elif "--pont-phase2" in args:
					course.variante.appliquer([2, 0.0, 0.0, false, false, 0.0])
			var termines := 0
			for medaille: String in karts:
				var kart: Kart = karts[medaille]
				var e: Dictionary = fiches[medaille]
				var m: Dictionary = mesures[medaille]
				if e.temps:
					termines += 1
					if m.pas == 0:
						m.pas = tick
						m.ms = e.temps
						m.passages = e.passages.duplicate()
				var secteur: int = total if e.temps else (e.tour - 1) * course.piste.portes.size() + e.porte
				m.progression = m.progression and secteur in [m.portes, m.portes + 1]
				m.portes = secteur
				var c: KartInput = kart.commandes
				m.commandes = m.commandes and is_finite(c.direction) and absf(c.direction) <= 1 and c.gaz >= 0 and c.gaz <= 1 and c.frein >= 0 and c.frein <= 1 and not c.retour_appui and not c.objet_appui
				if tick < 12:
					m.gaz_depart.append(c.gaz)
				if tick == 120:
					m.abscisse_2s = course.abscisse_kart(kart)
				if course.variante:
					var v: Node3D = course.variante
					var local := v.to_local(kart.global_position)
					var b: float = v.PONT.get_closest_offset(local)
					if v.sur_pont(local, b):
						m["pont_ferme" if v.acces_ferme else "pont_ouvert"] += 1
					# Les phases 1/2 ferment le sanctuaire et imposent le pont.
					# La phase 3 ferme le pont et ouvre le sanctuaire.
					# Les plans sont sans plafond pour détecter aussi les sauts.
					m.barriere_fermee += preload("res://tests/controle_pont.gd").franchissements(v, m.precedent, kart.global_position)
				m.precedent = kart.global_position
			if termines == 3 or partie.phase == "scores":
				break
		var bon := true
		for medaille: String in karts:
			var m: Dictionary = mesures[medaille]
			var e: Dictionary = fiches[medaille]
			bon = bon and m.pas > 0 and m.portes == total and m.replacements == 0 and m.barriere_fermee == 0 and m.progression and m.commandes and not e.abandon
			if reel and m.pas:
				bon = bon and absi(m.ms - roundi(m.pas * 1000.0 / 60)) <= 100
			m.erase("precedent")
			if karts[medaille].replace.is_connected(compter_replacement.bind(m)):
				karts[medaille].replace.disconnect(compter_replacement.bind(m))
		bon = bon and mesures.or.pas < mesures.argent.pas and mesures.argent.pas < mesures.bronze.pas
		valide = valide and bon
		print("PONT_DEPART ", JSON.stringify({"piste": course.chemin.get_file().get_basename(), "cc": course.cylindree,
			"case": 2 if "--essai-case2" in args else 1,
			"speedrun": course.speedrun, "relance": relance, "reel": reel, "ferme": "--pont-ferme" in args,
			"phase2": "--pont-phase2" in args, "mesures": mesures, "valide": bon}))
	multiplayer_poll = false
	for lecteur in root.find_children("*", "AudioStreamPlayer", true, false) + root.find_children("*", "AudioStreamPlayer3D", true, false):
		lecteur.stop()
		lecteur.stream = null
	partie.queue_free()
	await process_frame
	await process_frame
	root.multiplayer.multiplayer_peer.close()
	root.multiplayer.auth_callback = Callable()
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(2.5).timeout
	if not reel:
		OS.delay_msec(100)
		await process_frame
	quit(0 if valide else 1)

func compter_replacement(mesure: Dictionary) -> void:
	mesure.replacements += 1
