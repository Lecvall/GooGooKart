## Exécuter avec --script depuis le projet après avoir importé les deux poses.
extends SceneTree

const PILOTES := preload("res://karts/pilotes.gd")
const DOSSIER := "res://../captures/persos/dj_alpinus/"
var vue: SubViewport
var camera: Camera3D

func _initialize() -> void:
	_capturer.call_deferred()

func _photo(nom: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var fichier := ProjectSettings.globalize_path(DOSSIER + nom + ".png")
	assert(vue.get_texture().get_image().save_png(fichier) == OK)

func _cadrer(cible: Vector3, direction: Vector3, hauteur: float) -> void:
	camera.position = cible + direction.normalized() * 4
	camera.look_at(cible)
	camera.size = hauteur

func _capturer() -> void:
	if "--menu" in OS.get_cmdline_user_args():
		var menu := load("res://ui/menu.tscn").instantiate() as Node
		root.add_child(menu)
		menu.interface.pilote = 7
		menu.interface.choix_pilote()
		await create_timer(1).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path(DOSSIER + "vitrine.png"))
		menu.queue_free()
		await process_frame
		await process_frame
		quit()
		return
	if "--jeu" in OS.get_cmdline_user_args():
		var niveau := load("res://partie/partie.tscn").instantiate() as Node
		niveau.serveur = true
		niveau.joueurs_min = 1
		root.add_child(niveau)
		niveau._inscrire_kart(1, "DJ Alpinus", 7)
		await create_timer(1.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path(DOSSIER + "poursuite.png"))
		var last := Time.get_ticks_usec()
		var peak := 0
		var pauses := 0
		for i in 120:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			peak = maxi(peak,now-last)
			pauses += int(now-last > 50000)
			last = now
		print("Poursuite, 120 images : maximum %.2f ms, %d au-dessus de 50 ms" % [peak/1000.,pauses])
		niveau.queue_free()
		await process_frame
		await process_frame
		quit()
		return
	vue = SubViewport.new()
	camera = Camera3D.new()
	vue.own_world_3d = true
	vue.mesh_lod_threshold = .1
	vue.transparent_bg = true
	vue.size = Vector2i(640, 640)
	vue.msaa_3d = Viewport.MSAA_4X
	vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vue)
	vue.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var jour := Environment.new()
	jour.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	jour.ambient_light_color = Color.WHITE
	jour.ambient_light_energy = 0.62
	camera.environment = jour
	var soleil := DirectionalLight3D.new()
	vue.add_child(soleil)
	soleil.rotation_degrees = Vector3(-38, 135, 0)
	soleil.light_energy = 0.86
	var contre := DirectionalLight3D.new()
	vue.add_child(contre)
	contre.rotation_degrees = Vector3(-28, -42, 0)
	contre.light_energy = .35
	var pilote := load("res://assets/pilotes/dj_alpinus/pilote.glb").instantiate() as Node3D
	vue.add_child(pilote)
	assert(pilote.has_node("Head"))
	_cadrer(Vector3(0,.50,0), Vector3(.32,.11,-1), .78)
	await _photo("buste")
	var durees: Array[float] = []
	var debut := Time.get_ticks_usec()
	for i in 90:
		await RenderingServer.frame_post_draw
		var fin := Time.get_ticks_usec()
		durees.append((fin-debut)/1000.0)
		debut = fin
	durees.sort()
	print("Pilote seul, 640 px, 90 images : médiane %.2f ms, maximum %.2f ms." % [durees[45],durees.back()])
	_cadrer(Vector3(0,.605,0), Vector3(.27,.09,-1), .60)
	await _photo("visage")
	_cadrer(Vector3(0,.40,0), Vector3(.72,.18,-1), 1.02)
	await _photo("trois-quarts")
	_cadrer(Vector3(0,.39,0), Vector3(.28,.11,-1), 1.00)
	await _photo("face")
	pilote.free()
	var kart := PILOTES.skin(7).instancier() as Node3D
	vue.add_child(kart)
	_cadrer(Vector3(0,.60,0), Vector3(1.05,.60,-1.7), 1.99)
	await _photo("au-volant")
	quit()
