extends SceneTree

const Catalogue := preload("res://arenes/catalogue.gd")

func _initialize() -> void:
	capturer.call_deferred()

func capturer() -> void:
	var phase := OS.get_environment("CAPTURE_PHASE")
	var cible := OS.get_environment("CAPTURE_ARENE")
	var dossier := OS.get_environment("CAPTURE_DOSSIER")
	if dossier.is_empty():
		dossier = ProjectSettings.globalize_path("res://../captures/arenes/collisions")
	for id: String in ["essai", "docks", "mine", "toits"]:
		if not cible.is_empty() and id != cible:
			continue
		var arene := (load(Catalogue.scene(id)) as PackedScene).instantiate() as Node3D
		root.add_child(arene)
		await process_frame
		await physics_frame
		var traits := Node3D.new()
		arene.add_child(traits)
		var matiere := StandardMaterial3D.new()
		matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		matiere.no_depth_test = true
		matiere.albedo_color = Color(0.1, 0.95, 1, 0.55)
		matiere.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		for forme: CollisionShape3D in arene.find_children("*", "CollisionShape3D", true, false):
			if forme.get_parent() is not PhysicsBody3D or forme.name in ["Bassin", "Sol"] or forme.get_parent().name == "Sol":
				continue
			var dessin := MeshInstance3D.new()
			dessin.mesh = forme.shape.get_debug_mesh()
			dessin.material_override = matiere
			traits.add_child(dessin)
			dessin.global_transform = forme.global_transform
		for rampe: CSGShape3D in arene.find_children("*", "CSGShape3D", true, false):
			if rampe.use_collision:
				var dessin := MeshInstance3D.new()
				dessin.mesh = rampe.bake_collision_shape().get_debug_mesh()
				dessin.material_override = matiere
				traits.add_child(dessin)
				dessin.global_transform = rampe.global_transform
		var taille: Vector2 = {"essai": Vector2(64, 64), "docks": Vector2(88, 64), "mine": Vector2(82, 61), "toits": Vector2(92, 78)}[id]
		var contour: PackedVector2Array = arene.get_meta("audit_contour", PackedVector2Array([
			-taille / 2, Vector2(taille.x, -taille.y) / 2, taille / 2, Vector2(-taille.x, taille.y) / 2]))
		if phase == "avant" and id == "mine":
			contour = PackedVector2Array([Vector2(-34,-31), Vector2(34,-31), Vector2(41,-23),
				Vector2(41,22), Vector2(33,30), Vector2(-33,30), Vector2(-41,22), Vector2(-41,-23)])
		var ligne := ImmediateMesh.new()
		var jaune := matiere.duplicate() as StandardMaterial3D
		jaune.albedo_color = Color.GOLD
		ligne.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, jaune)
		for index in range(contour.size() + 1):
			var p := contour[index % contour.size()]
			ligne.surface_add_vertex(Vector3(p.x, 12, p.y))
		ligne.surface_end()
		var limite := MeshInstance3D.new()
		limite.mesh = ligne
		traits.add_child(limite)
		var dessus := Camera3D.new()
		arene.add_child(dessus)
		dessus.position = Vector3(0, 130, 0)
		dessus.rotation.x = -PI / 2
		dessus.projection = Camera3D.PROJECTION_ORTHOGONAL
		# Même hauteur orthographique avant et après.
		dessus.size = 132
		dessus.make_current()
		await sauver(dossier.path_join("%s-%s-dessus.jpg" % [id, phase]))
		traits.hide()
		for repere: Marker3D in get_nodes_in_group("points_cubes"):
			var cube := load("res://partie/cube_bonus.tscn").instantiate() as Node3D
			arene.add_child(cube)
			cube.global_position = repere.global_position
		var kart := load("res://karts/kart.tscn").instantiate() as Kart
		var depart := get_nodes_in_group("points_reapparition")[4] as Marker3D
		arene.add_child(kart)
		kart.global_transform = depart.global_transform
		kart.set_physics_process(false)
		var poursuite := KartCamera.new()
		arene.add_child(poursuite)
		poursuite.suivre(kart)
		poursuite.make_current()
		await sauver(dossier.path_join("%s-%s-jeu.jpg" % [id, phase]))
		arene.free()
	quit()

func sauver(chemin: String) -> void:
	for i in 12:
		await RenderingServer.frame_post_draw
	var resultat := root.get_texture().get_image().save_jpg(chemin, 0.88)
	if resultat != OK:
		push_error("Écriture impossible : " + chemin)
