extends Node3D
## Maillages et formes partagent les mêmes échantillons, en Compatibility
## comme sur le serveur sans rendu. Aucun effet visuel n'ajoute de collision.

const TURBO := preload("res://modes/course/plaque_turbo.tscn")
const SCULPTURE := preload("res://modes/course/googoo/statue.gd")
const STATUE := Vector3(-23, 1.65, 26)
const DEPART := Vector3(-64, 0, -20)
const LARGEUR := 6.5
const BOIS := 4.6
const VENT := [Vector3(-64, 0, -30), Vector3(54, 0, -61), Vector3(30, 0, 73)]
const FLAQUES := [
	[Vector2(56, 5), Vector2(6, 8), 2, 1.0],
	[Vector2(46, 26), Vector2(8, 8), 2, 3.2],
	[Vector2(73, 35), Vector2(6, 10), 2, 5.0],
	[Vector2(47, 51), Vector2(5, 6), 2, 6.8],
	[Vector2(12, 81), Vector2(5, 2.8), 2, 8.5],
	[Vector2(60, 22), Vector2(4, 8), 3, 0.8],
	[Vector2(50, 41), Vector2(5, 6), 3, 2.3],
	[Vector2(66, 53), Vector2(4, 5), 3, 4.5],
	[Vector2(-56, -41), Vector2(3.2, 5), 3, 6.0],
	[Vector2(-27, -77), Vector2(5, 2.6), 3, 7.5],
	[Vector2(67, -19), Vector2(2.6, 7), 3, 9.0],
]
var tons: Dictionary[String, StandardMaterial3D] = {}
var taches: Array[Node3D] = []
var debordements: Array[MeshInstance3D] = []
var gerbe: MultiMeshInstance3D
var petales: MultiMeshInstance3D
var pont: Node3D
var tablier: StaticBody3D
var barrage: StaticBody3D
var barrage_sortie: StaticBody3D
var panneau: Label3D
var fleche_interieure: Node3D
var environnement: WorldEnvironment
var soleil: DirectionalLight3D
var ciel: ProceduralSkyMaterial
var rng := RandomNumberGenerator.new()
var phase := 1
var age_phase := 0.0
var age_eruption := 0.0
var pont_fondu := false
var age_fonte := 0.0
var temps_image := 0.0


func construire(trace: Curve3D, branche: Curve3D, abscisse_barrage: float) -> void:
	set_process(DisplayServer.get_name() != "headless")
	rng.seed = 198273
	palette()
	eclairer()
	construire_chaussee(trace)
	construire_pont(branche, abscisse_barrage)
	construire_jardin(trace, branche)
	construire_statue()
	construire_decor_course(trace, branche)
	construire_flaques()


func palette() -> void:
	var couleurs := {
		"sable": "d4a985", "rive": "db849d", "bord": "974255",
		"ivoire": "fff1d2", "rouge": "c13742", "encre": "46283d",
		"bois": "b7704a", "joint": "653a3a", "pierre": "ab9faf",
		"herbe": "c984a6", "lac": "439caa", "mousse": "73dd31",
		"flaque": "50a739", "ecume": "cffa54", "montagne": "917894",
		"tronc": "75445c", "rose_clair": "ffc0d8", "rose": "ee82ae",
		"rose_fonce": "d7659c", "turbo": "5289dd",
	}
	for cle: String in couleurs:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(couleurs[cle])
		mat.roughness = 0.85
		tons[cle] = mat
	for cle in ["lac", "flaque", "mousse", "ecume"]:
		tons[cle].roughness = 0.32
	tons["ecume"].emission_enabled = true
	tons["ecume"].emission = Color("7ea838")
	tons["ecume"].emission_energy_multiplier = 0.35


func eclairer() -> void:
	environnement = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	ciel = ProceduralSkyMaterial.new()
	ciel.sky_top_color = Color("618bc3")
	ciel.sky_horizon_color = Color("ffd8cc")
	ciel.ground_horizon_color = ciel.sky_horizon_color
	ciel.ground_bottom_color = Color("b886a2")
	env.sky.sky_material = ciel
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f6dcf8")
	env.ambient_light_sky_contribution = 0.0
	env.ambient_light_energy = 0.33
	env.fog_enabled = true
	env.fog_light_color = Color("cda8bb")
	env.fog_density = 0.0016
	environnement.environment = env
	add_child(environnement)
	soleil = DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-49, -32, 0)
	soleil.light_color = Color("fff0cb")
	soleil.light_energy = 0.66
	soleil.shadow_enabled = true
	soleil.directional_shadow_max_distance = 145.0
	add_child(soleil)


