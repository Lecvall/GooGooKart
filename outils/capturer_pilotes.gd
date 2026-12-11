## Photographie chaque pilote sur son kart, de près et de loin, sous un soleil à ombres
## (quatre cascades, comme l'arène d'essai), et relève les appels de dessin et primitives.
## godot --path goo-goo-kart --display-driver x11 --resolution 960x540 \
##     --script ../outils/capturer_pilotes.gd -- DOSSIER
## Comparer deux dossiers : ... --script ../outils/capturer_pilotes.gd -- --comparer A B
extends SceneTree

const PILOTES := preload("res://karts/pilotes.gd")
const DISTANCES := [3.5, 12.0, 30.0]

var dossier := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 3 and args[0] == "--comparer":
		_comparer(args[1], args[2])
		return
	dossier = args[0] if args.size() > 0 else "/tmp/pilotes"
	DirAccess.make_dir_recursive_absolute(dossier)
	_photographier.call_deferred()


func _photographier() -> void:
	var monde := Node3D.new()
	root.add_child(monde)
	var environnement := WorldEnvironment.new()
	environnement.environment = Environment.new()
	environnement.environment.background_mode = Environment.BG_COLOR
	environnement.environment.background_color = Color(0.55, 0.7, 0.9)
	environnement.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environnement.environment.ambient_light_color = Color(0.82, 0.9, 1)
	environnement.environment.ambient_light_energy = 0.65
	monde.add_child(environnement)
	var soleil := DirectionalLight3D.new()
	soleil.shadow_enabled = true
	soleil.rotation_degrees = Vector3(-50, 30, 0)
	monde.add_child(soleil)
	var sol := MeshInstance3D.new()
	sol.mesh = PlaneMesh.new()
	sol.mesh.size = Vector2(200, 200)
	monde.add_child(sol)
	var camera := Camera3D.new()
	monde.add_child(camera)
	var bilan := {}
	for indice in PILOTES.FICHES.size():
		var id: String = PILOTES.FICHES[indice].id
		var modele := PILOTES.skin(indice).instancier()
		var teinte := KartSkin.new()
		teinte.couleurs["Paint"] = Color.CRIMSON
		teinte.appliquer(modele)
		monde.add_child(modele)
		bilan[id] = {}
		for distance: float in DISTANCES:
			camera.position = Vector3(distance * 0.55, distance * 0.35 + 0.6, -distance * 0.8)
			camera.look_at(Vector3(0, 0.6, 0))
			# Les premières images compilent les shaders et remplissent les ombres.
			for i in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			var nom := "%s-%02d" % [id, int(distance)]
			root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))
			bilan[id][str(distance)] = [
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)]
		modele.free()
	print("CAPTURES_PILOTES ", JSON.stringify(bilan))
	quit()


func _comparer(a: String, b: String) -> void:
	for fichier in DirAccess.get_files_at(a):
		if not fichier.ends_with(".png") or not FileAccess.file_exists(b.path_join(fichier)):
			continue
		var image_a := Image.load_from_file(a.path_join(fichier))
		var image_b := Image.load_from_file(b.path_join(fichier))
		var mesure := image_a.compute_image_metrics(image_b, false)
		print("ECART %s max=%d moyen=%.4f psnr=%.1f" % [fichier, mesure.max, mesure.mean, mesure.peak_snr])
	quit()
