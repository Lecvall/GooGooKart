extends SceneTree
## Un tour physique par stratégie. La cible géométrique est commune.
const PISTES := ["hmigo", "blocus_2", "alpinus", "voie_lardon", "googoo", "aleatoire"]
const LIMITE := 7200

class Pilote extends "res://bots/or.gd":
	var aura_fixe := 0.0
	var strategie := 0

	func _ready() -> void:
		super._ready()
		trace = null
		trace_grille = null
		trace_relance = null
		profil = Vector4(0.65, 2.2, 0.15, 3)
		reglage = Vector4(1, 1, 0, 1)

	func lire(delta: float) -> void:
		remettre_a_zero()
		if partie.phase != "en_cours":
			return
		kart.aura.points = aura_fixe
		var vitesse := maxf(kart.vitesse_avant, 0)
		var stats := kart.stats
		var d: float = course.abscisse_kart(kart)
		var normale := kart.up_direction
		var avant := (-kart.global_basis.z).slide(normale).normalized()
		var droite := avant.cross(normale)
		var avance := clampf(4.0 + vitesse * 0.23, 6.0, 16.0)
		var vers := (cible(d, avance) - kart.global_position).slide(normale)
		var angle := atan2(vers.dot(droite), vers.dot(avant))
		var courbure := 2.0 * sin(clampf(angle, -PI / 2.0, PI / 2.0)) / maxf(vers.length(), 2.0)
		var lacet := vitesse * courbure
		var capacite := deg_to_rad(stats.braquage) * stats.facteur_braquage(1.0) * (1.0 - stats.sous_virage)
		var seuil_frein := 1.15
		if kart.derape and strategie == 1:
			seuil_frein = 1.5
		var limite := capacite * seuil_frein / maxf(absf(courbure), 0.001)
		direction = clampf(angle * 2.9, -1.0, 1.0)
		gaz = 1.0
		if vitesse > maxf(limite + 1.5, stats.vitesse_max * 0.35):
			gaz = 0.0
			frein = 1.0
		var pont: bool = course.variante and d > course.variante.debut_branche - 30 and d < course.variante.fin_branche + 5
		saut = maxf(0.0, saut - delta)
		if strategie >= 0 and not pont:
			if kart.derape:
				# Piloter le taux de lacet en anticipant la course du volant.
				var taux := lacet * sens
				var neutre := deg_to_rad(stats.derapage_neutre) * (1.0 - stats.sous_virage)
				var gain := deg_to_rad((stats.derapage_serre if taux > neutre else stats.derapage_ouvert) - stats.derapage_neutre)
				var cible_volant := signf(taux - neutre) * absf(taux - neutre) / absf(gain * (1.0 - stats.sous_virage))
				direction = sens * clampf(cible_volant, -1.0, 1.0)
				var seuil_sortie := -0.55 if strategie == 0 else -0.40 if strategie == 1 else -0.95
				derapage = kart.palier < 3 and taux > seuil_sortie and frein == 0.0
			elif saut > 0.0:
				direction = sens
				derapage = true
			elif kart.au_sol and vitesse >= stats.vitesse_max * 0.62 and frein == 0.0 and kart.turbo_restant < (0.18 if strategie == 2 else 0.12):
				var loin := (cible(d, avance * (2.5 if strategie == 1 else 1.8)) - kart.global_position).slide(normale)
				var virage := atan2(loin.dot(droite), loin.dot(avant))
				var entrer := absf(virage) > 0.16 and absf(angle) < 0.45 and angle * virage >= 0.0
				if strategie == 2:
					entrer = absf(virage) > 0.12 and absf(angle) < 0.28 and absf(lacet) < capacite * 0.52 and angle * virage > -0.05
				if entrer:
					sens = signf(virage)
					saut = 2.0 * stats.saut / stats.gravite + 0.06
					direction = sens
					derapage = true
					derapage_appui = true
		# La touche sert aussi aux figures en vol, dans les deux conditions.
		if kart.aura.en_vol and not kart.au_sol and not kart.aura.figure and kart.aura.age < 0.2:
			derapage_appui = not appui_precedent
			derapage = false
		appui_precedent = derapage_appui

func _initialize() -> void:
	lancer.call_deferred()

func lancer() -> void:
	RenderingServer.render_loop_enabled = false
	root.get_node("Compte").url_api = "http://127.0.0.1:1/api"
	var args := OS.get_cmdline_user_args()
	var pistes := PISTES if args.is_empty() else [args[0]]
	var cylindrees := [300, 500, 1000] if args.size() < 2 or args[1] == "tout" else [args[1].to_int()]
	var auras := [0, 50, 100] if args.size() < 3 or args[2] == "tout" else [args[2].to_int()]
	var strategies := PackedStringArray(["-1", "0", "1", "2"]) if args.size() < 4 else args[3].split(",")
	for piste: String in pistes:
		for cc: int in cylindrees:
			for aura: int in auras:
				for strategie in strategies:
					await mesurer(piste, cc, aura, strategie.to_int())
	quit()

func mesurer(piste: String, cc: int, aura: int, strategie: int) -> void:
	seed(441)
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.joueurs_min = 1
	root.add_child(partie)
	partie.charger_course("res://modes/course/%s/%s.tscn" % [piste, piste], cc, false, false)
	partie.course.balade_s = 0
	await process_frame
	partie.remplir_bots(1)
	var kart: Kart = partie.get_node("Karts").get_child(0)
	var ancien := kart.commandes
	var pilote := Pilote.new()
	pilote.aura_fixe = aura
	pilote.strategie = strategie
	kart.commandes = pilote
	kart.add_child(pilote)
	ancien.free()
	while partie.phase != "depart":
		await physics_frame
	partie.fin_ms = 0
	var evenements := {"replacements": 0, "chocs": 0, "paliers": [0, 0, 0]}
	kart.replace.connect(func(): evenements.replacements += 1)
	kart.choc.connect(func(_force: float, _normale: Vector3): evenements.chocs += 1)
	kart.derapage_fin.connect(func(palier: int):
		if palier > 0:
			evenements.paliers[palier - 1] += 1)
	var pas := 0
	var turbo := 0
	var en_derapage := 0
	var freins := 0
	var sorties := 0
	var avant_hors_piste := false
	var fiche: Dictionary = {}
	while pas < LIMITE:
		await physics_frame
		if partie.phase == "depart":
			continue
		fiche = partie.course.pilotes.get(int(str(kart.name)), {})
		if fiche.is_empty() or fiche.tour > 1 or fiche.temps or fiche.abandon:
			break
		pas += 1
		turbo += int(kart.turbo_actif())
		en_derapage += int(kart.derape)
		freins += int(kart.commandes.frein > 0.0)
		sorties += int(kart.hors_piste and not avant_hors_piste)
		avant_hors_piste = kart.hors_piste
	print("ÉQUILIBRAGE ", JSON.stringify({"piste": piste, "cc": cc, "aura": aura,
		"derapage": strategie >= 0, "strategie": strategie, "pas_derapage": en_derapage, "pas": pas,
		"fini": fiche.get("tour", 0) > 1 or fiche.get("temps", 0) > 0,
		"porte": fiche.get("porte", -1), "turbo": turbo, "freins": freins, "sorties": sorties,
		"chocs": evenements.chocs, "replacements": evenements.replacements, "paliers": evenements.paliers}))
	partie.queue_free()
	await process_frame
	await process_frame