func construire_chaussee(trace: Curve3D) -> void:
	var dessus := ruban(trace, "sable", 0.0, 0.0, 0.0)
	collision_maillage(dessus.mesh, "ChausseeDuJardin", self)
	ruban(trace, "bord", 0.0, 0.0, 0.025, 0.36, -1.0)
	ruban(trace, "bord", 0.0, 0.0, 0.025, 0.36, 1.0)
	ruban(trace, "ivoire", 0.55, 0.55, 0.018, 0.11, -1.0)
	ruban(trace, "ivoire", 0.55, 0.55, 0.018, 0.11, 1.0)
	ruban(trace, "rive", -1.2, -1.2, -0.16, 1.35, -1.0)
	ruban(trace, "rive", -1.2, -1.2, -0.16, 1.35, 1.0)


func repere(trace: Curve3D, d: float) -> Transform3D:
	var longueur := trace.get_baked_length()
	var avant := fposmod(d + 0.2, longueur) if trace.closed else minf(d + 0.2, longueur)
	var arriere := fposmod(d - 0.2, longueur) if trace.closed else maxf(d - 0.2, 0.0)
	var axe := trace.sample_baked(avant) - trace.sample_baked(arriere)
	return Transform3D(Basis.looking_at(axe.normalized()), trace.sample_baked(d))


func largeurs(trace: Curve3D, d: float) -> Vector2:
	var p := trace.sample_baked(d)
	# La chaussée s'évase dans la plaine sans rétrécir au niveau des portes.
	var ouverture := smoothstep(-24.0, 14.0, p.z) * (1.0 - smoothstep(44.0, 77.0, p.z))
	ouverture *= smoothstep(19.0, 52.0, p.x)
	return Vector2(LARGEUR + 9.0 * ouverture, LARGEUR + 16.0 * ouverture)


func bords(trace: Curve3D, d: float, retrait: float, altitude: float, epaisseur: float, cote: float) -> PackedVector3Array:
	var pose := repere(trace, d)
	var largeur := largeurs(trace, d) if trace.closed else Vector2.ONE * BOIS
	var a := -largeur.x + retrait
	var b := largeur.y - retrait
	if cote < 0:
		b = a + epaisseur
	elif cote > 0:
		a = b - epaisseur
	return PackedVector3Array([pose * Vector3(a, altitude, 0), pose * Vector3(b, altitude, 0)])


func ruban(trace: Curve3D, ton: String, retrait_debut: float, retrait_fin: float, altitude: float,
		epaisseur := 0.0, cote := 0.0, parent: Node3D = self) -> MeshInstance3D:
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	var longueur := trace.get_baked_length()
	var morceaux := ceili(longueur / 0.9)
	var avant := bords(trace, 0.0, retrait_debut, altitude, epaisseur, cote)
	for i in range(1, morceaux + 1):
		var fraction := float(i) / morceaux
		var apres := bords(trace, longueur * fraction, lerpf(retrait_debut, retrait_fin, fraction), altitude, epaisseur, cote)
		quad(outil, avant[0], avant[1], apres[1], apres[0])
		avant = apres
	return instance(outil.commit(), ton, parent)


func quad(outil: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normale := Vector3.UP) -> void:
	for p in [a, d, b, d, c, b]:
		outil.set_normal(normale)
		outil.add_vertex(p)


func instance(mesh: Mesh, ton: String, parent: Node3D, pose := Transform3D.IDENTITY) -> MeshInstance3D:
	var objet := MeshInstance3D.new()
	objet.mesh = mesh
	objet.material_override = tons[ton]
	objet.transform = pose
	parent.add_child(objet)
	return objet


func boite(taille: Vector3, ton: String, parent: Node3D, pose: Transform3D) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = taille
	return instance(mesh, ton, parent, pose)


func cylindre(rayon: float, haut: float, hauteur: float, faces: int, ton: String, position_locale: Vector3) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = rayon
	mesh.top_radius = haut
	mesh.height = hauteur
	mesh.radial_segments = faces
	return instance(mesh, ton, self, Transform3D(Basis.IDENTITY, position_locale))


