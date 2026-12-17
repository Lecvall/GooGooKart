## Lancer avec --fixed-fps 30 et un identifiant puis un dossier de sortie absolu après --.
extends SceneTree

var id := OS.get_cmdline_user_args()[0]
var dossier := OS.get_cmdline_user_args()[1]
var atelier
var parasites := false


func _initialize() -> void:
	executer.call_deferred()


func image(nom: String) -> void:
	if id == "aleatoire":
		for dessin in [atelier.get_node("Pilote/Dessin"), atelier.get_node("Kart/Body/Driver/Pilote")]:
			dessin.temps = .43 if parasites else .12
			dessin.eclat = 0.0
	for i in 5:
		await RenderingServer.frame_post_draw
	var fichier := dossier.path_join(nom + ".png")
	if root.get_texture().get_image().save_png(fichier) != OK:
		quit(1)


func executer() -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	atelier = load("res://tests/atelier_%s_rig.tscn" % id).instantiate()
	root.add_child(atelier)
	await image("01-face")
	atelier.angle = PI if id == "aleatoire" else 2.67
	atelier.hauteur = .15
	atelier._cadrer()
	await image("02-dos")
	atelier.choisir(0)
	atelier.squelette.button_pressed = true
	await image("03-squelette")
	atelier.squelette.button_pressed = false
	atelier.choisir(1)
	atelier.lecteur.speed_scale = 0
	atelier.lecteur.seek(.21, true)
	await image("04-marche")
	atelier.lecteur.speed_scale = 1
	atelier.choisir(2)
	await image("05-conduite")
	atelier.angle = .62
	atelier.hauteur = .73
	atelier.zoom = .56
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

	if id == "aleatoire":
		atelier.choisir(0)
		atelier.volume.button_pressed = true
		atelier.angle = .38
		atelier._cadrer()
		await image("10-relief")
		atelier.volume.button_pressed = false
		atelier.choisir(2)
		atelier.angle = 0.0
		atelier.hauteur = .1
		atelier.carrosserie.button_pressed = true
		atelier._cadrer()
		await image("11-portrait")
		parasites = true
		await image("12-brouillage")
	if id == "hmigo":
		atelier.choisir(2)
		atelier.carrosserie.button_pressed = true
		var bras := preload("res://effets/hmigo_bras.tscn").instantiate()
		root.add_child(bras)
		bras.actualiser({"longueur": 2.45})
		atelier.angle = 0.0
		atelier.hauteur = .08
		atelier.zoom = 1.78
		atelier._cadrer()
		await image("10-extension")
		bras.free()
	if id == "carbo":
		atelier.choisir(2)
		atelier.get_node("Kart").hide()
		var glisse := preload("res://effets/carbo_glissade.tscn").instantiate()
		root.add_child(glisse)
		for i in 12:
			glisse._process(.08)
			glisse.position.z = 1.1 - .1 * i
			glisse.actualiser({"restant": 2.0})
		atelier.camera.position = Vector3(3.1, 2.4, -2.4)
		atelier.camera.look_at(Vector3(0, .28, .2))
		atelier.camera.size = 1.85
		await image("10-glissade")
		glisse.free()
	atelier.free()
	quit()
