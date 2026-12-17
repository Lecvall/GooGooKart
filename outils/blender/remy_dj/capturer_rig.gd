## Lancer avec --fixed-fps 30, puis après -- passer le pilote et le dossier absolu.
extends SceneTree

var pilote := OS.get_cmdline_user_args()[0]
var dossier := OS.get_cmdline_user_args()[1]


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
	var atelier = load("res://tests/atelier_%s_rig.tscn" % pilote).instantiate()
	root.add_child(atelier)
	await image("01-face")
	atelier.angle = 3.48
	atelier.hauteur = .15
	atelier._cadrer()
	await image("02-dos")
	atelier.choisir(0)
	atelier.squelette.button_pressed = true
	await image("03-squelette")
	atelier.squelette.button_pressed = false
	atelier.choisir(1)
	atelier.lecteur.speed_scale = 0
	atelier.lecteur.seek(.25, true)
	await image("04-marche")
	atelier.lecteur.speed_scale = 1
	atelier.choisir(2)
	await image("05-conduite")
	atelier.angle = 1.99
	atelier.hauteur = .68
	atelier.zoom = .80
	atelier._cadrer()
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
	atelier.free()
	quit()