func collision_maillage(mesh: Mesh, nom: String, parent: Node3D) -> StaticBody3D:
	var corps := StaticBody3D.new()
	corps.name = nom
	var forme := CollisionShape3D.new()
	forme.shape = mesh.create_trimesh_shape()
	corps.add_child(forme)
	parent.add_child(corps)
	return corps


func collision_boite(corps: StaticBody3D, taille: Vector3, position_locale: Vector3) -> void:
	var forme := CollisionShape3D.new()
	var volume := BoxShape3D.new()
	volume.size = taille
	forme.shape = volume
	forme.position = position_locale
	corps.add_child(forme)


func lot(mesh: Mesh, ton: String, poses: Array[Transform3D], parent: Node3D) -> MultiMeshInstance3D:
	var objet := MultiMeshInstance3D.new()
	var multi := MultiMesh.new()
	multi.mesh = mesh
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.instance_count = poses.size()
	for i in poses.size():
		multi.set_instance_transform(i, poses[i])
	objet.multimesh = multi
	objet.material_override = tons[ton]
	parent.add_child(objet)
	return objet


func lot_boites(taille: Vector3, ton: String, poses: Array[Transform3D], parent: Node3D) -> void:
	var mesh := BoxMesh.new()
	mesh.size = taille
	lot(mesh, ton, poses, parent)


func construire_pont(branche: Curve3D, d_barrage: float) -> void:
	pont = Node3D.new()
	pont.name = "BoisDeLaPasserelle"
	add_child(pont)
	var terrain := ruban(branche, "joint", 0.0, 0.0, 0.008, 0.0, 0.0, pont)
	tablier = collision_maillage(terrain.mesh, "Tablier", self)
	var planches: Array[Transform3D] = []
	var montants: Array[Transform3D] = []
	var longueur := branche.get_baked_length()
	for i in range(3, floori(longueur / 0.76) - 3):
		var pose := repere(branche, i * 0.76)
		planches.append(pose.translated_local(Vector3(0, -0.05, 0)))
		if i % 4 == 0:
			for cote in [-1, 1]:
				montants.append(pose.translated_local(Vector3(cote * BOIS, 0.46, 0)))
	lot_boites(Vector3(2 * BOIS, 0.16, 0.70), "bois", planches, pont)
	lot_boites(Vector3(0.26, 1.3, 0.27), "joint", montants, pont)
	for cote in [-1.0, 1.0]:
		ruban(branche, "bois", 0.04, 0.04, 0.77, 0.20, cote, pont)
		ruban(branche, "bois", 0.08, 0.08, -0.27, 0.28, cote, pont)
	barrage = construire_barrage(repere(branche, d_barrage), "AccesPasserelle")
	barrage_sortie = construire_barrage(repere(branche, longueur - 15.0), "SortiePasserelle")
	panneau = etiquette("PASSERELLE", Vector3(-43, 4.4, 57), 112)
	panneau.rotation.y = -0.60
	fleche_interieure = etiquette("CONTOURNEMENT  →", Vector3(-31, 3.4, 51), 93)
	fleche_interieure.rotation.y = -0.65


func construire_barrage(pose: Transform3D, nom: String) -> StaticBody3D:
	var corps := StaticBody3D.new()
	corps.name = nom
	corps.transform = pose
	add_child(corps)
	collision_boite(corps, Vector3(2 * BOIS + 0.3, 2.7, 0.55), Vector3(0, 1.2, 0))
	boite(Vector3(2 * BOIS + 0.3, 1.08, 0.34), "rouge", corps, Transform3D(Basis.IDENTITY, Vector3(0, 0.96, 0)))
	for i in 5:
		for cote in [-1, 1]:
			boite(Vector3(0.22, 1.0, 0.015), "ivoire", corps,
				Transform3D(Basis(Vector3.BACK, -0.50), Vector3(3.6 - i * 1.8, 0.96, 0.18 * cote)))
	for cote in [-1, 1]:
		boite(Vector3(0.41, 6.4, 0.46), "encre", corps, Transform3D(Basis.IDENTITY, Vector3(cote * BOIS, -1.6, 0)))
	return corps


