extends Node3D
## Tremplin de trois mètres de large, bordé d'un anneau « couronne solaire ».
const LARGEUR := 3.6
const LONGUEUR := 4.0
const HAUTEUR := 0.65
var course: Node
var distance := 0.0
var _precedents := {}
var _delais := {}
var flammes: MultiMeshInstance3D
var temps := 0.0

func _ready() -> void:
	process_physics_priority = -2
	construire()

func materiau(couleur: Color, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur
	m.emission_enabled = emission > 0.0
	m.emission = couleur
	m.emission_energy_multiplier = emission
	return m

func construire() -> void:
	var faces := PackedVector3Array([
		Vector3(-LARGEUR/2, 0.02, LONGUEUR), Vector3(LARGEUR/2, HAUTEUR, 0), Vector3(LARGEUR/2, 0.02, LONGUEUR),
		Vector3(-LARGEUR/2, 0.02, LONGUEUR), Vector3(-LARGEUR/2, HAUTEUR, 0), Vector3(LARGEUR/2, HAUTEUR, 0)])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sommet in faces:
		surface.add_vertex(sommet)
	surface.generate_normals()
	var visuel := MeshInstance3D.new()
	visuel.mesh = surface.commit()
	visuel.material_override = materiau(Color("26394d"))
	add_child(visuel)
	var sol := StaticBody3D.new()
	sol.collision_layer = 1
	sol.collision_mask = 0
	var collision := CollisionShape3D.new()
	var forme := ConcavePolygonShape3D.new()
	forme.set_faces(faces)
	forme.backface_collision = true
	collision.shape = forme
	sol.add_child(collision)
	add_child(sol)
	for cote in [-1, 1]:
		var bande := MeshInstance3D.new()
		var boite := BoxMesh.new()
		boite.size = Vector3(0.12, 0.06, LONGUEUR)
		bande.mesh = boite
		bande.material_override = materiau(Color("ffb642"), 1.0)
		bande.position = Vector3(cote * (LARGEUR/2 - 0.1), HAUTEUR/2 + 0.06, LONGUEUR/2)
		bande.rotation.x = atan(HAUTEUR / LONGUEUR)
		add_child(bande)
	for z in [1.0, 2.0, 3.0]:
		var fleche := SurfaceTool.new()
		fleche.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in [Vector3(-0.65, 0, z + 0.3), Vector3(0, 0, z - 0.35), Vector3(0.65, 0, z + 0.3)]:
			p.y = HAUTEUR * (1.0 - p.z/LONGUEUR) + 0.035
			fleche.add_vertex(p)
		fleche.generate_normals()
		var marque := MeshInstance3D.new()
		marque.mesh = fleche.commit()
		marque.material_override = materiau(Color("ffd061"), 0.4)
		add_child(marque)
	# Doubles arcs décalés, dents de flamme torsadées : géométrie originale, sans texture.
	for i in 2:
		var cercle := MeshInstance3D.new()
		var tore := TorusMesh.new()
		tore.inner_radius = 2.42 + i * 0.13
		tore.outer_radius = 2.52 + i * 0.13
		tore.rings = 48
		tore.ring_segments = 6
		cercle.mesh = tore
		cercle.material_override = materiau(Color("ffd061") if i == 0 else Color("f35534"), 1.8)
		cercle.position = Vector3(0, 2.5, -7.0 + i * 0.14)
		cercle.rotation.x = PI/2
		add_child(cercle)
	flammes = MultiMeshInstance3D.new()
	var lot := MultiMesh.new()
	lot.transform_format = MultiMesh.TRANSFORM_3D
	lot.use_colors = true
	var dent := PrismMesh.new()
	dent.size = Vector3(0.35, 0.75, 0.14)
	dent.material = materiau(Color("ff8c35"), 0.5)
	(dent.material as StandardMaterial3D).vertex_color_use_as_albedo = true
	lot.mesh = dent
	lot.instance_count = 24
	flammes.multimesh = lot
	flammes.position = Vector3(0, 2.5, -7)
	add_child(flammes)

func _animer(delta: float) -> void:
	temps += delta
	for i in 24:
		var a := TAU * i / 24.0
		var taille := 0.85 + sin(temps * 6.0 + i * 2.4) * 0.18
		var pose := Transform3D(Basis(Vector3.BACK, -a), Vector3(sin(a), cos(a), 0) * 2.8)
		pose.basis = pose.basis.scaled(Vector3(1, taille, 1))
		flammes.multimesh.set_instance_transform(i, pose)
		flammes.multimesh.set_instance_color(i, Color("ff6732").lerp(Color("ffe786"), (sin(temps*4 + i)+1)/2))

func _physics_process(delta: float) -> void:
	_animer(delta)
	if not is_instance_valid(course):
		return
	for kart: Kart in course.partie.get_node("Karts").get_children():
		if not kart.simule():
			continue
		var id := kart.get_instance_id()
		_delais[id] = maxf(0.0, _delais.get(id, 0.0) - delta)
		var pos := to_local(kart.global_position)
		var apres := to_local(kart.global_position + kart.velocity * delta)
		var avant: Vector3 = _precedents.get(id, pos)
		_precedents[id] = pos
		# Une téléportation n'est jamais un franchissement de lèvre.
		if avant.distance_to(pos) > maxf(3.0, kart.velocity.length() * delta * 3.0):
			avant = pos
		if course.partie.phase != "en_cours" or _delais[id] > 0.0 or kart.aura.en_vol:
			continue
		# Balayage de la lèvre, y compris si un pas parcourt toute la rampe.
		if avant.z < 0.0 or apres.z >= 0.0 or apres.z >= avant.z:
			continue
		var p := avant.lerp(apres, avant.z / (avant.z - apres.z))
		# À pleine vitesse, le contact avec la pente peut soulever le kart
		# dès le pied du tremplin. Garder la traversée de lèvre qui suit ce contact.
		var monte_rampe := avant.z <= LONGUEUR and avant.y <= HAUTEUR + 0.8 and apres.y > pos.y
		var marge_hauteur := 1.3 if monte_rampe else 0.8
		if absf(p.x) > LARGEUR/2 - 0.15 or p.y < -0.3 or p.y > HAUTEUR + marge_hauteur:
			continue
		if kart.velocity.dot(-global_basis.z) < 5.0 or not course.dans_le_sens(kart):
			continue
		if kart.aura.decoller(kart, self):
			_delais[id] = 2.0
