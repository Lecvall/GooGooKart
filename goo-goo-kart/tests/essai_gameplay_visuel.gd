extends "res://tests/essai_mecaniques.gd"
## Vérifie les barres rendues et conserve des captures comparables à distance fixe.

func creer_kart(id: int, pseudo: String, pos: Vector3, pv := 100, course := false) -> Kart:
	var k := preload("res://karts/kart_reseau.tscn").instantiate() as Kart
	k.name = str(id)
	k.en_course = course
	k.get_node("Pseudo").text = pseudo
	k.set_meta("pv_affiches", pv)
	karts.add_child(k)
	k.position = pos
	k.set_physics_process(false)
	return k

func verifier() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Cet essai de rendu nécessite un affichage, par exemple xvfb-run.")
		quit(1)
		return
	root.size = Vector2i(1280, 720)
	partie = PartieEssai.new()
	root.add_child(partie)
	karts = Node3D.new()
	partie.add_child(karts)
	var lumiere := DirectionalLight3D.new()
	lumiere.rotation_degrees = Vector3(-55, -25, 0)
	lumiere.light_energy = 1.4
	partie.add_child(lumiere)
	var monde := WorldEnvironment.new()
	monde.environment = Environment.new()
	monde.environment.background_mode = Environment.BG_COLOR
	monde.environment.background_color = Color("#88b8c5")
	monde.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	monde.environment.ambient_light_color = Color.WHITE
	monde.environment.ambient_light_energy = .65
	partie.add_child(monde)
	sol(Vector3(0, -.5, -12), Vector3(80, 1, 80))
	var camera := Camera3D.new()
	partie.add_child(camera)
	camera.position = Vector3(7, 5, 9)
	camera.look_at(Vector3(0, .4, -2))
	var local := creer_kart(1, "Moi", Vector3(6, .1, 0))
	local.get_node("Pseudo").hide()
	var vert := creer_kart(2, "GooGoo 100", Vector3(-4, .1, 0))
	var jaune := creer_kart(3, "Hmigo 50", Vector3(0, .1, 0), 50)
	var rouge := creer_kart(4, "Vinaigre 20", Vector3(4, .1, 0), 20)
	var course := creer_kart(5, "Course", Vector3(0, .1, -8), 70, true)
	var loin := creer_kart(6, "Lointain", Vector3(0, .1, -55), 70)
	for k: Kart in karts.get_children():
		k.get_node("Pseudo")._mesurer()
	exiger(local.get_node("Pseudo").vie == null, "La barre personnelle ne doit pas être créée.")
	exiger(course.get_node("Pseudo").vie == null, "Aucune barre ne doit être créée en Course.")
	exiger(is_equal_approx(jaune.get_node("Pseudo").vie.scale.x, 80), "50 PV doivent remplir exactement la moitié.")
	exiger(is_equal_approx(rouge.get_node("Pseudo").vie.scale.x, 32), "20 PV doivent remplir exactement un cinquième.")
	exiger(vert.get_node("Pseudo").vie.modulate.g > vert.get_node("Pseudo").vie.modulate.r, "La barre pleine doit être verte.")
	exiger(not loin.get_node("Pseudo").vie.visible, "La barre doit disparaître à plus de 35 m.")
	await photo("barres_vie")
	# Capture du jet et des trois plaques avec les vrais visuels du jeu.
	for k: Kart in [local, course, loin]:
		k.hide()
	var formes := preload("res://partie/formes_pouvoirs.gd").new()
	for distance: float in POUVOIRS.DEPOTS_VOMI:
		formes.lancer(partie, "flaque", Vector3(0, .025, -distance), {"duree": 10.0, "rayon": 3.0})
	formes.lancer(partie, "jet_vomi", Vector3(0, .1, 0), {"duree": .65, "longueur": 7.2})
	await create_timer(.18).timeout
	await photo("jet_vomi")
	# Même scène et caméra, mais sans barres en mode Course.
	for k: Kart in [vert, jaune, rouge]:
		k.en_course = true
		k.get_node("Pseudo")._mesurer()
		exiger(not k.get_node("Pseudo").vie.visible, "La barre doit se masquer si le kart passe en Course.")
	await photo("course_sans_barres")
	print("Rendu gameplay : ", "OK" if valide else "échec")
	partie.free()
	quit(0 if valide else 1)

func photo(nom: String) -> void:
	await RenderingServer.frame_post_draw
	var args := OS.get_cmdline_user_args()
	var option := args.find("--captures")
	if option >= 0 and option + 1 < args.size():
		var dossier := args[option + 1]
		DirAccess.make_dir_recursive_absolute(dossier)
		exiger(root.get_texture().get_image().save_png(dossier.path_join(nom + ".png")) == OK, "La capture doit être enregistrée.")
