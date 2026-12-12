extends SceneTree
## godot --path goo-goo-kart --resolution 1280x720 -s outils/blender/palais/capturer.gd -- DOSSIER

var camera := Camera3D.new()
var dossier: String

func _initialize() -> void:
	dossier = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dossier)
	executer.call_deferred()

func photo(nom: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom+".png"))

func executer() -> void:
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.choisir_arene_initiale("palais")
	root.add_child(partie)
	await process_frame
	partie.set_physics_process(false)
	partie.remplir_bots(0)
	for i in 4:
		partie._inscrire_kart(-10-i, ["DJ Alpinus","Rémy","Margeniol","Vinaigre"][i], [7,3,4,5][i])
	var poses := [Vector3(-1,0.07,18),Vector3(3.2,0.07,15),Vector3(-18,3.07,-32),Vector3(42,2.07,5)]
	for i in 4:
		var kart = partie.get_node("Karts").get_child(i)
		kart.reapparaitre(Transform3D(Basis(Vector3.UP,[.09,.30,2.4,1.3][i]),poses[i]))
		kart.get_node("Pseudo").hide()
		kart.set_physics_process(false)
	var arene = partie.get_node("Arene")
	arene.set_physics_process(false)
	root.add_child(camera)
	camera.current = true
	camera.fov = 52
	camera.position = Vector3(-21,45,65)
	camera.look_at(Vector3(0,4,-8))
	await photo("ensemble")
	camera.position = Vector3(-15,33,52)
	camera.look_at(Vector3(0,7,-17))
	await photo("vitrine")
	var joueur: Kart = partie.get_node("Karts").get_child(0)
	var poursuite := KartCamera.new()
	joueur.add_child(poursuite)
	poursuite.suivre(joueur)
	poursuite.current = true
	for i in 12:
		await process_frame
	await photo("poursuite")
	camera.current = true
	camera.fov = 57
	for cadrage in [["trois-quarts",Vector3(-4.8,2.4,11.1)],["profil",Vector3(-9,2,16.3)]]:
		camera.position = cadrage[1]
		camera.look_at(Vector3(.5,.76,16.8))
		await photo(cadrage[0])
	camera.position = Vector3(8,5.5,12)
	camera.look_at(Vector3(0,2,-7))
	arene._avancer(42.4)
	await photo("alerte")
	arene._avancer(40.0)
	await photo("impact")
	await create_timer(.9).timeout
	joueur.reapparaitre(Transform3D(Basis(Vector3.RIGHT, .35),Vector3(-14,1.52,-21)))
	camera.fov = 52
	camera.position = Vector3(-13.3,4.7,-14)
	camera.look_at(Vector3(-14,2.4,-24))
	await photo("montee")
	partie.queue_free()
	camera.queue_free()
	for i in 4:
		await process_frame
	quit()
