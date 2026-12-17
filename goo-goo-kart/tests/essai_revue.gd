extends SceneTree
## Revue d'une course des bots depuis Classements : vrai menu, vraie partie solo.
## godot --path goo-goo-kart -s tests/essai_revue.gd -- [piste] [indice de vitesse 0 à 4] [médaille]
## GGK_UI_PARCOURS : relance depuis la pause, avant l’arrivée. GGK_UI_URL : annuaire local.
## GGK_UI_CAPTURES=dossier pour les photos. Les temps doivent être identiques à toute vitesse.
const REFERENCE := preload("res://ui/reference_bot_or.gd")
const ORDRE := preload("res://partie/fantomes.gd").MEDAILLES
var erreurs := 0
var controles := 0
var dossier := OS.get_environment("GGK_UI_CAPTURES")

func _initialize() -> void:
	create_timer(400, true, false, true).timeout.connect(func():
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
	var depart := args[2] if args.size() > 2 else "diamant"
	var parcours := not OS.get_environment("GGK_UI_PARCOURS").is_empty()
	var connecte := not OS.get_environment("GGK_UI_CONNECTE").is_empty()
	var annuaire := OS.get_environment("GGK_UI_URL")
	var compte := root.get_node("Compte")
	compte.url_api = annuaire.trim_suffix("/salons") if not annuaire.is_empty() else "http://127.0.0.1:1/api"
	if connecte:
		verifier(await compte.connexion("Camille", "MotDePasseLocal12"), "Session locale ouverte")
	change_scene_to_file("res://ui/menu.tscn")
	while not accueil() or not accueil().interface or not accueil().menu_revele:
		await process_frame
	var interface: Control = accueil().interface
	if not interface.vitrine.chaude:
		await interface.vitrine.prete
	while interface.glissade and interface.glissade.is_running():
		await process_frame
	await create_timer(0.35, true, false, true).timeout
	interface.piste_id = piste
	interface.cylindree = 1000
	var bouton_classements: Button = interface.page.find_children("*", "Button", true, false).filter(func(b: Button): return b.text == "Classements")[0]
	bouton_classements.pressed.emit()
	await create_timer(1.0, true, false, true).timeout
	var lignes: Array = []
	var limite_menu := Time.get_ticks_msec() + 10000
	while lignes.size() < 4 and Time.get_ticks_msec() < limite_menu:
		lignes = interface.page.find_children("*", "Button", true, false).filter(func(b: Button): return b.tooltip_text == "Revoir la course des bots")
		await process_frame
	verifier(interface.ecran == "classements" and lignes.size() == 4, "Quatre lignes de bots cliquables depuis l’accueil (%d)" % lignes.size())
	verifier(compte.connecte() == connecte, "État local invité ou connecté")
	for b: Button in lignes:
		verifier(b.size.y <= 20.5, "Ligne de bot de 20 px (%.1f)" % b.size.y)
	await photo("classements-" + piste)
	var noms: Array = interface.page.find_children("*", "Label", true, false).filter(func(l: Label): return l.text == "Bot " + depart)
	if lignes.size() != 4 or noms.size() != 1:
		quit(1)
		return
	# Le classement intercale les références selon leur temps : viser le bot par son nom.
	var bouton: Button = lignes.filter(func(b: Button): return is_equal_approx(b.position.y, noms[0].position.y))[0]
	bouton.pressed.emit()
	var partie := await _partie_en_cours()
	verifier(partie.revue == piste and partie.course.speedrun and partie.course.cylindree == 1000, "Partie de revue Speedrun 1000 cc")
	var karts: Array = partie.get_node("Karts").get_children()
	verifier(karts.size() == 5, "Quatre bots et le kart local caché (%d karts)" % karts.size())
	var local: Kart = partie.get_node("Karts/1")
	await RenderingServer.frame_pre_draw
	verifier(not local.get_node("KartRig").is_visible_in_tree(), "Kart local invisible")
	var camera := root.get_viewport().get_camera_3d() as KartCamera
	var bandeau: Control = partie.hud.find_children("*", "Control", true, false).filter(func(n): return n.get_script() and n.get_script().resource_path == "res://ui/hud/revue.gd")[0]
	await process_frame
	verifier(partie.revue_medaille == depart, "Ligne ouverte sur le Bot " + depart)
	for i in ORDRE.size():
		var medaille: String = ORDRE[(ORDRE.find(depart) + i) % ORDRE.size()]
		verifier(camera and camera.cible == partie.get_node("Karts/" + str(partie.ids_bots_medailles[medaille])), "Caméra sur le Bot " + medaille)
		await create_timer(1.2, true, false, true).timeout
		await photo("revue-%s-%s" % [piste, medaille])
		if i < ORDRE.size() - 1:
			bandeau.changer(1)
	verifier(local.global_position.distance_to(partie.course.piste.grille[0].global_position) < 1.0, "Kart local resté sur la grille")
	if parcours:
		for pression in [true, false]:
			var touche := InputEventKey.new()
			touche.keycode = KEY_ESCAPE
			touche.physical_keycode = KEY_ESCAPE
			touche.pressed = pression
			Input.parse_input_event(touche)
			await process_frame
		verifier(paused, "Pause de la revue ouverte")
		var pause: Control = partie.hud.pause_menu
		var revoir: Button = pause.find_children("*", "Button", true, false).filter(func(b: Button): return b.text == "Revoir depuis le départ")[0]
		revoir.pressed.emit()
	else:
		await verifier_arrivees(partie, bandeau, piste, vitesse)
	await process_frame
	var nouvelle := await _partie_en_cours()
	var attendu: String = ORDRE[wrapi(ORDRE.find(depart) - 1, 0, ORDRE.size())]
	verifier(not is_instance_valid(partie) and nouvelle.revue == piste and nouvelle.revue_medaille == attendu, "Revoir recharge la course et conserve la caméra")
	nouvelle.hud.quitter.emit()
	while not accueil().interface:
		await process_frame
	await create_timer(1.0, true, false, true).timeout
	verifier(accueil().interface.ecran == "classements" and accueil().interface.piste_id == piste and accueil().interface.cylindree == 1000, "Retour sur les classements de la piste")
	verifier(compte.connecte() == connecte, "Compte inchangé après la revue")
	verifier(Engine.physics_ticks_per_second == 60 and Engine.time_scale == 1.0, "Vitesse normale rétablie au menu")
	await photo("retour-" + piste)
	print("REVUE %s : %d contrôles, %d erreurs" % ["OK" if not erreurs else "ÉCHEC", controles, erreurs])
	quit(0 if not erreurs else 1)

func verifier_arrivees(partie: Node, bandeau: Control, piste: String, vitesse: float) -> void:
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
	verifier(bandeau.termine, "Les quatre bots arrivent")
	var reperes := {}
	for r: Dictionary in REFERENCE.reperes(piste, 1000):
		reperes[r.medaille] = r.temps
	var temps := {}
	for medaille: String in reperes:
		temps[medaille] = bandeau._total(medaille)
	verifier(Engine.physics_ticks_per_second == roundi(60 * vitesse) and is_equal_approx(Engine.time_scale, vitesse), "Vitesse ×%s appliquée" % vitesse)
	verifier(is_equal_approx(partie.get_physics_process_delta_time(), 1.0 / 60.0), "Pas physique de 1/60 s à ×%s" % vitesse)
	print("REVUE ", JSON.stringify({"piste": piste, "vitesse": vitesse, "temps": temps, "references": reperes}))
	if not OS.get_environment("GGK_VERIFIER_CHRONOS").is_empty():
		for medaille: String in temps:
			if int(reperes[medaille]) > 0:
				verifier(absi(int(temps[medaille]) - int(reperes[medaille])) <= 150, "Temps %s proche de la référence (%d / %d)" % [medaille, temps[medaille], reperes[medaille]])
	verifier(partie.phase == "en_cours", "Pas de relance automatique après l'arrivée")
	await photo("revue-%s-bilan" % piste)
	bandeau.bouton_revoir.pressed.emit()

func _partie_en_cours() -> Node:
	var partie: Node
	while true:
		partie = accueil().partie
		if partie and is_instance_valid(partie) and partie.is_inside_tree() and partie.course and partie.phase == "en_cours" and partie.hud:
			return partie
		await process_frame
	return partie