func etiquette(texte: String, position_locale: Vector3, taille: int) -> Label3D:
	var label := Label3D.new()
	label.text = texte
	label.font_size = taille
	label.pixel_size = 0.013
	label.outline_size = 22
	label.modulate = Color("fff4d8")
	label.outline_modulate = Color("4a243b")
	label.position = position_locale
	label.double_sided = true
	add_child(label)
	return label


func construire_decor_course(trace: Curve3D, branche: Curve3D) -> void:
	var clair: Array[Transform3D] = []
	var sombre: Array[Transform3D] = []
	for rang in 2:
		for col in 12:
			var pose := Transform3D(Basis.IDENTITY, DEPART + Vector3((col - 5.5) * 1.06, 0.04, (rang - 0.5) * 0.61))
			(clair if (col + rang) % 2 == 0 else sombre).append(pose)
	lot_boites(Vector3(1.06, 0.026, 0.61), "ivoire", clair, self)
	lot_boites(Vector3(1.06, 0.026, 0.61), "encre", sombre, self)
	torii(Transform3D(Basis.IDENTITY, DEPART + Vector3(0, 0, -1.8)), 7.1, "CIRCUIT GOOGOO")
	torii(repere(trace, trace.get_closest_offset(Vector3(33, 0, -77))), 7.1, "")
	fleche(Vector3(-64, 0.051, -28), 4.8, "rouge")
	fleche(Vector3(-59.8, 0.051, -29), 3.0, "ivoire")
	fleche(Vector3(-68.2, 0.051, -29), 3.0, "ivoire")
	for pos: Vector3 in [Vector3(63, 0, 4), Vector3(77, 0, 25), Vector3(52, 0, 55)]:
		plaque(repere(trace, trace.get_closest_offset(pos)).basis, pos)
	# Le bois est plus long. Le turbo laisse assez de ligne droite pour en profiter.
	var elan := repere(branche, 30.0)
	plaque(elan.basis, elan.origin, pont)
	tremplin(Vector3(48, 0, 18), PI - 0.12)
	tremplin(Vector3(67, 0, 48), PI - 0.4)
	tremplin(Vector3(47, 0, 37), PI - 0.28)
	var centres := [Vector3(-63, 0, -57), Vector3(10, 0, -75), Vector3(58, 0, 9),
		Vector3(60, 0, 31), Vector3(63, 0, 53), Vector3(27, 0, 76)]
	for i in centres.size():
		var pose := repere(trace, trace.get_closest_offset(centres[i]))
		pose.origin = centres[i]
		for j in 3:
			var cube := Marker3D.new()
			cube.name = "CubeGooGoo%d_%d" % [i, j]
			cube.transform = pose.translated_local(Vector3((j - 1) * 3.4, 0.5, 0))
			add_child(cube)
			cube.add_to_group("points_cubes")


func fleche(pos: Vector3, taille: float, ton: String) -> void:
	boite(Vector3(taille * 0.24, 0.018, taille * 0.58), ton, self, Transform3D(Basis.IDENTITY, pos))
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in [pos + Vector3(-taille * 0.34, 0, -taille * 0.14), pos + Vector3(0, 0, -taille * 0.69),
			pos + Vector3(taille * 0.34, 0, -taille * 0.14)]:
		outil.set_normal(Vector3.UP)
		outil.add_vertex(p)
	instance(outil.commit(), ton, self)


func plaque(base: Basis, pos: Vector3, parent: Node3D = self) -> void:
	var zone := TURBO.instantiate() as Area3D
	zone.transform = Transform3D(base, pos + Vector3.UP * 0.06)
	parent.add_child(zone)
	zone.get_node("Plaque").material_override = tons["turbo"]
	for i in 3:
		for cote in [-1, 1]:
			var pose := Transform3D(Basis(Vector3.UP, cote * 0.62), Vector3(cote * 0.55, 0.036, i * 1.0 - 1.0))
			boite(Vector3(1.55, 0.02, 0.19), "ivoire", zone, pose)


func tremplin(pos: Vector3, angle: float) -> void:
	var pose := Transform3D(Basis(Vector3.UP, angle), pos)
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := pose * Vector3(-2.2, 0.018, 2.8)
	var b := pose * Vector3(2.2, 0.018, 2.8)
	var c := pose * Vector3(2.2, 1.18, -2.4)
	var d := pose * Vector3(-2.2, 1.18, -2.4)
	quad(outil, a, b, c, d, (b - a).cross(d - a).normalized())
	var rampe := instance(outil.commit(), "rouge", self)
	collision_maillage(rampe.mesh, "Tremplin", self)
	for cote in [-1.0, 1.0]:
		boite(Vector3(0.15, 0.06, 5.25), "ivoire", self, pose *
			Transform3D(Basis(Vector3.RIGHT, 0.22), Vector3(cote * 2.03, 0.64, 0.2)))


