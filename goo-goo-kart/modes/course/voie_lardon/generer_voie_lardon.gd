extends SceneTree
## Depuis goo-goo-kart : godot --headless --script res://modes/course/voie_lardon/generer_voie_lardon.gd

const DOSSIER := "res://modes/course/voie_lardon/"
const RUBAN := preload("res://modes/course/voie_lardon/ruban.gdshader")
const PAS_COURBE := 0.20
const PAS_CHAUSSEE := 0.85
const DELTA_TANGENTE := 0.1
const DEMI_LARGEUR := 9.6

# Pour chaque nœud : position, direction, longueurs des poignées entrante et
# sortante. Le point 0 et les deux segments voisins sont plats.
const NOEUDS := [
	[Vector3(-50, 0, -30), Vector3(1, 0, 0.60), 21.0, 19.0], # Ligne d'arrivée
	[Vector3(0, 0, 0), Vector3(1, 0, 0.60), 19.0, 22.0], # Croisement bas
	[Vector3(55, 0, 33), Vector3(1, 0, 0.42), 21.0, 22.0],
	[Vector3(112, 6, 40), Vector3(1, 0.23, -0.30), 19.0, 24.0],
	[Vector3(150, 20, -4), Vector3(0, 0.28, -1), 23.0, 24.0],
	[Vector3(107, 34, -53), Vector3(-1, 0.13, -0.25), 25.0, 24.0],
	[Vector3(55, 36, -42), Vector3(-1, 0, 0.55), 19.0, 24.0],
	[Vector3(0, 36, 0), Vector3(-1, 0, 0.77), 25.0, 24.0], # Croisement haut
	[Vector3(-58, 36, 44), Vector3(-1, 0, 0.47), 24.0, 30.0],
	[Vector3(-146, 36, 60), Vector3(-1, -0.04, -0.24), 30.0, 28.0],
	[Vector3(-198, 27, -4), Vector3(0, -0.25, -1), 31.0, 28.0], # Sommet du virage inversé
	[Vector3(-153, 10, -75), Vector3(1, -0.22, 0), 30.0, 19.0],
	[Vector3(-105, 0, -63), Vector3(1, 0, 0.60), 17.0, 21.0],
]

# Indices de nœuds et inclinaisons de part et d'autre de chaque transition.
const TRANSITIONS := [
	[3, 4, 0.0, -PI / 12.0],
	[4, 5, -PI / 12.0, 0.0],
	[7, 9, 0.0, PI],
	[9, 10, PI, PI],
	[10, 12, PI, 0.0],
]


