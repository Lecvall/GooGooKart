## Vérifie la pause, les préférences et les transitions des effets du HUD.
extends SceneTree

var dossier := "/tmp/claude-1000/s/649980178419/scratchpad/rendus/ui/"

func _initialize() -> void:
	essayer.call_deferred()

func capture(nom: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier + nom + ".png")

func bouton_manette(bouton: JoyButton, presse: bool) -> void:
	var evenement := InputEventJoypadButton.new()
	evenement.button_index = bouton
	evenement.pressed = presse
	Input.parse_input_event(evenement)
	Input.flush_buffered_events()

func essayer() -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	root.size = Vector2i(1152, 648)
	var commandes := root.get_node("Commandes")
	var sauvegarde := FileAccess.get_file_as_bytes(commandes.FICHIER) if FileAccess.file_exists(commandes.FICHIER) else PackedByteArray()
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.solo = true
	partie.serveur = true
	partie.maximum = 1 # Les effets du HUD sont exercés sans les attaques aléatoires des bots.
	root.add_child(partie)
	for i in 12:
		await physics_frame
	var hud = partie.hud
	assert(hud != null)
	var menu = hud.pause_menu
	var echap := InputEventKey.new()
	echap.physical_keycode = KEY_ESCAPE
	echap.pressed = true
	root.push_input(echap, true)
	assert(menu.visible and paused)
	await capture("pause")
	await process_frame
	assert(root.gui_get_focus_owner().text == "Reprendre")
	bouton_manette(JOY_BUTTON_DPAD_DOWN, true)
	bouton_manette(JOY_BUTTON_DPAD_DOWN, false)
	assert(root.gui_get_focus_owner().text == "Paramètres")
	bouton_manette(JOY_BUTTON_A, true)
	bouton_manette(JOY_BUTTON_A, false)
	assert(root.gui_get_focus_owner().text == "Retour", "A doit ouvrir les paramètres.")
	await process_frame
	bouton_manette(JOY_BUTTON_A, true)
	bouton_manette(JOY_BUTTON_A, false)
	assert(root.gui_get_focus_owner().text == "Paramètres", "A doit revenir sur Paramètres.")
	menu.options()
	await capture("parametres")
	menu.confirmer()
	await capture("confirmation")
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	start.pressed = true
	root.push_input(start, true)
	assert(not menu.visible and not paused)
	# Même chemin de signal que sur mobile, y compris le relâchement du joystick.
	if not hud.touches:
		hud.touches = preload("res://ui/hud/commandes_tactiles.gd").new()
		hud.get_node("Interface").add_child(hud.touches)
		hud.touches.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hud.touches.menu_bascule.connect(hud.basculer_menu_tactile)
	var touches = hud.touches
	touches.doigt_joystick = 8
	touches._orienter(Vector2.UP)
	for appui in [true, false]:
		var tactile := InputEventScreenTouch.new()
		tactile.index = 9
		tactile.position = touches.get_global_transform_with_canvas() * (touches.zones.menu.get_center() * touches.echelle)
		tactile.pressed = appui
		root.push_input(tactile, true)
	assert(menu.visible and paused and not touches.visible)
	assert(not Input.is_action_pressed("p1_accelerer") and not touches.menu_ouvert)
	menu.basculer(false)
	assert(touches.visible and not paused and touches.zones.has("p1_objet"))
	partie.solo = false
	var pouvoirs = partie.get_node("Pouvoirs")
	var combat = partie.get_node("Combat")
	var kart: Kart = pouvoirs.kart(1)
	var commandes_kart := kart.commandes
	var arbre = partie.get_node("Venerarbre")
	partie.phase = "en_cours"
	partie.fin_ms = Time.get_ticks_msec() + 30000
	arbre.charges[1] = true
	combat.etats[1].arme = "Caca boudin"
	combat.demander_tir(kart)
	assert(combat.debut_visee >= 0)
	pouvoirs.appui_googoo_time = true
	menu.basculer(true)
	assert(not paused)
	assert(combat.debut_visee < 0 and not pouvoirs.appui_googoo_time, "L’ouverture doit annuler les commandes en attente.")
	combat.etats[1].arme = "Knacki froide"
	# X freine comme B, qui sert désormais aussi à quitter la pause.
	var boutons_jeu := [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER,
		JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_Y, JOY_BUTTON_LEFT_STICK]
	for bouton in boutons_jeu:
		bouton_manette(bouton, true)
	Input.action_press("p1_accelerer")
	Input.action_press("p1_droite")
	var numero: int = pouvoirs.numero
	for tick in 3:
		await physics_frame
	assert(menu.visible and not paused)
	assert(commandes_kart.gaz == 0 and commandes_kart.frein == 0 and commandes_kart.direction == 0 and not commandes_kart.derapage)
	assert(not commandes_kart.objet_appui and not commandes_kart.retour_appui)
	assert(combat.etats[1].arme == "Knacki froide" and pouvoirs.numero == numero and not arbre.est_actif(1))
	for bouton in boutons_jeu:
		bouton_manette(bouton, false)
	menu.basculer(false)
	for tick in 2:
		await physics_frame
	assert(commandes_kart.gaz == 1 and commandes_kart.direction == 1, "Les commandes doivent reprendre à la fermeture.")
	Input.action_release("p1_accelerer")
	Input.action_release("p1_droite")
	arbre.charges.erase(1)
	partie.solo = true
	pouvoirs.ajouter("frappe", 1, 1, pouvoirs.kart(1).position)
	var frappe = pouvoirs.frappe
	# Le rendu est désactivé en headless : recréer le calque local pour tester la pause.
	if not is_instance_valid(frappe.camera):
		frappe.camera = Camera3D.new()
		frappe.add_child(frappe.camera)
		frappe.couche = CanvasLayer.new()
		frappe.couche.layer = 1
		frappe.add_child(frappe.couche)
		frappe.ecran = preload("res://ui/hud/visee_aerienne.gd").new()
		frappe.ecran.frappe = frappe
		frappe.couche.add_child(frappe.ecran)
		frappe.ecran.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frappe.set_physics_process(false)
	await process_frame
	hud._effets(0)
	assert(touches.visible and touches.zones.size() == 1 and touches.zones.has("menu"), "La pause tactile doit rester disponible pendant la visée.")
	assert(frappe.couche.layer < hud.layer, "Le bouton Pause doit apparaître au-dessus du bandeau de visée.")
	frappe.demande = true
	root.push_input(echap, true)
	assert(menu.visible and paused and not frappe.couche.visible and not frappe.demande)
	root.push_input(start, true)
	assert(not menu.visible and not paused and frappe.couche.visible and not frappe.demande)
	# Un toucher de Pause ne doit jamais devenir un tir, même en multijoueur.
	partie.solo = false
	for appui in [true, false]:
		var tactile := InputEventScreenTouch.new()
		tactile.index = 9
		tactile.position = touches.get_global_transform_with_canvas() * (touches.zones.menu.get_center() * touches.echelle)
		tactile.pressed = appui
		root.push_input(tactile, true)
	assert(menu.visible and not paused and not frappe.demande and not frappe.couche.visible)
	await process_frame
	assert(not touches.visible)
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.position = Vector2(15, 100)
	clic.pressed = true
	root.push_input(clic, true)
	assert(not frappe.demande)
	menu.basculer(false)
	await process_frame
	root.push_input(clic, true)
	assert(frappe.demande, "Le clic doit reprendre la visée après le menu.")
	frappe.demande = false
	var tir := InputEventJoypadButton.new()
	tir.button_index = JOY_BUTTON_LEFT_SHOULDER
	tir.pressed = true
	root.push_input(tir, true)
	assert(frappe.demande, "Le bouton objet doit tirer après le menu.")
	frappe.demande = false
	var toucher := InputEventScreenTouch.new()
	toucher.index = 7
	toucher.position = Vector2(200, 200)
	toucher.pressed = true
	root.push_input(toucher, true)
	assert(frappe.demande, "Un toucher hors Pause doit viser.")
	pouvoirs.retirer(frappe.numero_local)
	frappe.set_physics_process(true)
	await process_frame
	assert(touches.visible and touches.zones.has("p1_objet"))
	partie.solo = true
	var event := InputEventKey.new()
	event.physical_keycode = KEY_P
	commandes.changer("objet", event)
	AudioServer.set_bus_volume_linear(0, .35)
	commandes.sauver_reglages()
	AudioServer.set_bus_volume_linear(0, 1)
	InputMap.action_erase_events("p1_objet")
	commandes.charger_reglages()
	assert(is_equal_approx(AudioServer.get_bus_volume_linear(0), .35))
	assert(InputMap.action_get_events("p1_objet").any(func(ev): return ev is InputEventKey and ev.physical_keycode == KEY_P))
	pouvoirs.ajouter("popups", 1, 1, Vector3.ZERO)
	pouvoirs.effets[pouvoirs.numero].age = .2
	hud.afficher_popups(pouvoirs, 1)
	assert(hud.rectangles[0].visible and not hud.rectangles.back().visible)
	await capture("popups")
	for n in pouvoirs.effets.keys():
		if pouvoirs.effets[n].type == "popups":
			pouvoirs.retirer(n)
	await process_frame
	await process_frame
	assert(not hud.rectangles[0].visible)
	pouvoirs.ajouter("evanoui", 1, 1, Vector3.ZERO)
	await create_timer(.5).timeout
	kart.coups_reveil = 4
	await process_frame
	await capture("pommes")
	kart.coups_reveil = 10
	await create_timer(.12).timeout
	await capture("pommes_reussite")
	await create_timer(.8).timeout
	assert(not hud.paupieres.visible)
	pouvoirs.ajouter("evanoui", 1, 1, Vector3.ZERO, Vector3.ZERO, .6)
	await create_timer(.72).timeout
	assert(hud.paupieres.termine and not hud.paupieres.reussi)
	await capture("pommes_echec")
	partie.process_mode = Node.PROCESS_MODE_DISABLED
	for lecteur in root.find_children("*", "AudioStreamPlayer", true, false) + root.find_children("*", "AudioStreamPlayer3D", true, false):
		lecteur.stop()
		lecteur.stream = null
	await create_timer(.15).timeout
	partie.queue_free()
	await process_frame
	if sauvegarde.is_empty():
		DirAccess.remove_absolute(commandes.FICHIER)
	else:
		var fichier := FileAccess.open(commandes.FICHIER, FileAccess.WRITE)
		fichier.store_buffer(sauvegarde)
		fichier.close()
	print("Interface : pause solo/réseau, préférences et effets OK")
	quit.call_deferred()
