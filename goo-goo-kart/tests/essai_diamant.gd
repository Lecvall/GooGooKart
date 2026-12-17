extends SceneTree
## Banc local sans humain, compte ni annuaire. Voir outils/essai_medailles.py.
var replacements := 0

func _initialize() -> void:
	create_timer(310).timeout.connect(func(): quit(2))
	lancer.call_deferred()

func lancer() -> void:
	var args := OS.get_cmdline_user_args()
	assert(args.size() >= 5)
	var circuit := args[0]
	var medaille := args[1]
	var cc := int(args[2])
	var place := int(args[3]) - 1
	var speedrun := args[4] == "speedrun"
	var relance := "relance" in args
	var reel := "reel" in args
	var quatuor := "quatuor" in args
	assert(circuit in ["googoo", "hmigo", "alpinus", "blocus_2", "voie_lardon"])
	assert(medaille in ["diamant", "or", "argent", "bronze"] and place in [0, 1])
	assert(cc in [300, 500, 1000] and Engine.physics_ticks_per_second == 60)
	seed(441)
	RenderingServer.render_loop_enabled = false
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	if not partie.has_method("charger_course"):
		partie.free()
		quit(2)
		return
	partie.serveur = true
	partie.joueurs_min = 1
	root.add_child(partie)
	partie.charger_course("res://modes/course/%s/%s.tscn" % [circuit, circuit], cc, speedrun)
	var course: Node = partie.course
	course.balade_s = 0
	await physics_frame
	partie.bot_or = true
	partie.remplir_bots(0)
	var id: int = partie.id_bot_or
	var kart: Kart = partie.get_node("Karts/" + str(id))
	# La place est attribuée avant l'entrée du nouveau pilote dans l'arbre.
	partie.places[id] = place
	if medaille == "diamant":
		kart.commandes.free()
		kart.set_meta("bot_medaille", "diamant")
		kart.commandes = preload("res://bots/diamant.gd").new()
		kart.add_child(kart.commandes)
	elif medaille != "or":
		kart.commandes.free()
		var pilote := preload("res://bots/medaille.gd").new()
		pilote.medaille = medaille
		kart.commandes = pilote
		kart.add_child(pilote)
	elif place == 1 and cc == 1000:
		# Charger la trace Or de cette case comme à la création native.
		kart.commandes.free()
		kart.commandes = preload("res://bots/or.gd").new()
		kart.add_child(kart.commandes)
	if quatuor:
		partie._inscrire_kart(-2, "Or témoin", 0, true, "or")
		partie._inscrire_kart(-3, "Argent témoin", 0, false, "argent")
		partie._inscrire_kart(-4, "Bronze témoin", 0, false, "bronze")
		partie.ids_bots_medailles["diamant"] = id
	await physics_frame
	partie._commencer(true)
	if relance:
		# Une demi-seconde de conduite, puis le même kart est remis en
		# grille par le jeu, avec les contacts conservés par CharacterBody3D.
		partie.fin_ms = 0
		for i in 30:
			await physics_frame
		assert(kart.is_on_floor())
		partie._commencer(true)
	assert(kart.fantome and kart.collision_mask == 1 and kart.velocity == Vector3.ZERO)
	assert(kart.global_position.is_equal_approx(course.piste.grille[place].global_position))
	assert(course.tours == course.piste.tours and course.objets != speedrun)
	assert(partie.get_node("Karts").get_child_count() == (4 if quatuor else 1))
	if not reel:
		partie.fin_ms = 0
	kart.replace.connect(func(): replacements += 1)
	var e: Dictionary = course.pilotes[id]
	var total: int = course.tours * course.piste.portes.size()
	var portes := 0
	var tick := -1
	var gaz_premier := -1.0
	var freins := 0
	var drifts := 0
	var figures := 0
	var en_vol := false
	var commandes_valides := true
	var progression_valide := true
	var passages_pas: Array[int] = []
	var paliers := 0
	var palier_precedent := 0
	while tick < 18000:
		await physics_frame
		if partie.phase == "depart":
			continue
		tick += 1
		var c: KartInput = kart.commandes
		if gaz_premier < 0 and tick > 0:
			gaz_premier = c.gaz
		commandes_valides = commandes_valides and is_finite(c.direction) and absf(c.direction) <= 1 and c.gaz >= 0 and c.gaz <= 1 and c.frein >= 0 and c.frein <= 1 and not c.retour_appui and not c.objet_appui
		freins += int(c.frein > 0)
		drifts += int(c.derapage_appui)
		if kart.palier > palier_precedent:
			paliers += 1
		palier_precedent = kart.palier
		if en_vol and not kart.aura.en_vol and kart.aura.message.begins_with("FIGURE"):
			figures += 1
		en_vol = kart.aura.en_vol
		var secteur: int = total if e.temps else (e.tour - 1) * course.piste.portes.size() + e.porte
		if secteur != portes and secteur != portes + 1:
			progression_valide = false
		portes = secteur
		if e.tour - 1 > passages_pas.size():
			passages_pas.append(tick)
		if e.temps:
			passages_pas.append(tick)
		if replacements or e.abandon or e.temps or not progression_valide:
			break
	var valide: bool = e.temps > 0 and portes == total and not replacements and not e.abandon and progression_valide and commandes_valides
	if medaille not in ["or", "diamant"]:
		valide = valide and gaz_premier > 0 and kart.commandes.trace == null
	if reel:
		valide = valide and absi(e.temps - roundi(tick * 1000.0 / 60)) <= 100
	if speedrun:
		valide = valide and e.passages.size() == course.tours and e.passages[-1] == e.temps
	var temoins := {}
	for autre: int in course.pilotes:
		if autre != id:
			var t: Dictionary = course.pilotes[autre]
			temoins[t.bot_medaille] = {"ms":t.temps,"tour":t.tour,"porte":t.porte}
	var bilan := {"quatuor":quatuor,"temoins":temoins,"secours":kart.commandes.secours if medaille in ["or","diamant"] else 0,"aura":kart.aura.points,"piste": circuit, "medaille": medaille, "cc": cc, "case": place + 1,
		"mode": args[4], "relance": relance, "reel": reel, "ms": e.temps,
		"pas": tick, "simulation_ms": roundi(tick * 1000.0 / 60), "portes": portes, "total_portes": total,
		"tours": course.tours, "replacements": replacements, "gaz_premier": gaz_premier,
		"freins": freins, "drifts": drifts, "paliers": paliers, "figures": figures,
		"passages_ms": e.passages, "passages_pas": passages_pas, "valide": valide,
		"position_finale": str(kart.global_position), "porte_finale": e.porte}
	print("MÉDAILLE ", JSON.stringify(bilan))
	partie.queue_free()
	await process_frame
	await process_frame
	quit(0 if valide else 1)