func _initialize() -> void:
	var trace := creer_trace()
	var chaussee := creer_chaussee(trace)
	if ResourceSaver.save(trace, DOSSIER + "trace.tres") != OK:
		push_error("Écriture de trace.tres impossible.")
		quit(1)
		return
	if ResourceSaver.save(chaussee, DOSSIER + "chaussee.scn", ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("Écriture de chaussee.scn impossible.")
		quit(1)
		return
	print("La Voie Lardon : %.2f m, %d points de contrôle." % [trace.get_baked_length(), trace.point_count])
	quit()


func creer_trace() -> Curve3D:
	var trace := Curve3D.new()
	trace.bake_interval = PAS_COURBE
	trace.up_vector_enabled = true
	trace.closed = true
	var divisions := PackedInt32Array()
	divisions.resize(NOEUDS.size())
	divisions.fill(1)
	for profil in TRANSITIONS:
		for i in range(profil[0], profil[1]):
			# Ces points règlent le roulis et la correction du haut transporté.
			divisions[i] = ceili(NOEUDS[i][0].distance_to(NOEUDS[i + 1][0]) / 3.0)
	for i in NOEUDS.size():
		var depart: Array = NOEUDS[i]
		var arrivee: Array = NOEUDS[(i + 1) % NOEUDS.size()]
		var a: Vector3 = depart[0]
		var d: Vector3 = arrivee[0]
		var b: Vector3 = a + depart[1].normalized() * depart[3]
		var c: Vector3 = d - arrivee[1].normalized() * arrivee[2]
		# La dérivée donne les poignées des sous-segments du même Bézier.
		var precedente := divisions[posmod(i - 1, NOEUDS.size())]
		trace.add_point(a, (a - b).normalized() * depart[2] / precedente, (b - a) / divisions[i])
		for j in range(1, divisions[i]):
			var t := float(j) / divisions[i]
			var poignee := a.bezier_derivative(b, c, d, t) / (3.0 * divisions[i])
			trace.add_point(a.bezier_interpolate(b, c, d, t), -poignee, poignee)

	var abscisses := PackedFloat32Array()
	for noeud in NOEUDS:
		abscisses.append(trace.get_closest_offset(noeud[0]))
	# Compense le transport du vecteur haut sur les pentes et au raccord.
	# On mesure tous les décalages avant de changer les tilts et d'invalider le cache.
	var roulis := PackedFloat32Array()
	for i in trace.point_count:
		var distance := trace.get_closest_offset(trace.get_point_position(i))
		var avant := tangente(trace, distance)
		var haut := (Vector3.UP - avant * avant.dot(Vector3.UP)).normalized()
		var haut_bake := trace.sample_baked_up_vector(distance, false)
		roulis.append(inclinaison(distance, abscisses) + haut_bake.signed_angle_to(haut, avant))
	for i in trace.point_count:
		trace.set_point_tilt(i, roulis[i])
	return trace


func inclinaison(distance: float, abscisses: PackedFloat32Array) -> float:
	for profil in TRANSITIONS:
		var debut := abscisses[profil[0]]
		var fin := abscisses[profil[1]]
		if distance >= debut and distance <= fin:
			return lerpf(profil[2], profil[3], smoothstep(debut, fin, distance))
	return 0.0


static func tangente(trace: Curve3D, distance: float) -> Vector3:
	var longueur := trace.get_baked_length()
	var avant := trace.sample_baked(fposmod(distance + DELTA_TANGENTE, longueur), true)
	var arriere := trace.sample_baked(fposmod(distance - DELTA_TANGENTE, longueur), true)
	return (avant - arriere).normalized()


func creer_chaussee(trace: Curve3D) -> PackedScene:
	var longueur := trace.get_baked_length()
	var tranches := ceili(longueur / PAS_CHAUSSEE)
	var reperes: Array[Transform3D] = []
	for i in tranches:
		var distance := longueur * i / tranches
		var normale := trace.sample_baked_up_vector(distance, true)
		var base := Basis.looking_at(tangente(trace, distance), normale)
		reperes.append(Transform3D(base, trace.sample_baked(distance)))
	reperes.append(reperes[0])

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const DIVISIONS_DESSUS := 3
	ruban(surface, reperes, Vector2(-DEMI_LARGEUR, 0), Vector2(DEMI_LARGEUR, 0), Color.WHITE, DIVISIONS_DESSUS)
	var profil := PackedVector2Array([
		Vector2(DEMI_LARGEUR, 0), Vector2(DEMI_LARGEUR, -0.22),
		Vector2(9.33, -0.64), Vector2(7.5, -0.80), Vector2(-7.5, -0.80),
		Vector2(-9.33, -0.64), Vector2(-DEMI_LARGEUR, -0.22), Vector2(-DEMI_LARGEUR, 0),
	])
	var couleurs := PackedColorArray([
		Color("#c98532"), Color("#e8a845"), Color("#b87531"), Color("#e3a650"),
		Color("#b87531"), Color("#e8a845"), Color("#c98532"),
	])
	for i in profil.size() - 1:
		var premier := reperes.size() * (DIVISIONS_DESSUS + 1 + i * 2)
		var couleur := couleurs[i]
		couleur.a = 0.0 # Le matériau réserve le damier à la face roulable.
		ruban(surface, reperes, profil[i], profil[i + 1], couleur, 1, premier)
	var matiere := ShaderMaterial.new()
	matiere.shader = RUBAN
	matiere.set_shader_parameter("longueur", longueur)
	surface.set_material(matiere)
	var mesh := surface.commit()

	var corps := StaticBody3D.new()
	corps.name = "Chaussee"
	corps.collision_layer = 1
	corps.collision_mask = 0
	var visuel := MeshInstance3D.new()
	visuel.name = "Ruban"
	visuel.mesh = mesh
	corps.add_child(visuel)
	visuel.owner = corps
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = mesh.create_trimesh_shape()
	corps.add_child(collision)
	collision.owner = corps
	var scene := PackedScene.new()
	scene.pack(corps)
	corps.free()
	return scene


func ruban(surface: SurfaceTool, reperes: Array[Transform3D], gauche: Vector2, droite: Vector2,
		couleur: Color, divisions: int, premier := 0) -> void:
	var normale := Vector3(gauche.y - droite.y, droite.x - gauche.x, 0).normalized()
	var pas := divisions + 1
	for i in reperes.size():
		var repere := reperes[i]
		for j in pas:
			var fraction := float(j) / divisions
			var point := gauche.lerp(droite, fraction)
			surface.set_color(couleur)
			surface.set_normal(repere.basis * normale)
			surface.set_uv(Vector2(point.x / (2.0 * DEMI_LARGEUR) + 0.5, float(i) / (reperes.size() - 1)))
			surface.add_vertex(repere * Vector3(point.x, point.y, 0))
	for i in reperes.size() - 1:
		for j in divisions:
			var a := premier + i * pas + j
			var b := a + 1
			var c := a + pas
			var d := c + 1
			for index in [a, c, b, b, c, d]:
				surface.add_index(index)