func torii(pose: Transform3D, demi_largeur: float, titre: String) -> void:
	for cote in [-1.0, 1.0]:
		var colonne := pose * Transform3D(Basis.IDENTITY, Vector3(cote * demi_largeur, 3.4, 0))
		boite(Vector3(0.83, 7.0, 0.83), "rouge", self, colonne)
		boite(Vector3(1.13, 1.25, 1.13), "encre", self, colonne.translated_local(Vector3(0, -2.8, 0)))
		boite(Vector3(3.1, 0.33, 1.25), "encre", self, pose *
			Transform3D(Basis(Vector3.BACK, cote * 0.13), Vector3(cote * (demi_largeur + 0.35), 7.35, 0)))
	boite(Vector3(demi_largeur * 2 + 2.0, 0.36, 1.18), "encre", self, pose.translated_local(Vector3(0, 7.23, 0)))
	boite(Vector3(demi_largeur * 2 + 1.3, 0.66, 0.91), "rouge", self, pose.translated_local(Vector3(0, 6.80, 0)))
	boite(Vector3(demi_largeur * 2 + 1.7, 0.31, 0.65), "rouge", self, pose.translated_local(Vector3(0, 5.12, 0)))
	if not titre.is_empty():
		boite(Vector3(7.7, 1.3, 0.26), "encre", self, pose.translated_local(Vector3(0, 5.97, 0.20)))
		etiquette(titre, pose * Vector3(0, 5.97, 0.38), 71).rotation.y = pose.basis.get_euler().y


func construire_jardin(trace: Curve3D, branche: Curve3D) -> void:
	cylindre(460, 460, 1.0, 64, "lac", Vector3(0, -5.3, 0))
	var bosquets: Array[Vector3] = []
	for data in [[Vector2(-10, -26), Vector2(48, 33)], [Vector2(-8, 23), Vector2(25, 21)],
			[Vector2(11, 36), Vector2(20, 32)], [Vector2(-81, -58), Vector2(12, 39)],
			[Vector2(95, -39), Vector2(20, 36)], [Vector2(70, 76), Vector2(17, 18)],
			[Vector2(-29, 86), Vector2(25, 14)], [Vector2(15, -100), Vector2(48, 14)]]:
		var centre: Vector2 = data[0]
		var rayons: Vector2 = data[1]
		var motte := cylindre(1.0, 0.94, 1.0, 20, "herbe", Vector3(centre.x, -2.6, centre.y))
		motte.scale = Vector3(rayons.x, 3.0, rayons.y)
		motte.rotation.y = rng.randf_range(-0.2, 0.2)
		for i in 12:
			var a := 2.4 * i
			var r := sqrt(float(i) / 12.0) * 0.72
			var pos := Vector3(centre.x + cos(a) * r * rayons.x, -1.05, centre.y + sin(a) * r * rayons.y)
			if trace.get_closest_point(pos).distance_to(pos) > 22 and pos.distance_to(STATUE) > 12:
				bosquets.append(pos)
	for i in 24:
		var angle := TAU * float(i) / 24.0
		var position_locale := Vector3(cos(angle) * 162.0, -2, sin(angle) * 151.0)
		var montagne := cylindre(rng.randf_range(15.0, 31.0), rng.randf_range(1.0, 7.0),
			rng.randf_range(18.0, 53.0), 6, "montagne", position_locale)
		montagne.rotation.y = rng.randf() * TAU
	var troncs: Array[Transform3D] = []
	var fleurs: Array[Array] = [[], [], []]
	for i in 95:
		var pose := repere(trace, trace.get_baked_length() * (float(i) + 0.37) / 95)
		var largeur := largeurs(trace, trace.get_baked_length() * (float(i) + 0.37) / 95)
		var cote := -1.0 if i % 3 != 0 else 1.0
		var pos := pose * Vector3(cote * (largeur.x if cote < 0.0 else largeur.y) + cote * rng.randf_range(3.7, 9.2), -0.3, 0)
		var proche := trace.get_closest_offset(pos)
		var local := repere(trace, proche).affine_inverse() * pos
		var bord := largeurs(trace, proche)
		if (local.x > -bord.x - 3.0 and local.x < bord.y + 3.0) or branche.get_closest_point(pos).distance_to(pos) < 8.8:
			continue
		if pos.distance_to(STATUE) < 12.0:
			continue
		arbre(pos, rng.randf_range(0.74, 1.35), troncs, fleurs)
	for pos in bosquets:
		arbre(pos, rng.randf_range(0.66, 1.1), troncs, fleurs)
	var tronc := CylinderMesh.new()
	tronc.top_radius = 0.23
	tronc.bottom_radius = 0.56
	tronc.height = 4.4
	tronc.radial_segments = 6
	lot(tronc, "tronc", troncs, self)
	var mesh := SphereMesh.new()
	mesh.radial_segments = 8
	mesh.rings = 4
	for i in 3:
		var poses: Array[Transform3D] = []
		poses.assign(fleurs[i])
		lot(mesh, ["rose_clair", "rose", "rose_fonce"][i], poses, self)
	var graines: Array[Transform3D] = []
	graines.resize(72)
	graines.fill(Transform3D.IDENTITY)
	var grain := SphereMesh.new()
	grain.radial_segments = 5
	grain.rings = 3
	petales = lot(grain, "rose_clair", graines, self)
	petales.multimesh.custom_aabb = AABB(Vector3(-80, -1, -87), Vector3(155, 16, 170))
	construire_berges(trace)


