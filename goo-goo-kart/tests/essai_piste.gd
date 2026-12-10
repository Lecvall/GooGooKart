extends SceneTree

func _initialize() -> void:
	essayer.call_deferred()

func essayer() -> void:
	var piste = preload("res://modes/course/piste_test.tscn").instantiate()
	root.add_child(piste)
	var nombre: int = piste.portes.size()
	if not piste._get_configuration_warnings().is_empty() or nombre < 3 or piste.grille.size() != 8 or get_nodes_in_group("points_cubes").size() != 6:
		quit(1)
		return
	for i in 8:
		var point: Marker3D = piste.grille[i]
		var repere: Transform3D = piste.repere(-2.5-i*2.2)
		var ecart := repere.affine_inverse() * point.position
		var cote := -1 if i%2 == 0 else 1
		if point.basis.z.dot(repere.basis.z) < 0.99 or ecart.x*cote < 1 or absf(ecart.z) > 0.01:
			quit(1)
			return
	piste.espacement /= 2
	piste.generer()
	if piste.portes.size() <= nombre:
		quit(1)
		return
	piste.curve.closed = false
	piste.portes[1].position = piste.portes[2].position
	piste.portes[0].name = "Absente"
	piste.grille.pop_back()
	if piste._get_configuration_warnings().size() != 4:
		quit(1)
		return
	print("OK : boucle, ordre, arrivée, huit places, deux rangées et régénération.")
	quit()
