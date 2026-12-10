extends SceneTree

const SCENE_PRINCIPALE := preload("res://principal.tscn")
const ACTION_ACCELERER := &"p1_accelerer"


func _initialize() -> void:
	_essayer.call_deferred()


func _essayer() -> void:
	var principal := SCENE_PRINCIPALE.instantiate()
	root.add_child(principal)
	var kart := principal.get_node("Kart") as Kart
	var depart := kart.global_position
	if not InputMap.has_action(ACTION_ACCELERER):
		printerr("ÉCHEC : action p1_accelerer absente.")
		quit(1)
		return

	var altitude_min := depart.y
	Input.action_press(ACTION_ACCELERER)
	for image in Engine.physics_ticks_per_second * 2:
		await physics_frame
		altitude_min = minf(altitude_min, kart.global_position.y)
	Input.action_release(ACTION_ACCELERER)

	var avance := depart.z - kart.global_position.z
	print("Après 2 s : avance %.2f m, altitude minimale %.3f m, au sol : %s." %
		[avance, altitude_min, kart.au_sol])
	if avance < 5.0 or altitude_min < -0.15 or not kart.au_sol:
		printerr("ÉCHEC : le kart doit avancer et rester au-dessus du sol.")
		quit(1)
	else:
		print("OK : le kart avance et reste au sol.")
		quit()
