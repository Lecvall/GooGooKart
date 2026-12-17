extends SceneTree
## Cas limites de la revue, avec de vrais événements clavier, souris et manette.
## godot --path goo-goo-kart -s tests/essai_revue_limites.gd ; GGK_UI_CAPTURES=dossier pour les photos.
const PISTE := "googoo"
var erreurs := 0
var controles := 0
var dossier := OS.get_environment("GGK_UI_CAPTURES")

func _initialize() -> void:
	create_timer(420).timeout.connect(func():
		printerr("ÉCHEC : délai dépassé")
		quit(2))
	essayer.call_deferred()

func verifier(ok: bool, detail: String) -> void:
	controles += 1
	if not ok:
		erreurs += 1
		printerr("ÉCHEC : ", detail)

func photo(nom: String) -> void:
	if dossier.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))

func accueil() -> Node:
	return root.get_node_or_null("Accueil")

func touche(code: Key, presse := true) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = presse
	Input.parse_input_event(ev)
	await process_frame
	await process_frame

func appui(code: Key) -> void:
	await touche(code, true)
	await touche(code, false)

func bouton_manette(bouton: JoyButton) -> void:
	for presse in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = bouton
		ev.pressed = presse
		Input.parse_input_event(ev)
		await process_frame
		await process_frame

