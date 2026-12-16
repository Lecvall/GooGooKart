extends SceneTree
## Revue d'une course des bots depuis Classements : vrai menu, vraie partie solo.
## godot --path goo-goo-kart -s tests/essai_revue.gd -- [piste] [indice de vitesse 0 à 4, 2 = ×1]
## GGK_UI_CAPTURES=dossier pour les photos. Les temps doivent être identiques à toute vitesse.
const REFERENCE := preload("res://ui/reference_bot_or.gd")
var erreurs := 0
var controles := 0
var dossier := OS.get_environment("GGK_UI_CAPTURES")

func _initialize() -> void:
	create_timer(400).timeout.connect(func():
		printerr("ÉCHEC : délai dépassé")
		quit(2))
	essayer.call_deferred()

func verifier(ok: bool, detail: String) -> void:
	controles += 1
	if not ok:
		erreurs += 1
		printerr("ÉCHEC : ", detail)

func photo(nom: String) -> void:
	if dossier.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	verifier(root.get_texture().get_image().save_png(dossier.path_join(nom + ".png")) == OK, "Capture " + nom)

func accueil() -> Node:
	return root.get_node_or_null("Accueil")

func essayer() -> void:
	var args := OS.get_cmdline_user_args()
	var piste: String = args[0] if not args.is_empty() else "googoo"
	var revue := load("res://ui/hud/revue.gd")
	revue.indice_vitesse = int(args[1]) if args.size() > 1 else 2
	var vitesse: float = revue.VITESSES[revue.indice_vitesse]
	# Classement hors ligne : les lignes des bots restent affichées sans les records réels.
	root.get_node("Compte").url_api = "http://127.0.0.1:1/api"
	change_scene_to_file("res://ui/menu.tscn")
	while not accueil() or not accueil().interface:
		await process_frame
	var interface: Control = accueil().interface
	interface.piste_id = piste
	interface.cylindree = 1000
	interface.classements()
	await create_timer(1.5).timeout
	var lignes: Array = interface.page.find_children("*", "Button", true, false).filter(func(b: Button): return b.tooltip_text == "Revoir la course des bots")
	verifier(lignes.size() == 3, "Trois lignes de bots cliquables (%d)" % lignes.size())
	for b: Button in lignes:
		verifier(b.size.y <= 20.5, "Ligne de bot de 20 px (%.1f)" % b.size.y)
	await photo("classements-" + piste)
	if lignes.is_empty():
		quit(1)
		return
	(lignes[0] as Button).pressed.emit()
	var partie := await _partie_en_cours()
	verifier(partie.revue == piste and partie.course.speedrun and partie.course.cylindree == 1000, "Partie de revue Speedrun 1000 cc")
	var karts: Array = partie.get_node("Karts").get_children()
	verifier(karts.size() == 4, "Trois bots et le kart local caché (%d karts)" % karts.size())
	var local: Kart = partie.get_node("Karts/1")
	await RenderingServer.frame_pre_draw
	verifier(not local.get_node("KartRig").is_visible_in_tree(), "Kart local invisible")
	var camera := root.get_viewport().get_camera_3d() as KartCamera
	var bandeau: Control = partie.hud.find_children("*", "Control", true, false).filter(func(n): return n.get_script() and n.get_script().resource_path == "res://ui/hud/revue.gd")[0]
	await process_frame
	verifier(camera and camera.cible == partie.get_node("Karts/" + str(partie.ids_bots_medailles.or)), "Caméra sur le Bot or")
	await create_timer(5.0).timeout
	await photo("revue-%s-or" % piste)
	bandeau.changer(1)
	await process_frame
	verifier(camera.cible == partie.get_node("Karts/" + str(partie.ids_bots_medailles.argent)), "Caméra sur le Bot argent")
	await create_timer(1.0).timeout
	await photo("revue-%s-argent" % piste)
	bandeau.changer(1)
	verifier(camera.cible == partie.get_node("Karts/" + str(partie.ids_bots_medailles.bronze)), "Caméra sur le Bot bronze")
	verifier(local.global_position.distance_to(partie.course.piste.grille[0].global_position) < 1.0, "Kart local resté sur la grille")
	var limite := Time.get_ticks_msec() + int(120000 / minf(vitesse, 1.0))
	# Ce que le panneau des commandes montrera : pas physiques où chaque entrée est active.
	var entrees := {}
	for medaille: String in partie.ids_bots_medailles:
		entrees[medaille] = {"gaz": 0, "frein": 0, "volant": 0, "derapage": 0, "appui": 0, "figure": 0}
	while not bandeau.termine and Time.get_ticks_msec() < limite:
		await physics_frame
		for medaille: String in entrees:
			var kart: Kart = partie.get_node("Karts/" + str(partie.ids_bots_medailles[medaille]))
			var c: KartInput = kart.commandes
			var e: Dictionary = entrees[medaille]
			e.gaz += int(c.gaz > 0.0)
			e.frein += int(c.frein > 0.0)
			e.volant += int(absf(c.direction) > 0.05)
			e.derapage += int(c.derapage)
			e.appui += int(c.derapage_appui)
			e.figure += int(kart.aura.en_vol and kart.aura.figure)
	print("ENTRÉES ", JSON.stringify(entrees))
	verifier(bandeau.termine, "Les trois bots arrivent")
	var reperes := {}
	for r: Dictionary in REFERENCE.reperes(piste, 1000):
		reperes[r.medaille] = r.temps
	var temps := {}
	for medaille: String in reperes:
		temps[medaille] = bandeau._total(medaille)
	verifier(Engine.physics_ticks_per_second == roundi(60 * vitesse) and is_equal_approx(Engine.time_scale, vitesse), "Vitesse ×%s appliquée" % vitesse)
	verifier(is_equal_approx(partie.get_physics_process_delta_time(), 1.0 / 60.0), "Pas physique de 1/60 s à ×%s" % vitesse)
	print("REVUE ", JSON.stringify({"piste": piste, "vitesse": vitesse, "temps": temps, "references": reperes}))
	for medaille: String in temps:
		# Le bandeau compte les pas physiques ; le banc du trio les trouve à moins de 100 ms du chrono.
		verifier(absi(int(temps[medaille]) - int(reperes[medaille])) <= 150, "Temps %s proche de la référence (%d / %d)" % [medaille, temps[medaille], reperes[medaille]])
	verifier(partie.phase == "en_cours", "Pas de relance automatique après l'arrivée")
	await photo("revue-%s-bilan" % piste)
	bandeau.bouton_revoir.pressed.emit()
	await process_frame
	var nouvelle := await _partie_en_cours()
	verifier(nouvelle != partie and nouvelle.revue == piste, "Revoir recharge la course")
	nouvelle.hud.quitter.emit()
	while not accueil().interface:
		await process_frame
	await create_timer(1.0).timeout
	verifier(accueil().interface.ecran == "classements" and accueil().interface.piste_id == piste, "Retour sur les classements de la piste")
	verifier(Engine.physics_ticks_per_second == 60 and Engine.time_scale == 1.0, "Vitesse normale rétablie au menu")
	print("REVUE %s : %d contrôles, %d erreurs" % ["OK" if not erreurs else "ÉCHEC", controles, erreurs])
	quit(0 if not erreurs else 1)

func _partie_en_cours() -> Node:
	var partie: Node
	while true:
		partie = accueil().partie
		if partie and is_instance_valid(partie) and partie.is_inside_tree() and partie.course and partie.phase == "en_cours" and partie.hud:
			return partie
		await process_frame
	return partie
