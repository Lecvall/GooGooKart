extends SceneTree
## godot --headless --path goo-goo-kart -s tests/essai_reglages_cylindree.gd

const Cylindree := preload("res://modes/course/cylindree.gd")
const Course := preload("res://modes/course/course.gd")
var erreurs := 0

func _initialize() -> void:
	if "--cli" in OS.get_cmdline_user_args():
		essayer_cli.call_deferred()
	else:
		essayer.call_deferred()

func essayer_cli() -> void:
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	root.add_child(partie)
	await process_frame
	partie.queue_free()
	await process_frame
	await process_frame
	quit()

func verifier(ok: bool, detail: String) -> void:
	if not ok:
		erreurs += 1
		push_error(detail)

func essayer() -> void:
	verifier(Cylindree.DEFAUT == 300 and Cylindree.FACTEURS.keys() == [300, 500, 1000], "Trois classes, 300 par défaut")
	verifier(Cylindree.impacts(Cylindree.FACTEURS[300]) == [32, 48, 64], "Distances des impacts à 300cc")
	var course := Course.new()
	verifier(course.cylindree == 300 and course.facteur == 2.0, "Course initialisée en 300cc")
	course.free()
	var menu: Control = load("res://ui/grille_depart.gd").new()
	verifier(menu.cylindree == 300, "Nouveau menu en 300cc")
	var base: KartStats = preload("res://karts/stats/standard.tres")
	var kart_test := Kart.new()
	kart_test.en_course = true
	for cc: int in Cylindree.FACTEURS:
		var facteur: float = Cylindree.FACTEURS[cc]
		var stats := Cylindree.reglages(cc)
		menu.cylindree = cc
		verifier(menu.cylindree == cc and Cylindree.normaliser(cc) == cc, "Choix conservé : %dcc" % cc)
		for champ in ["vitesse_max", "acceleration", "freinage", "turbo_impulsion", "turbo_acceleration", "gravite", "gravite_chute", "gravite_pente"]:
			verifier(is_equal_approx(stats.get(champ), base.get(champ) * facteur), "%s à %dcc" % [champ, cc])
		verifier(is_equal_approx(stats.saut * stats.saut / stats.gravite, base.saut * base.saut / base.gravite), "Hauteur de saut préservée : %dcc" % cc)
		verifier(is_equal_approx(stats.braquage, base.braquage * sqrt(facteur)) and stats.sous_virage == 0.25, "Virages à %dcc" % cc)
		verifier(is_equal_approx(stats.paliers_charge[-1], 2.6 / sqrt(facteur)), "Charge à %dcc" % cc)
		var plafond: float = {300: 0.30, 500: 0.22, 1000: 0.12}[cc]
		kart_test.stats = stats
		for points in [0.0, 50.0, 100.0]:
			kart_test.aura.points = points
			var bonus: float = plafond * points / 100.0
			verifier(is_equal_approx(kart_test.multiplicateur_vitesse(false), 1.0 + bonus), "Aura %s à %dcc" % [points, cc])
			verifier(is_equal_approx(kart_test.multiplicateur_vitesse(true), 1.26 + bonus), "Cumul additif à %dcc" % cc)
		kart_test.vitesse_avant = stats.vitesse_max * (1.26 + plafond) - 0.5
		kart_test.turbo(1.0)
		verifier(is_equal_approx(kart_test.vitesse_avant, stats.vitesse_max * (1.26 + plafond)), "Impulsion plafonnée à %dcc" % cc)
		for i in stats.paliers_turbo.size():
			verifier(is_equal_approx(stats.paliers_turbo[i], [0.55, 0.95, 1.35][i] / sqrt(facteur)), "Durée du palier %d à %dcc" % [i + 1, cc])
		stats.paliers_charge[0] = 99
		stats.paliers_turbo[0] = 99
		verifier(not is_equal_approx(Cylindree.reglages(cc).paliers_charge[0], 99), "Tableaux indépendants")
		verifier(not is_equal_approx(Cylindree.reglages(cc).paliers_turbo[0], 99), "Durées indépendantes")
	kart_test.en_course = false
	kart_test.stats = base
	verifier(is_equal_approx(kart_test.multiplicateur_vitesse(true), 1.32), "Plafond standard en Bataille, à 100 points injectés")
	kart_test.free()
	for ancien in [0, 50, 100, 150, 200, 250, -1, 999]:
		menu.cylindree = ancien
		verifier(menu.cylindree == 300 and Cylindree.normaliser(ancien) == 300, "Ancienne sélection ramenée à 300 : %d" % ancien)
		verifier(is_equal_approx(Cylindree.reglages(ancien).vitesse_max, base.vitesse_max * 2.0), "Anciennes stats ramenées à 300")
	# Ces contrôles sont créés à l'instanciation et parentés seulement dans _ready.
	for controle in [menu.page, menu.cadre, menu.requete, menu.horloge]:
		controle.free()
	menu.free()
	# Même point d'entrée que la RPC et la CLI ; inclut les karts déjà présents.
	for cc in [300, 500, 1000, 150, 250]:
		var partie: Node = load("res://partie/partie.tscn").instantiate()
		root.add_child(partie)
		var kart: Kart = load("res://karts/kart.tscn").instantiate()
		kart.name = "-1"
		var etiquette := Label3D.new()
		etiquette.name = "Pseudo"
		etiquette.text = "Test"
		kart.add_child(etiquette)
		partie.get_node("Karts").add_child(kart)
		partie.charger_course(Course.PISTE_TEST, cc, true)
		var attendu := Cylindree.normaliser(cc)
		verifier(partie.course.cylindree == attendu and partie.course.speedrun, "Chargement Speedrun : %d" % cc)
		verifier(is_equal_approx(kart.stats.vitesse_max, base.vitesse_max * Cylindree.FACTEURS[attendu]), "Kart présent raccordé : %d" % cc)
		partie.queue_free()
		await process_frame
		await process_frame
	verifier(is_equal_approx(base.vitesse_max, 14.0) and base.bonus_aura_max == 0.0
		and base.paliers_charge == PackedFloat32Array([0.75, 1.6, 2.6])
		and base.paliers_turbo == PackedFloat32Array([0.7, 1.2, 1.9]), "Bataille conserve ses réglages")
	if not erreurs:
		print("OK : choix 300/500/1000, défauts, anciennes valeurs, équilibrage et chargement réseau/Speedrun")
	quit(int(erreurs > 0))