func arbre(pos: Vector3, taille: float, troncs: Array[Transform3D], fleurs: Array[Array]) -> void:
	var base := Basis(Vector3.FORWARD, rng.randf_range(-0.22, 0.22)).scaled(Vector3.ONE * taille)
	troncs.append(Transform3D(base, pos + Vector3.UP * 1.8 * taille))
	for i in 6:
		var a := TAU * i / 6.0
		var bout := pos + Vector3(cos(a) * 1.55, 4.7 + rng.randf_range(-0.65, 1.4), sin(a) * 1.55) * taille
		if i < 3:
			var depart := pos + Vector3.UP * 2.5 * taille
			var axe := bout - depart
			var pivot := Basis(Quaternion(Vector3.UP, axe.normalized())).scaled_local(Vector3(taille * 0.57, axe.length() / 4.4, taille * 0.57))
			troncs.append(Transform3D(pivot, (bout + depart) * 0.5))
		var echelle := Vector3(rng.randf_range(3.1, 4.4), rng.randf_range(2.4, 3.6), 3.5) * taille
		fleurs[i % 3].append(Transform3D(Basis.from_scale(echelle), bout))


func construire_berges(trace: Curve3D) -> void:
	var pierres: Array[Transform3D] = []
	var lanternes: Array[Transform3D] = []
	for i in range(2, 111):
		var d := trace.get_baked_length() * float(i) / 113
		var pose := repere(trace, d)
		var bord := largeurs(trace, d)
		for cote in [-1.0, 1.0]:
			var x := -bord.x if cote < 0.0 else bord.y
			var pos := pose * Vector3(x + cote * 0.53, -0.20, 0)
			var facteur := rng.randf_range(0.7, 1.4)
			pierres.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * facteur), pos))
			if i % 6 == 0:
				lanternes.append(pose.translated_local(Vector3(x + cote * 1.08, 0.65, 0)))
	var rocher := SphereMesh.new()
	rocher.radius = 0.65
	rocher.height = 0.66
	rocher.rings = 3
	rocher.radial_segments = 6
	lot(rocher, "pierre", pierres, self)
	lot_boites(Vector3(0.35, 1.28, 0.35), "pierre", lanternes, self)
	var toits: Array[Transform3D] = []
	var lampes: Array[Transform3D] = []
	for pose in lanternes:
		toits.append(pose.translated_local(Vector3(0, 0.55, 0)))
		lampes.append(pose.translated_local(Vector3(0, 0.30, 0)))
	lot_boites(Vector3(0.83, 0.20, 0.83), "encre", toits, self)
	lot_boites(Vector3(0.56, 0.40, 0.56), "ivoire", lampes, self)


