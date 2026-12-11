## godot --path goo-goo-kart -s ../outils/blender/carbo/capturer.gd -- <dossier>
extends SceneTree

var dossier := OS.get_cmdline_user_args()[0]
var vue := SubViewport.new()
var camera := Camera3D.new()

func _initialize() -> void:
	_capturer.call_deferred()

func _photo(nom: String, cible: Vector3, direction: Vector3, taille: float) -> void:
	camera.position = cible + direction.normalized() * 5
	camera.look_at(cible)
	camera.size = taille
	await _enregistrer(nom)

func _enregistrer(nom: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var resultat := vue.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))
	assert(resultat == OK)

func _capturer() -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	vue.own_world_3d = true
	vue.size = Vector2i(640, 640)
	vue.msaa_3d = Viewport.MSAA_4X
	vue.mesh_lod_threshold = .1
	vue.transparent_bg = true
	vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vue)
	vue.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var jour := Environment.new()
	jour.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	jour.ambient_light_color = Color.WHITE
	jour.ambient_light_energy = .66
	camera.environment = jour
	var studio := Node3D.new()
	vue.add_child(studio)
	for angle: Vector3 in [Vector3(-36, 149, 0), Vector3(-23, -35, 0)]:
		var soleil := DirectionalLight3D.new()
		studio.add_child(soleil)
		soleil.rotation_degrees = angle
		soleil.light_energy = .92 if angle.y > 0 else .44
	var corps := load("res://assets/pilotes/carbo/assis.glb").instantiate() as Node3D
	var tete := load("res://assets/pilotes/carbo/tete.glb").instantiate() as Node3D
	studio.add_child(corps)
	corps.add_child(tete)
	tete.position.y = .42
	await _photo("buste", Vector3(0,.52,0), Vector3(-.43,.16,-1), .84)
	await _photo("visage", Vector3(0,.63,0), Vector3(-.32,.08,-1), .55)
	studio.free()
	camera.environment = null
	vue.transparent_bg = false
	vue.size = Vector2i(920, 600)

	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	vue.add_child(partie)
	await process_frame
	await process_frame
	partie.set_physics_process(false)
	partie.phase = "en_cours"
	partie._inscrire_kart(-1, "Carbo-man", 6)
	partie._inscrire_kart(-2, "Rémy", 3)
	var carbo := partie.get_node("Karts/-1") as Kart
	var remy := partie.get_node("Karts/-2") as Kart
	var origine := Vector3(8, .006, 18)
	for kart: Kart in [carbo, remy]:
		kart.set_physics_process(false)
		kart.get_node("Pseudo").hide()
		kart.rotation = Vector3.ZERO
		kart.position = origine
	remy.position.x -= 2
	var cible := origine + Vector3(-1,.59,0)
	await _photo("avant", cible, Vector3(.43,.36,-1), 2.95)
	if not "--rapide" in OS.get_cmdline_user_args():
		await _photo("arriere", cible, Vector3(-.42,.34,1), 2.95)
	remy.position.z += 2.0
	if not "--rapide" in OS.get_cmdline_user_args():
		await _photo("profil", cible + Vector3(0,0,.8), Vector3(1,.27,-.11), 3.25)
	var pouvoirs: Node = partie.get_node("Pouvoirs")
	pouvoirs.activer_pour(-1, false)
	for i in 38:
		await physics_frame
		carbo.position.z -= .085
	assert(not carbo.get_node("KartRig").visible)
	var effet: Node3D = pouvoirs.effets[pouvoirs.numero].visuel
	assert(effet.has_node("Modele/Tete") and effet.points.size() > 2)
	await _photo("glissade", carbo.position + Vector3(0,.22,.35), Vector3(.86,.64,-.84), 1.65)
	# Vérifier la lisibilité à la distance et au champ de vision du jeu.
	var poursuite := KartCamera.new()
	poursuite.cible = carbo
	vue.add_child(poursuite)
	poursuite.make_current()
	await _enregistrer("glissade-poursuite")
	pouvoirs.retirer(pouvoirs.numero)
	for i in 3:
		await physics_frame
	assert(carbo.get_node("KartRig").visible)
	print("Carbo-man : glissade, traînée et retour au volant vérifiés.")
	partie.queue_free()
	await process_frame
	quit()
