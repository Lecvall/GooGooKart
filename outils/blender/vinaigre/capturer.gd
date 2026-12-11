## godot --path goo-goo-kart --script ../outils/blender/vinaigre/capturer.gd -- studio|jeu|menu [dossier]
extends SceneTree

const PILOTES := preload("res://karts/pilotes.gd")
var dossier := ProjectSettings.globalize_path("res://../captures/persos/vinaigre/")
var cible: Viewport

func _initialize() -> void:
	executer.call_deferred()

func executer() -> void:
	cible = root
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() > 1:
		dossier = arguments[1]
	match arguments[0]:
		"studio": await studio()
		"jeu": await jeu()
		"menu": await menu()
	quit()

func photo(nom: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var fichier := dossier.path_join(nom + ".png")
	if cible.get_texture().get_image().save_png(fichier) != OK:
		printerr("Capture impossible ", fichier)
		quit(1)

func studio() -> void:
	var vue := SubViewport.new()
	vue.size = Vector2i(640, 640)
	vue.own_world_3d = true
	vue.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vue.mesh_lod_threshold = 0.1
	vue.msaa_3d = Viewport.MSAA_4X
	vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vue)
	cible = vue
	var modele := PILOTES.skin(5).instancier()
	vue.add_child(modele)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#99c9e6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.58
	var camera := Camera3D.new()
	camera.environment = env
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.16
	vue.add_child(camera)
	for valeurs in [[-48, 158, 0.78], [-25, 30, 0.30]]:
		var lampe := DirectionalLight3D.new()
		lampe.rotation_degrees = Vector3(valeurs[0], valeurs[1], 0)
		lampe.light_energy = valeurs[2]
		lampe.shadow_opacity = .38
		lampe.shadow_enabled = valeurs[2] > 0.5
		lampe.directional_shadow_max_distance = 8.0
		vue.add_child(lampe)
	var centre := Vector3(0, .716, -.03)
	for angle: Array in [["trois-quarts", Vector3(2.5, 1.26, -3.4)], ["face", Vector3(0,.65,-4)], ["dos",Vector3(1.0,1.05,4)], ["cote", Vector3(4, .45, 0)]]:
		camera.position = centre + angle[1]
		camera.look_at(centre)
		await photo(angle[0])
	vue.transparent_bg = true
	for chemin in ["Body/Carrosserie", "WheelFL", "WheelFR", "WheelRL", "WheelRR", "Chenilles"]:
		modele.get_node(chemin).hide()
	camera.size = 1.05
	centre = Vector3(0,1.016,.06)
	camera.position = centre + Vector3(1.25,.38,-4)
	camera.look_at(centre)
	await photo("buste-transparent")

func jeu() -> void:
	var terrain := load("res://principal.tscn").instantiate() as Node
	root.add_child(terrain)
	var kart := terrain.get_node("Kart") as Kart
	var rig := kart.get_node("KartRig") as KartRig
	rig.charger_skin(PILOTES.skin(5))
	for repere in ["Body/ExhaustL","Body/ExhaustR","SparkRL","SparkRR"]:
		assert(rig.modele.get_node(repere).get_child_count() > 0)
	var remy := preload("res://karts/kart.tscn").instantiate() as Kart
	remy.skin = PILOTES.skin(3)
	remy.add_child(KartInput.new())
	remy.transform = kart.transform.translated_local(Vector3(-2.05, 0, -.30))
	terrain.add_child(remy)
	var poursuite := root.get_camera_3d()
	for tick in 30:
		await physics_frame
	var camera := Camera3D.new()
	terrain.add_child(camera)
	var centre := kart.global_position.lerp(remy.global_position, .5) + Vector3.UP * .62
	camera.position = centre + kart.basis * Vector3(3.1, 1.65, -4.4)
	camera.look_at(centre)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.65
	camera.make_current()
	await photo("comparaison-remy")
	camera.queue_free()
	remy.queue_free()
	await process_frame
	poursuite.make_current()
	Input.action_press("p1_accelerer")
	for tick in 78:
		await physics_frame
	assert(kart.vitesse_avant > 1.0)
	assert(rig.modele.chenilles.get_blend_shape_value(rig.modele.avance) > 0)
	print("Mouvement ", kart.vitesse_avant)
	await photo("poursuite")
	Input.action_press("p1_droite")
	Input.action_press("p1_deraper")
	var capture_derapage := false
	for tick in 125:
		await physics_frame
		if kart.derape and kart.au_sol and kart.charge > .32:
			print("Dérapage ", kart.charge, " / vitesse ", kart.vitesse_avant)
			await photo("derapage")
			capture_derapage = true
			break
	if not capture_derapage:
		printerr("Aucun dérapage capturé")
		quit(1)

func menu() -> void:
	var scene := load("res://ui/menu.tscn").instantiate() as Node
	root.add_child(scene)
	scene.interface.pilote = 5
	scene.interface.choix_pilote()
	await create_timer(.65).timeout
	await photo("vitrine")
	scene.queue_free()
	await process_frame
	await process_frame
