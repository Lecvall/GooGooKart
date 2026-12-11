extends SceneTree

func _initialize() -> void:
	verifier.call_deferred()

func verifier() -> void:
	var mine := (load("res://arenes/mine/mine.tscn") as PackedScene).instantiate()
	root.add_child(mine)
	await physics_frame
	await physics_frame
	var physique := root.world_3d.direct_space_state
	var valide := true
	var effectifs := {"points_reapparition": 8, "points_cubes": 6, "emplacements_venerarbre": 3}
	for groupe in effectifs:
		var attendu: int = effectifs[groupe]
		if get_nodes_in_group(groupe).size() != attendu:
			push_error("Effectif incorrect pour " + groupe)
			valide = false
	var volume := BoxShape3D.new()
	volume.size = Vector3(1.6, 1, 2)
	var requete := PhysicsShapeQueryParameters3D.new()
	requete.shape = volume
	for point: Marker3D in get_nodes_in_group("points_reapparition"):
		requete.transform = point.global_transform.translated(Vector3.UP * .6)
		var sol := PhysicsRayQueryParameters3D.create(point.position, point.position + Vector3.DOWN * .3)
		if not physique.intersect_shape(requete).is_empty() or physique.intersect_ray(sol).is_empty():
			push_error("Départ obstrué ou sans sol : " + point.name)
			valide = false
	for x in [-31.578947, 31.578947]:
		for z in [-6.0, -15.0, -23.0, -25.0]:
			var rayon := PhysicsRayQueryParameters3D.create(Vector3(x, 6, z), Vector3(x, -1, z))
			var contact := physique.intersect_ray(rayon)
			var hauteur := clampf((-10.0 - z * 56.0 / 39.0) / 6.0, 0, 4)
			if contact.is_empty() or absf(contact.position.y - hauteur) > .08:
				push_error("Rampe interrompue en (%s, %s)" % [x, z])
				valide = false
	# Même couche et même requête que la caméra de poursuite. Les quatre lisses
	# doivent repousser la caméra et laisser le couloir central du kart ouvert.
	for x in [-31.578947, 31.578947]:
		for z in [-9.0, -15.0, -21.0]:
			var h: float = (-10.0 - z * 56.0 / 39.0) / 6.0 + .84
			for cote in [-1.0, 1.0]:
				var origine := Vector3(x, h, z)
				var rayon := PhysicsRayQueryParameters3D.create(origine, origine + Vector3.RIGHT * cote * 6.0, 1)
				var impact := physique.intersect_ray(rayon)
				if impact.is_empty() or absf(absf(impact.position.x - x) - 4.4) > .12:
					push_error("La caméra traverse la lisse ou la rampe est encombrée.")
					valide = false
	valide = valide and mine.find_children("*", "CollisionShape3D").size() >= 10
	print("Mine de braise : ", "groupes, collisions, rampes et dégagement validés" if valide else "échec")
	quit(0 if valide else 1)
