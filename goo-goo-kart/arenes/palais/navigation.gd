extends RefCounted
## Graphe de visibilité entre les extrémités des bancs et les accès en pente.
## Les karts peuvent passer entre les rangées et de chaque côté du pupitre.
var graphe := AStar2D.new()
var parois: Array[PackedVector2Array] = []

var couverts: Array[Rect2] = []

func _init(volumes: StaticBody3D) -> void:
	for volume: CollisionShape3D in volumes.get_children():
		if not (str(volume.name).begins_with("Banc") or volume.name in [&"Pupitre", &"TableDefense"]):
			continue
		var forme := volume.shape as ConvexPolygonShape3D
		var points := forme.points
		var emprise := Rect2(Vector2(points[0].x, points[0].z), Vector2.ZERO)
		for p in points:
			emprise = emprise.expand(Vector2(p.x,p.z))
		# Le nez du kart coupe le virage autour d'un banc long. Une marge
		# de deux mètres lui laisse le temps de finir de braquer.
		emprise = emprise.grow(2.0 if str(volume.name).begins_with("Banc") else 1.0)
		couverts.append(emprise)
		var a := emprise.position
		var b := emprise.end
		parois.append(PackedVector2Array([a, Vector2(b.x,a.y), b, Vector2(a.x,b.y), a]))

	for contour in [
		PackedVector2Array([Vector2(-38,-27),Vector2(-22,-27),Vector2(-22,-17)]),
		PackedVector2Array([Vector2(38,-27),Vector2(22,-27),Vector2(22,-17)]),
		PackedVector2Array([Vector2(-7,-17),Vector2(-7,-27),Vector2(7,-27),Vector2(7,-17)]),
		PackedVector2Array([Vector2(38,-19),Vector2(38,-3),Vector2(30,-3)]),
		PackedVector2Array([Vector2(38,25),Vector2(38,9),Vector2(30,9)])]:
		parois.append(contour)
	for emprise in couverts:
		var marge := emprise.grow(2.6)
		for coin in [marge.position, marge.end, Vector2(marge.position.x,marge.end.y),
				Vector2(marge.end.x,marge.position.y)]:
			_ajouter(graphe.get_available_point_id(), coin)
	for p in [Vector2(-42,-33),Vector2(-42,-23),Vector2(42,-33),Vector2(42,-23),
			Vector2(-14,-13),Vector2(-14,-32),Vector2(14,-13),Vector2(14,-32),
			Vector2(26,3),Vector2(43,3),Vector2(43,30),Vector2(26,-9),Vector2(26,14),
			Vector2(0,0),Vector2(0,-12)]:
		_ajouter(graphe.get_available_point_id(), p)

func _libre(a: Vector2, b: Vector2) -> bool:
	for paroi in parois:
		for i in range(1, paroi.size()):
			if Geometry2D.segment_intersects_segment(a, b, paroi[i-1], paroi[i]) != null:
				return false
	return true

func _ajouter(id: int, p: Vector2) -> void:
	var autres := graphe.get_point_ids()
	graphe.add_point(id, p)
	for autre in autres:
		if _libre(p, graphe.get_point_position(autre)):
			graphe.connect_points(id, autre)

## Un dérapage ou un coup peut pousser le kart à l'intérieur de la marge
## réservée autour d'un banc. Il ressort par la face libre la plus proche.
func _hors_couvert(p: Vector2) -> Vector2:
	for i in couverts.size():
		var emprise := couverts[i]
		if not emprise.has_point(p):
			continue
		var sortie := p
		var distance := INF
		for j in 4:
			var a := parois[i][j]
			var b := parois[i][j+1]
			var q := Geometry2D.get_closest_point_to_segment(p,a,b)
			if p.distance_squared_to(q) < distance:
				distance = p.distance_squared_to(q)
				sortie = q + (b-a).orthogonal().normalized()*3.5
		return sortie
	return p

func guider(depart: Vector3, arrivee: Vector3) -> Vector3:
	var a := Vector2(depart.x, depart.z)
	var sortie := _hors_couvert(a)
	if sortie != a:
		return Vector3(sortie.x, depart.y, sortie.y)
	var b := _hors_couvert(Vector2(arrivee.x, arrivee.z))
	if _libre(a,b):
		return Vector3(b.x, arrivee.y, b.y)
	_ajouter(100,a)
	_ajouter(101,b)
	var chemin := graphe.get_point_path(100,101)
	graphe.remove_point(101)
	graphe.remove_point(100)
	if chemin.size() > 2:
		return Vector3(chemin[1].x, depart.y, chemin[1].y)
	return arrivee
