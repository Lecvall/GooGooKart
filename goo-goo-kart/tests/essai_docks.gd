extends SceneTree

func _initialize() -> void:
	essayer.call_deferred()

func essayer() -> void:
	var docks := load("res://arenes/docks/docks.tscn").instantiate() as Node3D
	root.add_child(docks)
	await physics_frame
	await physics_frame
	var departs := get_nodes_in_group("points_reapparition")
	if departs.size() != 8 or get_nodes_in_group("points_cubes").size() != 6 or get_nodes_in_group("emplacements_venerarbre").size() < 3:
		push_error("Nombre de repères incorrect")
		quit(1)
		return
	var espace := docks.get_world_3d().direct_space_state
	var kart := load("res://karts/kart.tscn").instantiate() as Kart
	var collision := kart.get_node("Collision") as CollisionShape3D
	var requete := PhysicsShapeQueryParameters3D.new()
	requete.shape = collision.shape
	var fixation := collision.transform
	kart.free()
	for point: Marker3D in departs:
		requete.transform = point.global_transform * fixation
		var rayon := PhysicsRayQueryParameters3D.create(point.position, point.position + Vector3.DOWN)
		var sol := espace.intersect_ray(rayon)
		var avant := -point.basis.z
		if not espace.intersect_shape(requete).is_empty() or sol.is_empty() or avant.dot(-point.position.normalized()) < 0.99:
			push_error("Départ incorrect : " + point.name)
			quit(1)
			return
	var corps := docks.find_children("*", "StaticBody3D")
	for solide in corps:
		var forme := solide.get_node_or_null("Collision") as CollisionShape3D
		if not forme or not forme.shape:
			push_error("Collision manquante : " + solide.name)
			quit(1)
			return
	if corps.size() < 10:
		quit(1)
		return
	# Suit le profil du tablier depuis le quai jusque sur le plateau à +2 m.
	for i in 13:
		var z := 5.0 - i
		var rayon := PhysicsRayQueryParameters3D.create(Vector3(-35, 3, z), Vector3(-35, -1, z))
		var touche := espace.intersect_ray(rayon)
		if touche.is_empty() or absf(touche.position.y - clampf((4-z)*0.2, 0, 2)) > 0.04:
			push_error("Rupture sur le tablier à z=" + str(z))
			quit(1)
			return
	var temoin := load("res://karts/kart.tscn").instantiate() as Kart
	temoin.position = Vector3(-23, 0.01, 17)
	root.add_child(temoin)
	temoin.set_physics_process(false)
	var seches := temoin.stats
	for i in 4:
		await physics_frame
	if temoin.stats.adherence >= seches.adherence:
		push_error("La flaque ne réduit pas l’adhérence")
		quit(1)
		return
	temoin.position = Vector3(0, 0.01, 12)
	for i in 4:
		await physics_frame
	if temoin.stats != seches:
		push_error("Adhérence non restaurée")
		quit(1)
		return
	print("OK : rampe continue et adhérence restaurée en sortie de flaque.")
	print("OK : 8 départs libres orientés vers le centre, 6 cubes, 3 arbres et ", corps.size(), " solides.")
	quit()
