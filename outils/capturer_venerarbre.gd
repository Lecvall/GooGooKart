## Photographie le Vénérarbre de face, en gros plan, pour l'easter egg du Konami code.
## godot --path goo-goo-kart --display-driver x11 --resolution 1024x1024 \
##     --script ../outils/capturer_venerarbre.gd -- SORTIE.png [angle] [hauteur] [distance]
extends SceneTree

func _initialize() -> void:
	_photographier.call_deferred()

func _photographier() -> void:
	var args := OS.get_cmdline_user_args()
	var sortie: String = args[0] if args.size() > 0 else "/tmp/venerarbre.png"
	var angle := float(args[1]) if args.size() > 1 else 0.0
	var hauteur := float(args[2]) if args.size() > 2 else 0.5
	var recul := float(args[3]) if args.size() > 3 else 1.0
	var monde := Node3D.new()
	root.add_child(monde)
	var environnement := WorldEnvironment.new()
	environnement.environment = Environment.new()
	environnement.environment.background_mode = Environment.BG_COLOR
	environnement.environment.background_color = Color(0, 0, 0)
	environnement.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environnement.environment.ambient_light_color = Color(1, 1, 1)
	environnement.environment.ambient_light_energy = 0.7
	monde.add_child(environnement)
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-25, angle + 20, 0)
	monde.add_child(soleil)
	var arbre := (load("res://assets/decors/arbre_meme/arbre_meme.glb") as PackedScene).instantiate()
	monde.add_child(arbre)
	var boite := AABB()
	var premiere := true
	for m: MeshInstance3D in arbre.find_children("*", "MeshInstance3D", true, false):
		var b := m.global_transform * m.get_aabb()
		boite = b if premiere else boite.merge(b)
		premiere = false
	print("AABB ", boite)
	var centre := boite.get_center()
	var cible := Vector3(centre.x, boite.position.y + boite.size.y * hauteur, centre.z)
	var rayon := boite.size.length() * recul
	var camera := Camera3D.new()
	monde.add_child(camera)
	var direction := Vector3(sin(deg_to_rad(angle)), 0, cos(deg_to_rad(angle)))
	camera.position = cible + direction * rayon
	camera.look_at(cible)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(sortie)
	quit()
