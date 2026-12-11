extends SceneTree

const TACTILE := preload("res://ui/hud/commandes_tactiles.gd")
var touches := TACTILE.new()

func _initialize() -> void:
	_essayer.call_deferred()

func _point(action: String) -> Vector2:
	if action == "joystick":
		return touches.centre_joystick * touches.echelle
	return touches.zones[action].get_center() * touches.echelle

func _toucher(index: int, action: String, appui: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = _point(action)
	ev.pressed = appui
	root.push_input(ev, true)

func _braquer(index: int, fraction: float) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = _point("joystick") + Vector2.RIGHT * fraction * TACTILE.COURSE_LEVIER * touches.echelle
	root.push_input(ev, true)

func _essayer() -> void:
	var principal := preload("res://principal.tscn").instantiate()
	root.add_child(principal)
	var kart := principal.get_node("Kart") as Kart
	root.add_child(touches)
	touches.size = Vector2(844, 390)
	for i in 12:
		await physics_frame
	var depart := kart.global_position
	_toucher(1, "p1_accelerer", true)
	for i in 65:
		await physics_frame
	var avance := depart.distance_to(kart.global_position)
	var orientation := kart.rotation.y
	_toucher(2, "joystick", true)
	_braquer(2, 0.07)
	var neutre := Input.get_axis("p1_gauche", "p1_droite") == 0
	_braquer(2, -0.5)
	var progressif := Input.get_axis("p1_gauche", "p1_droite")
	_braquer(2, 3.0)
	var butee := Input.get_axis("p1_gauche", "p1_droite") == 1
	_toucher(5, "joystick", true)
	_toucher(5, "joystick", false)
	var garde_doigt := Input.get_axis("p1_gauche", "p1_droite") == 1
	_toucher(3, "p1_deraper", true)
	for i in 22:
		await physics_frame
	var tourne := absf(angle_difference(orientation, kart.rotation.y))
	var conduite := kart.commandes
	var simultane := conduite.gaz > 0 and conduite.direction > 0 and conduite.derapage
	_toucher(4, "p1_accelerer", true)
	_toucher(1, "p1_accelerer", false)
	var partage := Input.is_action_pressed("p1_accelerer")
	_toucher(2, "joystick", false)
	_toucher(3, "p1_deraper", false)
	_toucher(4, "p1_accelerer", false)
	await physics_frame
	await physics_frame
	var relache := conduite.gaz == 0 and conduite.direction == 0 and not conduite.derapage
	print("Joystick : zone neutre %s, demi-course %.2f, butée %s, doigt conservé %s" % [neutre, progressif, butee, garde_doigt])
	print("Tactile : %.2f m, virage %.1f°, trois commandes %s, gaz partagé %s, relâchement %s" %
		[avance, rad_to_deg(tourne), simultane, partage, relache])
	var analogique := neutre and progressif > -0.8 and progressif < -0.2 and butee and garde_doigt
	quit(0 if analogique and avance > 3 and tourne > 0.1 and simultane and partage and relache else 1)
