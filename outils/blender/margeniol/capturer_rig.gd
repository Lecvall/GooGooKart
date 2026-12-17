## Après --, préciser le pilote puis le chemin absolu du dossier de capture.
extends SceneTree

var dossier := OS.get_cmdline_user_args()[1]
var identifiant := OS.get_cmdline_user_args()[0]


func _initialize() -> void:
	executer.call_deferred()


func image(nom: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var fichier := dossier.path_join(nom + ".png")
	if root.get_texture().get_image().save_png(fichier) != OK:
		quit(1)


func executer() -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	var atelier = load("res://tests/atelier_%s_rig.tscn" % identifiant).instantiate()
	root.add_child(atelier)
	await image("01-face")
	atelier.angle = 2.67
	atelier.hauteur = .15
	atelier._cadrer()
	await image("02-dos")
	atelier.choisir(0)
	atelier.squelette.button_pressed = true
	await image("03-squelette")
	atelier.squelette.button_pressed = false
	atelier.choisir(1)
	atelier.lecteur.speed_scale = 0
	atelier.lecteur.seek(.32, true)
	await image("04-marche")
	atelier.lecteur.speed_scale = 1
	atelier.choisir(2)
	await image("05-conduite")
	var cible := Vector3(0, .625, -.108)
	atelier.camera.position = cible + Vector3(-2.2, 2.45, -1.7)
	atelier.camera.look_at(cible)
	atelier.camera.size = .86
	atelier.camera.h_offset = -.095
	await image("06-volant")
	atelier.choisir(3)
	atelier.virage = 1
	await image("07-gauche")
	atelier.choisir(4)
	atelier.virage = -1
	await image("08-droite")
	atelier.choisir(2)
	atelier.carrosserie.button_pressed = false
	atelier.angle = 1.27
	atelier.hauteur = .12
	atelier._cadrer()
	await image("09-flexion")
	atelier.choisir(0)
	cible = Vector3(0, 1.18, -.07)
	atelier.camera.position = cible + Vector3(1.33,.68,-4)
	atelier.camera.look_at(cible)
	atelier.camera.size = .72
	atelier.camera.h_offset = -.08
	await image("10-portrait")
	atelier.carrosserie.button_pressed = true
	atelier.choisir(2)
	atelier.angle = 2.85
	atelier.hauteur = .23
	atelier._cadrer()
	await image("12-poursuite")
	atelier.free()
	quit()