func construire_statue() -> void:
	cylindre(11.0, 10.1, 2.7, 12, "pierre", STATUE - Vector3.UP * 1.95)
	cylindre(10.0, 9.8, 0.64, 12, "encre", STATUE - Vector3.UP * 0.55)
	var statue := Node3D.new()
	statue.set_script(SCULPTURE)
	statue.name = "StatueGooGoo"
	statue.position = STATUE
	statue.rotation.y = -2.00
	statue.scale = Vector3.ONE * 18.5
	add_child(statue)
	var globe := SphereMesh.new()
	globe.radial_segments = 8
	globe.rings = 5
	var poses: Array[Transform3D] = []
	poses.resize(55)
	poses.fill(Transform3D.IDENTITY)
	gerbe = lot(globe, "mousse", poses, self)
	gerbe.position = statue.transform * Vector3(0.0, 0.53, -0.25)
	gerbe.multimesh.custom_aabb = AABB(Vector3(-8, -16, -13), Vector3(63, 54, 51))


func construire_flaques() -> void:
	for infos in FLAQUES:
		var pos: Vector2 = infos[0]
		var rayon: Vector2 = infos[1]
		var centre := Node3D.new()
		centre.position = Vector3(pos.x, 0.08, pos.y)
		add_child(centre)
		taches.append(centre)
		var rebord := SurfaceTool.new()
		var coeur := SurfaceTool.new()
		rebord.begin(Mesh.PRIMITIVE_TRIANGLES)
		coeur.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 36:
			var a := bord_flaque(i * TAU / 36, rayon)
			var b := bord_flaque((i + 1) * TAU / 36, rayon)
			quad(rebord, b, a, a * 0.87, b * 0.87)
			for point in [Vector3.ZERO, a * 0.87, b * 0.87]:
				coeur.set_normal(Vector3.UP)
				coeur.add_vertex(point)
		instance(rebord.commit(), "ecume", centre)
		instance(coeur.commit(), "flaque", centre)
		for i in 5:
			var eclat := Vector3(rng.randf_range(-0.6, 0.6) * rayon.x, 0.022, rng.randf_range(-0.6, 0.6) * rayon.y)
			var cercle := SphereMesh.new()
			cercle.radial_segments = 9
			cercle.rings = 4
			instance(cercle, "mousse", centre, Transform3D(Basis.from_scale(Vector3(1.25, 0.21, 0.65)), eclat))
	for pos: Vector3 in [Vector3(-10, -1.02, 33), Vector3(-2, -1.02, 42), Vector3(7, -1.02, 44),
			Vector3(13, -1.02, 52), Vector3(20, -1.02, 29)]:
		debordements.append(cylindre(1.0, 0.95, 0.21, 13, "flaque", pos))


func bord_flaque(angle: float, rayon: Vector2) -> Vector3:
	return Vector3(cos(angle) * rayon.x, 0, sin(angle) * rayon.y) * contour_flaque(angle)


func contour_flaque(angle: float) -> float:
	return 0.91 + 0.065 * sin(angle * 5.0) + 0.025 * cos(angle * 8.0)


func pousse(infos: Array, tour: int, age: float, eruption: float) -> float:
	if tour < int(infos[2]):
		return 0.0
	var secondes := eruption if infos[2] == 2 else age
	return smoothstep(float(infos[3]), float(infos[3]) + 3.2, secondes)


func ralentit(pos: Vector3, tour: int, age: float, eruption: float) -> bool:
	if tour == 1 or pos.y < -0.3 or pos.y > 0.95:
		return false
	for infos in FLAQUES:
		var grossissement := pousse(infos, tour, age, eruption)
		var relatif: Vector2 = (Vector2(pos.x, pos.z) - infos[0]) / infos[1]
		if grossissement > 0.0 and relatif.length() < grossissement * contour_flaque(relatif.angle()):
			return true
	return false


func appliquer(tour: int, age: float, eruption: float, acces_ferme: bool, fondu: bool, fonte: float) -> void:
	phase = tour
	age_phase = age
	age_eruption = eruption
	pont_fondu = fondu
	age_fonte = fonte
	barrage.collision_layer = 1 if acces_ferme else 0
	barrage_sortie.collision_layer = 1 if fondu else 0
	tablier.collision_layer = 0 if fondu else 1
	barrage.visible = acces_ferme
	barrage_sortie.visible = fondu
	panneau.text = "PONT FONDU  ·  DÉVIATION" if fondu else ("PONT EN TRAIN DE FONDRE" if tour == 3 else "PASSERELLE")
	panneau.modulate = Color("f4eb71") if tour == 3 else Color("fff4d8")
	fleche_interieure.visible = tour == 3


