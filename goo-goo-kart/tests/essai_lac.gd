extends SceneTree


func _initialize() -> void:
	essayer.call_deferred()


func essayer() -> void:
	var lac := load("res://arenes/lac/lac.tscn").instantiate() as Node3D
	root.add_child(lac)
	await physics_frame
	await physics_frame
	var monde := lac.get_world_3d().direct_space_state
	var gabarit := BoxShape3D.new()
	gabarit.size = Vector3(1.6, 1, 2)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = gabarit
	query.collision_mask = 1
	var departs := get_nodes_in_group("points_reapparition")
	var valide := departs.size() == 8 and get_nodes_in_group("points_cubes").size() == 6 and get_nodes_in_group("emplacements_venerarbre").size() >= 3
	for depart: Marker3D in departs:
		query.transform = depart.global_transform.translated(Vector3.UP * 0.6)
		var sonde := PhysicsRayQueryParameters3D.create(depart.position + Vector3.UP, depart.position + Vector3.DOWN, 1)
		valide = valide and monde.intersect_shape(query).is_empty() and not monde.intersect_ray(sonde).is_empty()
		var centre := -depart.position
		centre.y = 0
		valide = valide and centre.normalized().dot(-depart.basis.z) > 0.99
	valide = valide and monde.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3.UP, Vector3.DOWN*5, 1)).is_empty()
	var kart := load("res://karts/kart.tscn").instantiate() as Kart
	kart.add_child(KartInput.new())
	kart.position = Vector3(33, 0.1, 0)
	lac.add_child(kart)
	var origine := kart.stats.adherence
	for i in 12:
		await physics_frame
	valide = valide and kart.stats.adherence < origine * 0.5
	kart.position = Vector3(38, 0.1, 0)
	for i in 45:
		await physics_frame
	valide = valide and is_equal_approx(kart.stats.adherence, origine)
	kart.position = Vector3.ZERO
	for i in 210:
		await physics_frame
	valide = valide and kart.position.x > 36 and kart.au_sol
	print("Lac, adhérence, retour après chute, marqueurs, gabarits et ouverture centrale : ", valide)
	quit(0 if valide else 1)
