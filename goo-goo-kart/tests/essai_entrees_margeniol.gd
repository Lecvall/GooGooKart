## Vraies entrées du viewport avec le menu, le HUD, la caméra et le serveur.
## xvfb-run -a godot --audio-driver Dummy --path goo-goo-kart --script res://tests/essai_entrees_margeniol.gd -- --bots 0
extends SceneTree

const DOSSIER := "/tmp/claude-1000/s/649980178419/scratchpad/rendus/margeniol/"
var echecs := 0
var partie: Node3D
var pouvoirs: Node3D
var frappe: Node
var accueil: Node

func _initialize() -> void:
	verifier.call_deferred()

func exiger(ok: bool, texte: String) -> void:
	print(("OK " if ok else "ÉCHEC ") + texte)
	if not ok: echecs += 1

func bouteilles() -> Array:
	return pouvoirs.effets.values().filter(func(e): return e.type == "bouteille")

func cible_bouteille() -> Vector3:
	if bouteilles().is_empty(): return Vector3.INF
	var e: Dictionary = bouteilles().back()
	return e.position + e.direction

func attendre_cadence() -> void:
	for e: Dictionary in pouvoirs.effets.values():
		if e.type == "frappe": e.age += .5
	frappe.delai_local = 0

func souris(point: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = point
	root.push_input(ev, true)

func clic(point: Vector2) -> void:
	for appui in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = point
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = appui
		root.push_input(ev, true)

func touche(code: Key, echo := false) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	ev.echo = echo
	root.push_input(ev, true)
	ev.pressed = false
	root.push_input(ev, true)

func axe(axis: JoyAxis, valeur: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = 2
	ev.axis = axis
	ev.axis_value = valeur
	root.push_input(ev, true)

func tap(point: Vector2, annule := false) -> void:
	for appui in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 4
		ev.position = point
		ev.pressed = appui
		ev.canceled = annule
		root.push_input(ev, true)

func photo(nom: String) -> void:
	frappe._physics_process(0)
	frappe.ecran.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(DOSSIER + nom + ".png")

func verifier() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Cet essai nécessite un rendu (xvfb-run convient).")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	root.size = Vector2i(1280, 720)
	# Même parent plein écran que dans le vrai parcours de connexion.
	accueil = load("res://ui/menu.tscn").instantiate()
	accueil.set_script(load("res://tests/accueil_essai_margeniol.gd"))
	accueil.interface = Control.new()
	accueil.get_node("Menu").add_child(accueil.interface)
	accueil.musique = AudioStreamPlayer.new()
	accueil.add_child(accueil.musique)
	root.add_child(accueil)
	accueil._fermer_accueil()
	exiger(not accueil.get_node("Menu").visible, "Le menu fermé ne capture plus les clics/taps en partie.")
	partie = load("res://partie/partie.tscn").instantiate()
	partie.solo = true
	partie.serveur = true
	partie.maximum = 1
	accueil.add_child(partie)
	await create_timer(.8).timeout
	partie.phase = "en_cours"
	partie.fin_ms = Time.get_ticks_msec() + 180000
	partie.set_physics_process(false)
	pouvoirs = partie.get_node("Pouvoirs")
	frappe = pouvoirs.frappe
	pouvoirs.set_physics_process(false)
	frappe.set_physics_process(false)
	frappe.set_process(false)
	var kart = pouvoirs.kart(1)
	kart.set_physics_process(false)
	kart.position = Vector3(0, .1, 12)
	# Placer la souris sur un sol connu avant la vraie activation.
	pouvoirs.ajouter("frappe", 1, 1, kart.position)
	await process_frame
	await physics_frame
	var point_initial: Vector2 = frappe.camera.unproject_position(Vector3(10, 0, 12))
	pouvoirs.vider()
	root.warp_mouse(point_initial)
	await process_frame
	point_initial = root.get_mouse_position()
	var mode_initial := Input.mouse_mode
	pouvoirs.ajouter("frappe", 1, 1, kart.position)
	await process_frame
	await physics_frame
	exiger(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "La souris reste visible et libre pendant la visée.")
	exiger(frappe.curseur.is_equal_approx(point_initial), "Sans mouvement après activation, E vise déjà sous la souris.")
	touche(KEY_E)
	exiger(frappe.demande, "E demande un missile.")
	frappe._physics_process(0)
	exiger(bouteilles().size() == 1, "E crée une bouteille serveur.")
	if not bouteilles().is_empty():
		exiger(frappe.camera.unproject_position(cible_bouteille()).distance_to(point_initial) < 1, "E frappe réellement le sol sous la souris.")
	exiger(pouvoirs.effets[frappe.numero_local].pose_sol.get("missiles", 3) == 2, "Le compteur suit les munitions confirmées par le serveur.")
	await photo("visee_souris")
	attendre_cadence()
	var point: Vector2 = frappe.camera.unproject_position(Vector3(10, 0, 12))
	souris(point)
	exiger(frappe.curseur.is_equal_approx(point), "La cible suit le mouvement de souris.")
	clic(point)
	souris(point + Vector2(70, 0))
	frappe._physics_process(0)
	exiger(bouteilles().size() == 2, "Le clic traverse le HUD et crée un missile.")
	exiger(cible_bouteille().distance_to(Vector3(10, 0, 12)) < .02, "Un mouvement après le clic ne déplace pas le missile demandé.")
	clic(point)
	frappe._physics_process(0)
	exiger(bouteilles().size() == 2, "Deux clics rapprochés respectent la cadence de 0,5 s.")
	attendre_cadence()
	tap(point, true)
	exiger(not frappe.demande, "Un toucher annulé ne tire pas.")
	tap(point)
	frappe._physics_process(0)
	exiger(bouteilles().size() == 3 and not pouvoirs.actif(1, "frappe"), "Le tap vise directement son point et tire le troisième missile.")
	exiger(cible_bouteille().distance_to(Vector3(10, 0, 12)) < .02, "Le missile tactile atteint le point touché.")
	exiger(Input.mouse_mode == mode_initial and frappe.camera == null, "La fin restaure la caméra et le mode de souris.")

	pouvoirs.vider()
	pouvoirs.ajouter("frappe", 1, 1, kart.position)
	await process_frame
	await physics_frame
	frappe.curseur = point
	axe(JOY_AXIS_LEFT_X, .8)
	frappe._process(.1)
	exiger(frappe.curseur.x > point.x, "Le stick gauche déplace la cible.")
	axe(JOY_AXIS_LEFT_X, 0)
	var dernier: Vector2 = frappe.curseur
	axe(JOY_AXIS_RIGHT_Y, -.8)
	frappe._process(.1)
	exiger(frappe.curseur.y < dernier.y, "Le stick droit déplace aussi la cible.")
	axe(JOY_AXIS_RIGHT_Y, 0)
	axe(JOY_AXIS_TRIGGER_RIGHT, .8)
	frappe._physics_process(0)
	exiger(bouteilles().size() == 1 and frappe.aide().contains("R2"), "R2 tire et son aide est affichée.")
	await photo("visee_manette")
	attendre_cadence()
	axe(JOY_AXIS_TRIGGER_RIGHT, .95)
	frappe._physics_process(0)
	exiger(bouteilles().size() == 1, "Une gâchette tenue ne multiplie pas les tirs.")
	axe(JOY_AXIS_TRIGGER_RIGHT, 0)
	axe(JOY_AXIS_TRIGGER_RIGHT, .8)
	frappe._physics_process(0)
	exiger(bouteilles().size() == 2, "Relâcher puis presser R2 permet le missile suivant.")
	attendre_cadence()
	var bouton := InputEventJoypadButton.new()
	bouton.button_index = JOY_BUTTON_LEFT_SHOULDER
	bouton.pressed = true
	root.push_input(bouton, true)
	frappe._physics_process(0)
	exiger(bouteilles().size() == 3, "Le bouton objet habituel de la manette tire également.")

	pouvoirs.vider()
	root.size = Vector2i(844, 390)
	await process_frame
	pouvoirs.ajouter("frappe", 1, 1, kart.position)
	await process_frame
	await physics_frame
	var hud = partie.hud
	if not hud.touches:
		hud.touches = load("res://ui/hud/commandes_tactiles.gd").new()
		hud.get_node("Interface").add_child(hud.touches)
		hud.touches.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hud.touches.menu_bascule.connect(hud.basculer_menu_tactile)
	hud._effets(0)
	point = frappe.camera.unproject_position(Vector3(10, 0, 12))
	tap(point)
	frappe._physics_process(0)
	exiger(bouteilles().size() == 1 and frappe.peripherique == "tactile", "Sur téléphone, toucher le sol suffit, sans joystick.")
	exiger(hud.touches.zones.size() == 1 and not frappe.aide().contains("Stick"), "L’aide tactile et la pause restent seules visibles.")
	await photo("visee_telephone")
	var pause: Vector2 = hud.touches.get_global_transform_with_canvas() * (hud.touches.zones.menu.get_center() * hud.touches.echelle)
	tap(pause)
	exiger(hud.pause_menu.visible and not frappe.demande, "Toucher Pause ouvre le menu sans tirer.")
	hud.pause_menu.basculer(false)
	attendre_cadence()
	souris(Vector2(15, 150))
	clic(Vector2(15, 150))
	frappe._physics_process(0)
	exiger(bouteilles().size() == 1 and frappe.sol_vise.is_empty() and frappe.delai_local == 0, "Viser hors du sol affiche une cible invalide sans consommer de missile.")
	# Le remappage existant reste utilisable et l’aide nomme la nouvelle touche.
	var anciens := InputMap.action_get_events("p1_objet")
	InputMap.action_erase_events("p1_objet")
	var p := InputEventKey.new()
	p.physical_keycode = KEY_P
	InputMap.action_add_event("p1_objet", p)
	souris(point)
	touche(KEY_P, true)
	exiger(not frappe.demande, "La répétition clavier ne déclenche pas de missile.")
	touche(KEY_P)
	frappe._physics_process(0)
	exiger(bouteilles().size() == 2 and frappe.aide().contains(" / P "), "La touche d’objet remappée et l’aide fonctionnent.")
	InputMap.action_erase_events("p1_objet")
	for ev in anciens: InputMap.action_add_event("p1_objet", ev)
	pouvoirs.vider()
	accueil.queue_free()
	await process_frame
	var sons := root.get_node("Sons")
	for lecteur in sons.get_children():
		lecteur.stop()
		lecteur.stream = null
		lecteur.queue_free()
	sons._flux.clear()
	await process_frame
	print("Entrées Margeniol : %d échec(s)" % echecs)
	quit(0 if echecs == 0 else 1)
