extends SceneTree
## Sans argument, charge les quatre arènes. Avec un répertoire en argument,
## exporte leurs triangles visibles en coordonnées monde (lancer en rendu natif).

func _initialize() -> void:
	examiner.call_deferred()

func examiner() -> void:
	var arguments := OS.get_cmdline_user_args()
	if not arguments.is_empty() and DisplayServer.get_name() == "headless":
		printerr("L’export des MultiMesh nécessite le rendu natif.")
		quit(1)
		return
	for nom in ["toits", "lac", "docks", "mine"]:
		var scene := load("res://arenes/%s/%s.tscn" % [nom, nom]) as PackedScene
		if scene == null:
			quit(1)
			return
		var arene := scene.instantiate()
		root.add_child(arene)
		await process_frame
		if not arguments.is_empty():
			await RenderingServer.frame_post_draw
			var sortie := FileAccess.open(arguments[0].path_join(nom + ".txt"), FileAccess.WRITE)
			if sortie == null:
				printerr(FileAccess.get_open_error())
				quit(1)
				return
			parcourir(arene, arene, sortie)
		print("Arène chargée : ", nom)
		arene.free()
	quit()

func parcourir(arene: Node, noeud: Node, sortie: FileAccess) -> void:
	if noeud is Viewport:
		return
	if noeud is MeshInstance3D and noeud.is_visible_in_tree() and noeud.mesh:
		ecrire(noeud.mesh, noeud.global_transform, str(arene.get_path_to(noeud)), sortie)
	if noeud is MultiMeshInstance3D and noeud.is_visible_in_tree() and noeud.multimesh:
		var lot: MultiMesh = noeud.multimesh
		var quantite := lot.instance_count if lot.visible_instance_count < 0 else lot.visible_instance_count
		for i in quantite:
			ecrire(lot.mesh, noeud.global_transform * lot.get_instance_transform(i),
				"%s:%d" % [arene.get_path_to(noeud), i], sortie)
	for enfant in noeud.get_children():
		parcourir(arene, enfant, sortie)

func ecrire(mesh: Mesh, pose: Transform3D, nom: String, sortie: FileAccess) -> void:
	for surface in mesh.get_surface_count():
		if mesh is ArrayMesh and mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var donnees := mesh.surface_get_arrays(surface)
		var sommets: PackedVector3Array = donnees[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = donnees[Mesh.ARRAY_INDEX] if donnees[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		sortie.store_line("#%s:%d" % [nom, surface])
		var nombre := sommets.size() if indices.is_empty() else indices.size()
		for debut in range(0, nombre - 2, 3):
			var termes := PackedStringArray()
			for i in range(debut, debut + 3):
				var point := pose * sommets[i if indices.is_empty() else indices[i]]
				termes.append("%.8f %.8f %.8f" % [point.x, point.y, point.z])
			sortie.store_line(" ".join(termes))
