## godot --path goo-goo-kart --resolution 960x540 -s ../outils/aleatoire/capturer.gd -- DOSSIER
## Avec --fixed-fps 25 avant -s et --brouillage après DOSSIER : un tour des huit pilotes à 25 images/s.
extends SceneTree

const PILOTES := preload("res://karts/pilotes.gd")
const KART := preload("res://karts/kart.tscn")
const VUES := ["avant", "avant_droite", "droite", "arriere_droite", "arriere",
		"arriere_gauche", "gauche", "avant_gauche"]


func _initialize() -> void:
	_photographier.call_deferred()


func _kart(id: StringName, couleur: Color) -> Kart:
	var kart := KART.instantiate() as Kart
	kart.skin = PILOTES.skin(PILOTES.FICHES.find(PILOTES.fiche_par_id(id)))
	kart.couleur = couleur
	root.add_child(kart)
	kart.set_physics_process(false)
	return kart


func _photographier() -> void:
	var arguments := OS.get_cmdline_user_args()
	var dossier := arguments[0] if not arguments.is_empty() else "/tmp/aleatoire"
	DirAccess.make_dir_recursive_absolute(dossier)
	root.add_child(preload("res://arenes/lac/lac.tscn").instantiate())
	# Une couleur de joueur vive rend visible toute fuite de teinte sur le kart gris.
	var aleatoire := _kart(&"aleatoire", Color("8255bb"))
	var remy := _kart(&"remy", Color("318ba0"))
	aleatoire.position = Vector3(32, 0, -1)
	var camera := Camera3D.new()
	camera.fov = 34.0
	root.add_child(camera)
	var pilote := aleatoire.get_node("KartRig/KartVisual/Body/Driver/Pilote") as Node3D
	if "--brouillage" in arguments:
		remy.hide()
		var animation := pilote.get_script() as GDScript
		var nombre := roundi(animation.BROUILLAGE.size() * animation.PAS * 25) * 2
		for i in nombre:
			var angle := TAU * i / nombre
			camera.position = aleatoire.position + Vector3(sin(angle) * 3.2, 1.4, -cos(angle) * 3.2)
			camera.look_at(aleatoire.position + Vector3.UP * 0.6)
			camera.reset_physics_interpolation()
			await process_frame
			await RenderingServer.frame_post_draw
			var chemin := dossier.path_join("brouillage_%03d.png" % i)
			if root.get_texture().get_image().save_png(chemin) != OK:
				quit(1)
				return
		print("%d images du brouillage capturées." % nombre)
		quit()
		return
	for i in VUES.size():
		var angle := i * TAU / 8.0
		var direction := Vector3(sin(angle), 0, -cos(angle))
		var droite := Vector3.UP.cross(direction)
		remy.position = aleatoire.position + droite * 2.45
		camera.position = aleatoire.position + direction * 5.3 + Vector3.UP * 1.65
		camera.look_at(aleatoire.position + droite * 1.15 + Vector3.UP * 0.6)
		remy.reset_physics_interpolation()
		camera.reset_physics_interpolation()
		for image in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		while pilote.faces[pilote.secteur].frame_coords.y % 5 >= 3:
			await RenderingServer.frame_post_draw
		if pilote.faces[pilote.secteur].frame_coords.x != i:
			push_error("Mauvaise orientation pour " + VUES[i])
			quit(1)
			return
		var chemin := dossier.path_join("%02d_%s.png" % [i, VUES[i]])
		if root.get_texture().get_image().save_png(chemin) != OK:
			quit(1)
			return
		if i == 1:
			# Images réelles du même cadrage pour comparer le visage et les deux parasites.
			var phases := {}
			while phases.size() < 5:
				await RenderingServer.frame_post_draw
				var phase: int = pilote.faces[pilote.secteur].frame_coords.y % 5
				if not phases.has(phase):
					var image := root.get_texture().get_image()
					image.save_png(dossier.path_join("pose_%d.png" % phase))
					phases[phase] = true
	# Deux cadrages entre les normales : la perspective doit rester visible.
	for degres in [20, 40]:
		var angle := deg_to_rad(float(degres))
		var direction := Vector3(sin(angle), 0, -cos(angle))
		var droite := Vector3.UP.cross(direction)
		remy.position = aleatoire.position + droite * 2.45
		camera.position = aleatoire.position + direction * 5.3 + Vector3.UP * 1.65
		camera.look_at(aleatoire.position + droite * 1.15 + Vector3.UP * 0.6)
		remy.reset_physics_interpolation()
		camera.reset_physics_interpolation()
		for image in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		while pilote.faces[pilote.secteur].frame_coords.y % 5 >= 3:
			await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_jpg(dossier.path_join("mi_secteur_%02d.jpg" % degres), 0.95) != OK:
			quit(1)
			return
	var portrait := TextureRect.new()
	portrait.texture = load(PILOTES.portrait(PILOTES.FICHES.find(PILOTES.fiche_par_id(&"aleatoire"))))
	var vitrine := SubViewport.new()
	vitrine.size = Vector2i(portrait.texture.get_size())
	vitrine.disable_3d = true
	vitrine.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(vitrine)
	vitrine.add_child(portrait)
	await RenderingServer.frame_post_draw
	if vitrine.get_texture().get_image().save_png(dossier.path_join("portrait.png")) != OK:
		quit(1)
		return
	print("Huit orientations vérifiées dans l'arène du lac et portrait capturé.")
	quit()