func _process(delta: float) -> void:
	if not is_instance_valid(gerbe):
		return
	temps_image += delta
	var infection := smoothstep(0.0, 10.0, age_eruption) * 0.51
	if phase == 3:
		infection += smoothstep(0.0, 11.0, age_phase) * 0.49
	tons["herbe"].albedo_color = Color("c984a6").lerp(Color("577a30"), infection)
	tons["rive"].albedo_color = Color("db849d").lerp(Color("668138"), infection)
	tons["lac"].albedo_color = Color("439caa").lerp(Color("253e2e"), infection)
	tons["sable"].albedo_color = Color("d4a985").lerp(Color("a6914d"), infection * 0.68)
	tons["rose_clair"].albedo_color = Color("ffc0d8").lerp(Color("b0ca53"), infection)
	tons["rose"].albedo_color = Color("ee82ae").lerp(Color("8daa4b"), infection)
	tons["rose_fonce"].albedo_color = Color("d7659c").lerp(Color("607d3d"), infection)
	tons["bois"].albedo_color = Color("b7704a").lerp(Color("83b937"), smoothstep(0, 5, age_phase) if phase == 3 else 0.0)
	ciel.sky_top_color = Color("618bc3").lerp(Color("56664e"), infection)
	ciel.sky_horizon_color = Color("ffd8cc").lerp(Color("e5c779"), infection)
	ciel.ground_horizon_color = ciel.sky_horizon_color
	soleil.light_color = Color("fff0cb").lerp(Color("dbe4a9"), infection)
	soleil.light_energy = lerpf(0.66, 0.48, infection)
	environnement.environment.fog_light_color = Color("cda8bb").lerp(Color("73876b"), infection)
	environnement.environment.fog_density = lerpf(0.0016, 0.0026, infection)
	pont.position.y = -5.2 * smoothstep(0.0, 1.9, age_fonte)
	pont.visible = not pont_fondu or age_fonte < 1.9
	gerbe.visible = phase >= 2
	petales.visible = phase < 3
	for i in taches.size():
		var taille := pousse(FLAQUES[i], phase, age_phase, age_eruption)
		taches[i].visible = taille > 0.0
		taches[i].scale = Vector3(taille, 1.0, taille)
	for i in debordements.size():
		var fonte := smoothstep(0.55 + i * 0.06, 0.70 + i * 0.06, infection)
		debordements[i].visible = fonte > 0.0
		debordements[i].scale = Vector3(10.0 * fonte, 1.0, 5.4 * fonte)
	if gerbe.visible:
		animer_eruption()
	if petales.visible:
		animer_petales()


func animer_petales() -> void:
	for i in petales.multimesh.instance_count:
		var t := fposmod(temps_image * 0.22 + i * 0.193, 1.0)
		var centre: Vector3 = VENT[i % VENT.size()]
		var vent := Vector3(sin(i * 2.4) * 14 + t * 5, (1.0 - t) * 8, cos(i * 2.4) * 12 + sin(t * TAU) * 0.9)
		var pose := Basis(Vector3.FORWARD, t * TAU + i).scaled_local(Vector3(0.20, 0.045, 0.13))
		petales.multimesh.set_instance_transform(i, Transform3D(pose, centre + vent))


func animer_eruption() -> void:
	var intensite := smoothstep(0.0, 1.1, age_eruption) * (0.78 + 0.22 * sin(temps_image * 2.6))
	for i in gerbe.multimesh.instance_count:
		var t := fposmod(temps_image * 0.66 + float(i) * 0.119, 1.0)
		var angle := i * 2.39996
		var diffusion := t * (3.0 + (i % 7) * 0.6)
		var p := Vector3(t * (26.0 + i % 12) + cos(angle) * diffusion,
			t * (76.0 - 89.0 * t) + sin(angle) * diffusion,
			t * (7.0 + i % 13) + sin(angle) * diffusion)
		var taille := intensite * (0.95 + (i % 6) * 0.29) * (1.0 - 0.66 * t)
		gerbe.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, 1.45, 1) * taille), p))