func stick(valeur: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = JOY_AXIS_LEFT_X
	ev.axis_value = valeur
	Input.parse_input_event(ev)
	await process_frame

func cliquer(b: Control) -> void:
	verifier(b != null and b.is_visible_in_tree(), "Bouton cliquable visible")
	if not b:
		return
	var point := b.get_global_rect().get_center()
	var mouvement := InputEventMouseMotion.new()
	mouvement.position = point
	Input.parse_input_event(mouvement)
	for presse in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = point
		ev.global_position = point
		ev.pressed = presse
		Input.parse_input_event(ev)
		await process_frame
		await process_frame

func bouton_texte(parent: Node, texte: String) -> Button:
	for b: Button in parent.find_children("*", "Button", true, false):
		if b.text == texte and b.is_visible_in_tree():
			return b
	return null

func lignes_bots() -> Array:
	return accueil().interface.page.find_children("*", "Button", true, false).filter(
		func(b: Button): return b.tooltip_text == "Revoir la course des bots")

func ligne_bot(medaille: String) -> Button:
	var noms: Array = accueil().interface.page.find_children("*", "Label", true, false).filter(func(l: Label): return l.text == "Bot " + medaille)
	assert(noms.size() == 1)
	return lignes_bots().filter(func(b: Button): return is_equal_approx(b.position.y, noms[0].position.y))[0]

func ouvrir_classements() -> void:
	while not accueil() or not accueil().interface:
		await process_frame
	var interface: Control = accueil().interface
	interface.piste_id = PISTE
	interface.cylindree = 1000
	interface.classements()
	await create_timer(1.5).timeout

## ancienne : partie précédente, éventuellement déjà libérée.
func partie_en(phase: String, ancienne = null) -> Node:
	while true:
		var partie: Node = accueil().partie
		if partie and is_instance_valid(partie) and not is_same(partie, ancienne) and partie.is_inside_tree() \
				and partie.course and partie.phase == phase and partie.hud:
			return partie
		await process_frame
	return null

func bandeau(partie: Node) -> Control:
	for n in partie.hud.find_children("*", "Control", true, false):
		if n.get_script() and n.get_script().resource_path == "res://ui/hud/revue.gd":
			return n
	return null

func suivi(partie: Node) -> String:
	var camera := root.get_viewport().get_camera_3d() as KartCamera
	for medaille: String in partie.ids_bots_medailles:
		if camera.cible == partie.get_node_or_null("Karts/" + str(partie.ids_bots_medailles[medaille])):
			return medaille
	return ""

## Course figée, bande rembobinée puis rattrapée : la simulation reprend à
## l'état exact où elle s'était figée, et les temps finaux n'en changent pas.
func marche_arriere(partie: Node, b: Control) -> void:
	var bronze: Kart = partie.get_node("Karts/" + str(partie.ids_bots_medailles.bronze))
	await appui(KEY_R)
	var pas_fige: int = b.pas
	var pose_figee: Transform3D = b.tete.bronze[0]
	verifier(paused and partie.revue_figee and b.arriere, "R : marche arrière, course figée")
	verifier(b.bouton_sens.text == "▶▶" and b.etiquette_vitesse.text == "◀ ×4", "Bouton et vitesse montrent la marche arrière (%s)" % b.etiquette_vitesse.text)
	var chrono_fige: String = b.chrono.text
	await create_timer(2.0).timeout
	verifier(b.pas == pas_fige, "Simulation figée pendant la marche arrière")
	verifier(b.curseur < pas_fige - 60, "Bande rembobinée (%d → %d)" % [pas_fige, b.curseur])
	verifier(bronze.global_position.distance_to(pose_figee.origin) > 1.0, "Bot suivi ramené en arrière")
	verifier(b.chrono.text < chrono_fige, "Chrono rembobiné (%s → %s)" % [chrono_fige, b.chrono.text])
	await photo("limites-marche-arriere")
	# Le menu par-dessus arrête la bande ; le fermer ne relance pas la course.
	await appui(KEY_ESCAPE)
	var curseur_menu: int = b.curseur
	await create_timer(0.5).timeout
	verifier(b.curseur == curseur_menu, "Bande arrêtée sous le menu")
	await appui(KEY_ESCAPE)
	verifier(paused and partie.revue_figee and b.pas == pas_fige, "Menu fermé : revue toujours figée")
	await bouton_manette(JOY_BUTTON_X)
	verifier(not b.arriere and b.bouton_sens.text == "◀◀" and b.etiquette_vitesse.text == "×4", "Ⓧ : marche avant")
	var curseur_avant: int = b.curseur
	await create_timer(0.2).timeout
	verifier(b.curseur > curseur_avant and partie.revue_figee, "La bande avance avant de rattraper la course")
	while partie.revue_figee:
		await physics_frame
	verifier(not paused and b.curseur == b.pas, "Simulation reprise au bout de la bande")
	verifier(b.pas <= pas_fige + 1, "Reprise à l'instant figé (%d / %d)" % [b.pas, pas_fige])
	await create_timer(0.5).timeout
	verifier(b.pas > pas_fige, "Course repartie")

func essayer() -> void:
	load("res://ui/hud/revue.gd").indice_vitesse = 2
	root.get_node("Compte").url_api = "http://127.0.0.1:1/api"
	change_scene_to_file("res://ui/menu.tscn")
	await ouvrir_classements()

	# 1. Clavier dans Classements : descendre jusqu'à la ligne Bot argent, valider.
	var lignes := lignes_bots()
	verifier(lignes.size() == 4, "Quatre lignes de bots")
	var focus := root.gui_get_focus_owner()
	var pas_vers := 0
	while focus != ligne_bot("argent") and pas_vers < 8:
		await appui(KEY_DOWN)
		focus = root.gui_get_focus_owner()
		pas_vers += 1
	verifier(focus == ligne_bot("argent"), "Flèche bas atteint la ligne Bot argent (%d appuis)" % pas_vers)
	# Double validation : une seule partie doit naître.
	await touche(KEY_ENTER)
	ligne_bot("argent").pressed.emit()
	await touche(KEY_ENTER, false)
	var partie := await partie_en("depart")
	verifier(accueil().get_children().filter(func(n): return n.has_method("charger_course")).size() == 1, "Une seule partie après deux validations")
	verifier(partie.revue_medaille == "argent", "Revue lancée sur le bot cliqué")

	# 2. Décompte : kart local invisible, aucune autre silhouette sur la grille.
	await RenderingServer.frame_pre_draw
	var local: Kart = partie.get_node("Karts/1")
	verifier(not local.get_node("KartRig").is_visible_in_tree(), "Kart local caché pendant le décompte")
	verifier(suivi(partie) == "argent", "Caméra sur le Bot argent dès le décompte")
	await photo("limites-decompte")

	# 3. Commandes de conduite pendant la course : le kart caché ne bouge pas.
	partie = await partie_en("en_cours")
	var b := bandeau(partie)
	# W accélère en course ; la flèche haut, elle, règle la vitesse de la revue.
	await touche(KEY_W)
	await create_timer(1.5).timeout
	await touche(KEY_W, false)
	verifier(Engine.time_scale == 1.0, "W ne change pas la vitesse de la revue")
	verifier(local.global_position.distance_to(partie.course.piste.grille[0].global_position) < 1.0, "Kart caché immobile malgré l'accélérateur")
	verifier(local.velocity.length() < 0.1, "Kart caché sans vitesse")

	# 4. Changer de bot : clavier, flèches, manette (croix et stick), souris.
	await appui(KEY_RIGHT)
	verifier(suivi(partie) == "bronze", "Flèche droite : bronze")
	await appui(KEY_D)
	verifier(suivi(partie) == "diamant", "D : diamant")
	await appui(KEY_D)
	verifier(suivi(partie) == "or", "D : or (boucle)")
	await appui(KEY_LEFT)
	verifier(suivi(partie) == "diamant", "Flèche gauche : diamant")
	await appui(KEY_LEFT)
	verifier(suivi(partie) == "bronze", "Flèche gauche : bronze")
	await bouton_manette(JOY_BUTTON_DPAD_LEFT)
	verifier(suivi(partie) == "argent", "Croix gauche : argent")
	for valeur in [0.3, 0.6, 0.8, 1.0, 0.9, 0.7]:
		await stick(valeur)
	verifier(suivi(partie) == "bronze", "Stick poussé une fois : un seul changement")
	await stick(0.0)
	await stick(1.0)
	verifier(suivi(partie) == "diamant", "Stick relâché puis repoussé : diamant")
	await stick(0.0)
	await stick(1.0)
	verifier(suivi(partie) == "or", "Stick suivant : or")
	await stick(0.0)
	await cliquer(bouton_texte(b, "◀"))
	verifier(suivi(partie) == "diamant", "Clic ◀ : diamant")
	await cliquer(bouton_texte(b, "◀"))
	verifier(suivi(partie) == "bronze", "Clic ◀ : bronze")
	await cliquer(bouton_texte(b, "▶"))
	verifier(suivi(partie) == "diamant", "Clic ▶ : diamant")
	await cliquer(bouton_texte(b, "▶"))
	verifier(suivi(partie) == "or", "Clic ▶ : or")
	verifier(local.global_position.distance_to(partie.course.piste.grille[0].global_position) < 1.0, "Kart caché toujours immobile")

	# 5. Pause par Échap : simulation et chrono figés, puis reprise.
	await appui(KEY_ESCAPE)
	verifier(partie.hud.pause_menu.visible and paused, "Échap ouvre la pause")
	var pas_pause: int = b.pas
	var position_or: Vector3 = partie.get_node("Karts/" + str(partie.ids_bots_medailles.or)).global_position
	await appui(KEY_RIGHT)
	await create_timer(1.0).timeout
	verifier(b.pas == pas_pause, "Chrono figé pendant la pause")
	verifier(partie.get_node("Karts/" + str(partie.ids_bots_medailles.or)).global_position == position_or, "Bots figés pendant la pause")
	verifier(bouton_texte(partie.hud.pause_menu, "Replacer le kart") == null and bouton_texte(partie.hud.pause_menu, "Recommencer la course") == null, "Pause sans replacement ni relance Speedrun")
	await photo("limites-pause")
	await appui(KEY_ESCAPE)
	verifier(not paused and not partie.hud.pause_menu.visible, "Échap referme la pause")
	await create_timer(0.5).timeout
	verifier(b.pas > pas_pause, "Chrono reparti après la pause")
	# Retour arrière : la touche de relance Speedrun ne fait rien en revue.
	await appui(KEY_R)
	await process_frame
	verifier(accueil().partie == partie and partie.phase == "en_cours", "R ne relance rien")

	# 6. Pause → « Revoir depuis le départ » en pleine course, bot suivi conservé.
	await appui(KEY_RIGHT)
	verifier(suivi(partie) == "argent", "Argent avant de revoir")
	await bouton_manette(JOY_BUTTON_START)
	verifier(paused, "Start ouvre la pause")
	await cliquer(bouton_texte(partie.hud.pause_menu, "Revoir depuis le départ"))
	var nouvelle := await partie_en("depart", partie)
	verifier(not paused, "Plus de pause après Revoir")
	verifier(not is_instance_valid(partie), "Ancienne partie libérée")
	verifier(nouvelle.revue_medaille == "argent", "Revoir garde le bot suivi")
	partie = nouvelle

	# 7. Pause → « Quitter la revue » pendant le décompte.
	await appui(KEY_ESCAPE)
	await cliquer(bouton_texte(partie.hud.pause_menu, "Quitter la revue"))
	while not accueil().interface:
		await process_frame
	await create_timer(1.2).timeout
	verifier(not paused, "Pas de pause laissée au menu")
	verifier(Engine.time_scale == 1.0 and Engine.physics_ticks_per_second == 60, "Vitesse normale rétablie au menu")
	verifier(accueil().interface.ecran == "classements" and accueil().interface.piste_id == PISTE and accueil().interface.cylindree == 1000, "Retour aux classements GooGoo 1000 cc")
	verifier(lignes_bots().size() == 4, "Lignes de bots de nouveau disponibles")

	# 8. Fin de course : Entrée relance, puis le bouton Classements ramène au menu.
	ligne_bot("bronze").pressed.emit()
	partie = await partie_en("en_cours")
	b = bandeau(partie)
	verifier(suivi(partie) == "bronze", "Clic sur la ligne bronze : caméra bronze")
	# Commandes affichées : celles du bot suivi, qui accélère dès le départ.
	verifier(b.commandes.kart == partie.get_node("Karts/" + str(partie.ids_bots_medailles.bronze)), "Commandes du Bot bronze affichées")
	var gaz_vu := false
	var volant_vu := false
	for i in 40:
		await physics_frame
		gaz_vu = gaz_vu or b.commandes.kart.commandes.gaz > 0.0
		volant_vu = volant_vu or absf(b.commandes.kart.commandes.direction) > 0.01
	verifier(gaz_vu and volant_vu, "Gaz et volant du bot lus par le panneau")
	await photo("limites-commandes")
	# Vitesse changée en pleine course, par toutes les commandes : temps inchangés.
	await appui(KEY_UP)
	verifier(Engine.time_scale == 2.0 and Engine.physics_ticks_per_second == 120, "Flèche haut : ×2 (×%s, %d Hz)" % [Engine.time_scale, Engine.physics_ticks_per_second])
	await create_timer(1.0).timeout
	await cliquer(bouton_texte(b, "+"))
	verifier(Engine.time_scale == 4.0 and Engine.physics_ticks_per_second == 240, "Clic + : ×4")
	await cliquer(bouton_texte(b, "+"))
	verifier(Engine.time_scale == 4.0 and b.etiquette_vitesse.text == "×4", "Pas au-delà de ×4")
	await photo("limites-vitesse-x4")
	await create_timer(2.0).timeout
	for valeur in [0.3, 0.6, 0.9, 0.7]:
		var ev := InputEventJoypadMotion.new()
		ev.axis = JOY_AXIS_LEFT_Y
		ev.axis_value = valeur
		Input.parse_input_event(ev)
		await process_frame
	verifier(Engine.time_scale == 2.0, "Stick bas une fois : ×2")
	await bouton_manette(JOY_BUTTON_DPAD_DOWN)
	await appui(KEY_DOWN)
	await cliquer(bouton_texte(b, "−"))
	await cliquer(bouton_texte(b, "−"))
	verifier(Engine.time_scale == 0.25 and Engine.physics_ticks_per_second == 15 and b.etiquette_vitesse.text == "×¼", "Jusqu'à ×¼, pas en dessous")
	verifier(is_equal_approx(partie.get_physics_process_delta_time(), 1.0 / 60.0), "Pas physique de 1/60 s à ×¼")
	await create_timer(0.5).timeout
	for i in 4:
		await appui(KEY_UP)
	verifier(Engine.time_scale == 4.0, "Retour à ×4 pour finir")
	await create_timer(4.0).timeout
	await marche_arriere(partie, b)
	while not b.termine:
		await create_timer(0.5).timeout
	# Rembobiner après l'arrivée retire le bilan, qui revient sans doublon.
	await cliquer(bouton_texte(b, "◀◀"))
	await create_timer(1.5).timeout
	verifier(not b.termine and not b.bilan.visible, "Bilan retiré avant l'arrivée de bronze")
	await cliquer(bouton_texte(b, "▶▶"))
	while partie.revue_figee:
		await physics_frame
	await process_frame
	verifier(b.termine and b.bilan.visible and b.lignes_bilan.get_child_count() == b.ordre.size(), "Bilan revenu, une ligne par concurrent (%d)" % b.lignes_bilan.get_child_count())
	var attendus := {"or": 23600, "argent": 26000, "bronze": 32867}
	for medaille: String in attendus:
		verifier(b._total(medaille) == attendus[medaille], "Temps %s identique malgré les changements de vitesse (%d)" % [medaille, b._total(medaille)])
	await appui(KEY_DOWN)
	await appui(KEY_DOWN)
	await photo("limites-bilan")
	for taille in [Vector2i(640, 360), Vector2i(800, 600), Vector2i(1366, 768)]:
		root.size = taille
		await create_timer(0.3).timeout
		var visible := root.get_visible_rect()
		var boites: Array = b.get_children().filter(func(n): return n is PanelContainer and n.visible)
		for i in boites.size():
			verifier(visible.encloses(boites[i].get_global_rect()), "%s : panneau %d dans la fenêtre" % [taille, i])
			for j in range(i + 1, boites.size()):
				if boites[i] != b.bilan and boites[j] != b.bilan:
					verifier(not boites[i].get_global_rect().intersects(boites[j].get_global_rect()), "%s : panneaux %d et %d séparés" % [taille, i, j])
		await photo("limites-bilan-%dx%d" % [taille.x, taille.y])
	root.size = Vector2i(1152, 648)
	await appui(KEY_ENTER)
	nouvelle = await partie_en("depart", partie)
	verifier(nouvelle.revue_medaille == "bronze", "Entrée en fin de course : revoir sur bronze")
	partie = nouvelle
	partie = await partie_en("en_cours")
	b = bandeau(partie)
	verifier(not b.termine, "Nouvelle revue non terminée")
	partie.hud.quitter.emit()
	while not accueil().interface:
		await process_frame
	await create_timer(1.0).timeout

	# 9. Une partie solo normale après la revue : rien n'a déteint.
	accueil().interface.jouer_solo.emit("", 0, "Essai")
	while not accueil().partie or not accueil().partie.hud:
		await process_frame
	partie = accueil().partie
	await create_timer(2.0).timeout
	await RenderingServer.frame_pre_draw
	local = partie.get_node("Karts/1")
	verifier(partie.revue.is_empty(), "Solo normal hors revue")
	verifier(Engine.time_scale == 1.0 and Engine.physics_ticks_per_second == 60, "Solo normal à vitesse normale")
	verifier(local.get_node("KartRig").is_visible_in_tree(), "Kart local visible en solo normal")
	verifier(local.commandes is PlayerKartInput, "Kart local piloté en solo normal")
	verifier((root.get_viewport().get_camera_3d() as KartCamera).cible == local, "Caméra sur le kart local en solo normal")
	verifier(partie.get_node("Karts").get_child_count() > 1, "Bots normaux présents en solo")
	print("REVUE LIMITES %s : %d contrôles, %d erreurs" % ["OK" if not erreurs else "ÉCHEC", controles, erreurs])
	quit(0 if not erreurs else 1)
