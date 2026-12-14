extends SceneTree

const Pilotes := preload("res://karts/pilotes.gd")
const Pieton := preload("res://effets/pilote_a_pied.gd")
const Debug := preload("res://effets/debug_volumes_venerarbre.gd")

func _initialize() -> void:
	capturer.call_deferred()

func capturer() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920, 900)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 9.0
	camera.position = Vector3(0, 0, 14)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#192436")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .8
	camera.environment = env
	var soleil := DirectionalLight3D.new()
	root.add_child(soleil)
	soleil.rotation_degrees = Vector3(-35, -25, 0)
	var debug := Debug.new()
	root.add_child(debug)
	debug.commencer()
	for i in 8:
		var fiche: Dictionary = Pilotes.FICHES[i]
		var x := (i % 4 - 1.5) * 4.8
		var y := 1.25 if i < 4 else -2.95
		var titre := Label3D.new()
		titre.text = fiche.get("nom_court", fiche.nom)
		titre.position = Vector3(x, y + 2.45, 0)
		titre.pixel_size = .006
		root.add_child(titre)
		for pied in [false, true]:
			var objet: Node3D = Pieton.new() if pied else fiche.modele.instantiate()
			if pied:
				objet.configurer(i)
				objet.animer(0, false, 0)
			objet.position = Vector3(x + (1.14 if pied else -1.12), y, 0)
			objet.rotation_degrees = Vector3(10, 155 if pied else 125, 0)
			root.add_child(objet)
			debug.ajouter(objet.transform, fiche.id, pied)
	debug.terminer()
	await process_frame
	await RenderingServer.frame_post_draw
	var fichier := "/tmp/volumes-venerarbre.png"
	var erreur := root.get_texture().get_image().save_png(fichier)
	print(fichier, " ", erreur)
	quit(erreur)
