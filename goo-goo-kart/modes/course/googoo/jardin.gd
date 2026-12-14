extends Node3D
## Maillages et formes partagent les mêmes échantillons, en Compatibility
## comme sur le serveur sans rendu. Aucun effet visuel n'ajoute de collision.

const TURBO := preload("res://modes/course/plaque_turbo.tscn")
const SCULPTURE := preload("res://modes/course/googoo/statue.gd")
const STATUE := Vector3(-28, 1.65, 20)
const DEPART := Vector3(-64, 0, -20)
const LARGEUR := 6.5
const BOIS := 4.6
const VENT := [Vector3(-64, 0, -30), Vector3(54, 0, -61), Vector3(30, 0, 73)]
const FLAQUES := [
	[Vector2(56, 5), Vector2(6, 8), 2, 1.0],
	[Vector2(50, 27), Vector2(4, 5), 2, 3.2],
	[Vector2(73, 35), Vector2(5, 7), 2, 5.0],
	[Vector2(49, 51), Vector2(3, 4), 2, 6.8],
	[Vector2(12, 81), Vector2(5, 2.8), 2, 8.5],
	[Vector2(60, 22), Vector2(4, 8), 3, 0.8],
	[Vector2(54, 41), Vector2(3, 5), 3, 2.3],
	[Vector2(70, 53), Vector2(2.5, 4), 3, 4.5],
	[Vector2(-61, -41), Vector2(2.1, 5), 3, 6.0],
	[Vector2(-27, -77), Vector2(5, 2.6), 3, 7.5],
	[Vector2(69, -19), Vector2(2.3, 5), 3, 9.0],
]
var tons: Dictionary[String, StandardMaterial3D] = {}
var taches: Array[Node3D] = []
var contours: Array[PackedVector2Array] = []
var tremplins: Array[StaticBody3D] = []
var grille: StaticBody3D
var voie_bois: Node3D
var voie_secours: Node3D
var lattes: MultiMeshInstance3D
var planches: Array[Transform3D] = []
var turbo_pont: Area3D
var gerbe: MultiMeshInstance3D
var petales: MultiMeshInstance3D
var pont: Node3D
var garde_corps: StaticBody3D
var fond_pont: MeshInstance3D
var tablier: StaticBody3D
var barrage: StaticBody3D
var barrage_sortie: StaticBody3D
var panneau: Label3D
var environnement: WorldEnvironment
var soleil: DirectionalLight3D
var ciel: ProceduralSkyMaterial
var rng := RandomNumberGenerator.new()
var phase := 1
var age_phase := 0.0
var age_eruption := 0.0
var pont_fondu := false
var age_fonte := 0.0
var lattes_deplacees := false
var temps_image := 0.0


func construire(trace: Curve3D, branche: Curve3D, abscisse_barrage: float) -> void:
	set_process(DisplayServer.get_name() != "headless")
	rng.seed = 198273
	palette()
	eclairer()
	construire_chaussee(trace)
	construire_bordures(trace, branche, abscisse_barrage)
	construire_pont(trace, branche, abscisse_barrage)
	construire_jardin(trace, branche)
	construire_statue()
	construire_decor_course(trace, branche)
	construire_flaques()


func palette() -> void:
	var couleurs := {
		"colline": "566f8b", "pin": "206367", "feuille": "59ac79", "roche": "65536b",
		"promenade": "f0b287", "ambre": "ffac44", "toit": "343455", "or": "ffbf35", "sable": "c9a6ac", "rive": "db849d", "bord": "974255",
		"ivoire": "fff1d2", "rouge": "c13742", "encre": "46283d",
		"bois": "b7704a", "joint": "653a3a", "pierre": "ab9faf",
		"herbe": "95ca80", "lac": "49cede", "mousse": "73dd31",
		"flaque": "50a739", "ecume": "cffa54", "montagne": "917894",
		"tronc": "75445c", "rose_clair": "ffc0d8", "rose": "ee82ae",
		"rose_fonce": "d7659c", "turbo": "5289dd",
	}
	for cle: String in couleurs:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(couleurs[cle])
		mat.roughness = 0.85
		tons[cle] = mat
	for cle in ["sable", "promenade"]:
		tons[cle].albedo_texture = preload("res://modes/course/googoo/paves.png")
		tons[cle].texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for cle in ["promenade", "roche", "pierre", "herbe", "colline", "montagne"]:
		tons[cle].cull_mode = BaseMaterial3D.CULL_DISABLED
	tons["ambre"].emission_enabled = true
	tons["ambre"].emission = Color("ff9f3b")
	tons["lac"].albedo_texture = preload("res://modes/course/googoo/rides.png")
	tons["bois"].albedo_texture = tons["lac"].albedo_texture
	tons["bois"].uv1_scale = Vector3(3.0, 0.29, 1)
	tons["lac"].uv1_scale = Vector3(43, 62, 1)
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
	ciel.sky_top_color = Color("329be7")
	ciel.sky_horizon_color = Color("fff2e4")
	ciel.ground_horizon_color = ciel.sky_horizon_color
	ciel.ground_bottom_color = Color("b886a2")
	env.sky.sky_material = ciel
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f6dcf8")
	env.ambient_light_sky_contribution = 0.0
	env.ambient_light_energy = 0.40
	env.fog_enabled = true
	env.fog_sky_affect = 0.12
	ciel.sky_curve = 0.095
	env.fog_light_color = Color("cda8bb")
	env.fog_density = 0.0042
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
	collision_dalles(dessus.mesh, "ChausseeDuJardin")
	ruban(trace, "bord", 0.0, 0.0, 0.025, 0.36, -1.0)
	ruban(trace, "bord", 0.0, 0.0, 0.025, 0.36, 1.0)
	ruban(trace, "ivoire", 0.55, 0.55, 0.018, 0.11, -1.0)
	ruban(trace, "ivoire", 0.55, 0.55, 0.018, 0.11, 1.0)
	for cote: float in [-1, 1]:
		var rive := ruban(trace, "rive", -1.2, -1.2, -0.16, 1.35, cote)
		collision_dalles(rive.mesh, "RiveGauche" if cote < 0 else "RiveDroite")


func construire_bordures(trace: Curve3D, branche: Curve3D, d_barrage: float) -> void:
	# Murets invisibles au bord de la chaussée, assez hauts pour les sauts.
	# Ils s'ouvrent là où le bois de la passerelle rejoint la chaussée.
	var corps := StaticBody3D.new()
	corps.name = "BorduresDuJardin"
	add_child(corps)
	var longueur := trace.get_baked_length()
	var morceaux := ceili(longueur / 1.5)
	var avant := bords(trace, 0.0, -0.3, 0.0, 0.0, 0.0)
	for i in range(1, morceaux + 1):
		var apres := bords(trace, longueur * i / morceaux, -0.3, 0.0, 0.0, 0.0)
		for k in 2:
			var milieu := (avant[k] + apres[k]) / 2
			var d := branche.get_closest_offset(milieu)
			# Conserver une ouverture plus large à la sortie pour le raccord.
			var marge := 0.3 if d < d_barrage else 1.0
			if branche.sample_baked(d).distance_to(milieu) < BOIS + marge:
				continue
			muret(corps, avant[k], apres[k])
		avant = apres

	# Les garde-corps mobiles s'arrêtent aux barrages. Protéger les bords
	# des culées fixes jusqu'à leur intersection avec la chaussée.
	var fin := branche.get_baked_length()
	for entree in [true, false]:
		var depart := 0.0 if entree else fin
		var sens := 1.0 if entree else -1.0
		avant = bords(branche, depart, 0, 0, 0, 0)
		# Deux mètres de recouvrement avec les sections de garde-corps de 3 m.
		for i in range(1, ceili(d_barrage) + 3):
			var apres := bords(branche, depart + sens * i, 0, 0, 0, 0)
			for k in 2:
				if not entree and k == 0:
					continue # L'extérieur de la sortie suit le raccord élargi ci-dessous.
				var milieu := (avant[k] + apres[k]) / 2
				if trace.get_closest_point(milieu).distance_to(milieu) >= LARGEUR - 0.4:
					muret(corps, avant[k], apres[k])
			avant = apres

	# À pleine vitesse, la tangente au pont passe sur le talus décoratif.
	# Prolonger la chaussée sous le bois, du barrage au premier muret droit.
	var sortie := repere(branche, fin - d_barrage - 0.5)
	var a := sortie * Vector3(-BOIS, 0, 0)
	var b := Vector3(-73.6, 0, 18)
	var c := Vector3(-70.5, 0, 13)
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	quad(outil, a, sortie.origin, Vector3(-67, 0, 18), b)
	quad(outil, b, Vector3(-67, 0, 18), Vector3(-67, 0, 13), c)
	var raccord := instance(outil.commit(), "sable", self)
	collision_dalles(raccord.mesh, "RaccordPasserelle")
	muret(corps, a, b)
	muret(corps, b, c)


func muret(corps: StaticBody3D, a: Vector3, b: Vector3) -> void:
	var axe := b - a
	collision_boite(corps, Vector3(0.6, 4.0, axe.length() + 0.4),
		Transform3D(Basis.looking_at(axe.normalized()), (a + b) / 2 + Vector3.UP * 1.5))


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
		outil.set_uv(Vector2(p.x, p.z) / 9.0)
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


# Les quads de ruban, des culées et des tremplins ont le même ordre A D B, D C B.
# Conserver leur plan supérieur et descendre la base sous la route, y compris
# au nez du tremplin. Les joints se recouvrent de 6 cm dans le sens du tour.
func collision_dalles(mesh: Mesh, nom: String) -> StaticBody3D:
	var corps := StaticBody3D.new()
	corps.name = nom
	corps.collision_mask = 0
	var faces := mesh.get_faces()
	for i in range(0, faces.size(), 6):
		var origine := faces[i]
		var points := PackedVector3Array()
		for j in [0, 2]:
			var a := faces[i + j]
			var b := faces[i + 1] if j == 0 else faces[i + 4]
			var marge := (b - a).normalized() * 0.03
			for p: Vector3 in [a - marge, b + marge]:
				points.append(p - origine)
				points.append(Vector3(p.x, -0.85, p.z) - origine)
		var dalle := ConvexPolygonShape3D.new()
		dalle.margin = 0.001
		dalle.points = points
		var forme := CollisionShape3D.new()
		forme.shape = dalle
		forme.position = origine
		corps.add_child(forme)
	add_child(corps)
	return corps


func collision_boite(corps: StaticBody3D, taille: Vector3, pose: Transform3D) -> void:
	var forme := CollisionShape3D.new()
	var volume := BoxShape3D.new()
	volume.size = taille
	forme.shape = volume
	forme.transform = pose
	corps.add_child(forme)


func lot(mesh: Mesh, ton: String, poses: Array[Transform3D], parent: Node3D) -> MultiMeshInstance3D:
	var objet := MultiMeshInstance3D.new()
	# Les seuls lots mobiles (jet, pétales et lattes) sont animés au rendu.
	objet.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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


func construire_pont(trace: Curve3D, branche: Curve3D, d_barrage: float) -> void:
	pont = Node3D.new()
	pont.name = "BoisDeLaPasserelle"
	add_child(pont)
	# Les culées restent sous chaque barrage, même après la perte du tablier.
	var longueur := branche.get_baked_length()
	var fin := longueur - d_barrage
	for intervalle in [Vector2(0, d_barrage + 0.6), Vector2(d_barrage + 0.6, fin - 0.6), Vector2(fin - 0.6, longueur)]:
		var mobile: bool = intervalle.x > 0 and intervalle.y < longueur
		var outil := SurfaceTool.new()
		outil.begin(Mesh.PRIMITIVE_TRIANGLES)
		var avant := bords(branche, intervalle.x, 0, 0.035, 0, 0)
		var n := ceili((intervalle.y - intervalle.x) / 0.55)
		for i in range(1, n + 1):
			var apres := bords(branche, lerpf(intervalle.x, intervalle.y, float(i) / n), 0, 0.035, 0, 0)
			quad(outil, avant[0], avant[1], apres[1], apres[0])
			avant = apres
		var dessus := instance(outil.commit(), "joint", pont if mobile else self)
		var corps := collision_dalles(dessus.mesh, "Tablier" if mobile else "Culee")
		if mobile:
			tablier = corps
			fond_pont = dessus
	garde_corps = StaticBody3D.new()
	garde_corps.name = "GardeCorps"
	add_child(garde_corps)
	var fixes: Array[Transform3D] = []
	var montants: Array[Transform3D] = []
	var lisses: Array[Transform3D] = []
	var capuchons: Array[Transform3D] = []
	for i in range(1, floori(longueur / 0.72)):
		var d := i * 0.72
		var pose := repere(branche, d)
		var mobile := d > d_barrage and d < fin
		(planches if mobile else fixes).append(pose.translated_local(Vector3(0, -0.02, 0)))
		if not mobile:
			continue
		for cote in [-1, 1]:
			for h in [0.48, 0.96]:
				lisses.append(pose.translated_local(Vector3(cote * BOIS, h, 0)))
			if i % 4 == 0:
				collision_boite(garde_corps, Vector3(0.20, 1.04, 3.03),
					pose.translated_local(Vector3(cote * BOIS, 0.48, 0)))
				montants.append(pose.translated_local(Vector3(cote * BOIS, -1.25, 0)))
				capuchons.append(pose.translated_local(Vector3(cote * BOIS, 1.26, 0)))
	var latte := BoxMesh.new()
	latte.size = Vector3(2 * BOIS, 0.16, 0.67)
	lattes = lot(latte, "bois", planches, self)
	lot(latte, "bois", fixes, self)
	lot_boites(Vector3(0.28, 4.9, 0.28), "joint", montants, pont)
	lot_boites(Vector3(0.34, 0.16, 0.34), "or", capuchons, pont)
	lot_boites(Vector3(0.17, 0.16, 1.12), "rouge", lisses, pont)
	barrage = construire_barrage(repere(branche, d_barrage), "AccesPasserelle", BOIS)
	barrage_sortie = construire_barrage(repere(branche, fin), "SortiePasserelle", BOIS)
	var debut := trace.get_closest_offset(branche.sample_baked(0))
	grille = construire_barrage(repere(trace, debut + 14.0), "GrilleDuSanctuaire", LARGEUR)
	voie_bois = Node3D.new()
	voie_secours = Node3D.new()
	add_child(voie_bois)
	add_child(voie_secours)
	for d in [1.5, 4.5, 7.5, 10.5]:
		chevron(repere(branche, d), voie_bois)
		chevron(repere(trace, debut + d), voie_secours)
	var entree := repere(trace, debut - 5)
	torii(entree, 7.1, "")
	panneau = etiquette("", entree * Vector3(0, 5.97, 0.61), 79)
	panneau.rotation.y = entree.basis.get_euler().y
	boite(Vector3(11, 1.32, 0.22), "encre", self, entree.translated_local(Vector3(0, 5.97, 0.2)))


func chevron(pose: Transform3D, parent: Node3D) -> void:
	for cote in [-1, 1]:
		boite(Vector3(2.9, 0.022, 0.49), "or", parent, pose *
			Transform3D(Basis(Vector3.UP, -cote * 0.55), Vector3(cote * 1.18, 0.10, 0)))


func construire_barrage(pose: Transform3D, nom: String, largeur: float) -> StaticBody3D:
	var corps := StaticBody3D.new()
	corps.name = nom
	corps.transform = pose
	add_child(corps)
	collision_boite(corps, Vector3(2 * largeur + 0.4, 2.7, 0.55), Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 0)))
	for h in [0.35, 1.84]:
		boite(Vector3(2 * largeur, 0.20, 0.32), "encre", corps, Transform3D(Basis.IDENTITY, Vector3(0, h, 0)))
	boite(Vector3(2 * largeur, 1.31, 0.28), "rouge", corps, Transform3D(Basis.IDENTITY, Vector3(0, 1.10, 0)))
	for i in 7:
		for cote in [-1, 1]:
			boite(Vector3(0.48, 1.41, 0.04), "ivoire", corps,
				Transform3D(Basis(Vector3.BACK, -0.50), Vector3((i - 3) * largeur / 3.65, 1.10, 0.16 * cote)))
	for cote in [-1, 1]:
		boite(Vector3(0.41, 5.2, 0.46), "encre", corps, Transform3D(Basis.IDENTITY, Vector3(cote * largeur, -0.42, 0)))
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
	for pos: Vector3 in [Vector3(65, 0, 4), Vector3(77, 0, 25), Vector3(55, 0, 55)]:
		plaque(repere(trace, trace.get_closest_offset(pos)).basis, pos)
	# Le bois est plus long. Le turbo laisse assez de ligne droite pour en profiter.
	var elan := repere(branche, 30.0)
	turbo_pont = plaque(elan.basis, elan.origin, pont)
	tremplin(Vector3(48, 0, 18), PI - 0.12)
	tremplin(Vector3(64, 0, 48), PI - 0.4)
	tremplin(Vector3(48, 0, 37), PI - 0.28)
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


func plaque(base: Basis, pos: Vector3, parent: Node3D = self) -> Area3D:
	var zone := TURBO.instantiate() as Area3D
	zone.transform = Transform3D(base, pos + Vector3.UP * 0.06)
	parent.add_child(zone)
	return zone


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
	var corps := collision_dalles(rampe.mesh, "Tremplin%d" % tremplins.size())
	rampe.name = "Rampe"
	rampe.reparent(corps)
	tremplins.append(corps)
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
		boite(Vector3(9.2, 1.3, 0.26), "encre", self, pose.translated_local(Vector3(0, 5.97, 0.20)))
		etiquette(titre, pose * Vector3(0, 5.97, 0.51), 71).rotation.y = pose.basis.get_euler().y


func construire_jardin(trace: Curve3D, branche: Curve3D) -> void:
	if DisplayServer.get_name() != "headless":
		preload("res://modes/course/googoo/paysage.gd").new().construire(self, trace, branche)
	var graines: Array[Transform3D] = []
	graines.resize(72)
	graines.fill(Transform3D.IDENTITY)
	var grain := SphereMesh.new()
	grain.radial_segments = 5
	grain.rings = 3
	petales = lot(grain, "rose_clair", graines, self)
	petales.multimesh.custom_aabb = AABB(Vector3(-80, -1, -87), Vector3(155, 16, 170))


func construire_statue() -> void:
	cylindre(11.0, 10.1, 2.7, 12, "pierre", STATUE - Vector3.UP * 1.95)
	cylindre(10.0, 9.8, 0.64, 12, "encre", STATUE - Vector3.UP * 0.55)
	var statue := Node3D.new()
	statue.set_script(SCULPTURE)
	statue.name = "StatueGooGoo"
	statue.position = STATUE
	statue.rotation.y = -2.88
	statue.scale = Vector3.ONE * 18.5
	add_child(statue)
	var globe := SphereMesh.new()
	globe.radial_segments = 8
	globe.rings = 5
	var poses: Array[Transform3D] = []
	poses.resize(128)
	poses.fill(Transform3D.IDENTITY)
	gerbe = lot(globe, "mousse", poses, self)
	gerbe.position = statue.transform * Vector3(0.0, 0.53, -0.25)
	gerbe.multimesh.custom_aabb = AABB(Vector3(-10, -22, -4), Vector3(36, 34, 52))


func construire_flaques() -> void:
	var cercle := SphereMesh.new()
	cercle.radial_segments = 9
	cercle.rings = 4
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
		var contour := PackedVector2Array()
		for i in 72:
			var a := bord_flaque(i * TAU / 72, rayon)
			var b := bord_flaque((i + 1) * TAU / 72, rayon)
			contour.append(Vector2(a.x, a.z))
			quad(rebord, b, a, a * 0.87, b * 0.87)
			for point in [Vector3.ZERO, a * 0.87, b * 0.87]:
				coeur.set_normal(Vector3.UP)
				coeur.add_vertex(point)
		contours.append(contour)
		instance(rebord.commit(), "ecume", centre)
		instance(coeur.commit(), "flaque", centre)
		var bulles: Array[Transform3D] = []
		for i in 5:
			var eclat := Vector3(rng.randf_range(-0.36, 0.36) * rayon.x, 0.022, rng.randf_range(-0.36, 0.36) * rayon.y)
			bulles.append(Transform3D(Basis.from_scale(Vector3(1.25, 0.21, 0.65)), eclat))
		lot(cercle, "mousse", bulles, centre)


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
	for i in FLAQUES.size():
		var infos: Array = FLAQUES[i]
		var relatif: Vector2 = Vector2(pos.x, pos.z) - infos[0]
		var grossissement := pousse(infos, tour, age, eruption)
		if grossissement <= 0 or (relatif / infos[1]).length_squared() > 1.0:
			continue
		if Geometry2D.is_point_in_polygon(relatif / grossissement, contours[i]):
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
	pont.visible = not fondu or fonte < 1.9
	tablier.collision_layer = 1 if pont.visible else 0
	garde_corps.collision_layer = tablier.collision_layer
	lattes.visible = pont.visible
	barrage.visible = acces_ferme
	barrage_sortie.visible = fondu
	grille.visible = tour < 3
	grille.collision_layer = 1 if grille.visible else 0
	voie_bois.visible = tour < 3
	voie_secours.visible = tour == 3
	fond_pont.visible = not fondu
	turbo_pont.visible = not fondu
	turbo_pont.collision_mask = 0 if fondu else (2 | Kart.CALQUE_FANTOME)
	panneau.text = "DÉVIATION  →" if tour == 3 else "←  PASSERELLE"
	panneau.modulate = Color("ffdb47") if tour == 3 else Color("fff4d8")
	gerbe.visible = phase >= 2
	petales.visible = phase < 3
	for i in taches.size():
		var taille := pousse(FLAQUES[i], phase, age_phase, age_eruption)
		taches[i].visible = taille > 0.0
		if taille > 0.0:
			taches[i].scale = Vector3(taille, 1.0, taille)


func _process(delta: float) -> void:
	if not is_instance_valid(gerbe):
		return
	temps_image += delta
	tons["lac"].uv1_offset.x = fmod(temps_image * 0.028, 1.0)
	var infection := smoothstep(0.0, 10.0, age_eruption) * 0.35
	if phase == 3:
		infection += smoothstep(0.0, 11.0, age_phase) * 0.65
	tons["herbe"].albedo_color = Color("95ca80").lerp(Color("577a30"), infection)
	tons["rive"].albedo_color = Color("db849d").lerp(Color("668138"), infection)
	tons["lac"].albedo_color = Color("49cede").lerp(Color("253e2e"), infection)
	tons["sable"].albedo_color = Color("c9a6ac").lerp(Color("bea797"), infection * 0.68)
	tons["rose_clair"].albedo_color = Color("ffc0d8").lerp(Color("b0ca53"), infection)
	tons["rose"].albedo_color = Color("ee82ae").lerp(Color("8daa4b"), infection)
	tons["rose_fonce"].albedo_color = Color("d7659c").lerp(Color("607d3d"), infection)
	tons["bois"].albedo_color = Color("b7704a").lerp(Color("7e8d32"), smoothstep(0, 5, age_phase) if phase == 3 else 0.0)
	ciel.sky_top_color = Color("329be7").lerp(Color("293040"), infection)
	ciel.sky_horizon_color = Color("fff2e4").lerp(Color("f6e267"), infection)
	ciel.ground_horizon_color = ciel.sky_horizon_color
	soleil.light_color = Color("fff0cb").lerp(Color("dbe4a9"), infection)
	soleil.light_energy = lerpf(0.68, 0.39, infection)
	environnement.environment.fog_light_color = Color("cda8bb").lerp(Color("789544"), infection)
	environnement.environment.fog_density = lerpf(0.0042, 0.0085, infection)
	pont.position.y = -6.0 * smoothstep(0.0, 1.5, age_fonte)
	if (pont_fondu and pont.visible) or (lattes_deplacees and not pont_fondu):
		for i in planches.size():
			var fonte := smoothstep(0, 1.03, age_fonte - absf(i * 2.0 / planches.size() - 1) * 0.8)
			var pose := planches[i].rotated_local(Vector3.BACK, sin(i * 4.3) * fonte)
			pose.origin.y -= fonte * 6.0
			pose.basis = pose.basis.scaled_local(Vector3.ONE * (1.0 - 0.95 * fonte))
			lattes.multimesh.set_instance_transform(i, pose)
		lattes_deplacees = pont_fondu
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
	var intensite := smoothstep(0.0, 1.1, age_eruption) * (0.89 + 0.11 * sin(temps_image * 2.6))
	for i in gerbe.multimesh.instance_count:
		var t := fposmod(temps_image * 0.66 + float(i) * 0.119, 1.0)
		if i < 68:
			t = float(i) / 68
			var axe := Vector3(8, 24 - 76*t, 31)
			var p := Vector3(8*t, t*(24 - 38*t), 31*t)
			var r := intensite * (2.85 + sin(t*31 - 8*temps_image)*0.46)
			var base := Basis(Quaternion(Vector3.UP, axe.normalized())).scaled_local(Vector3(r, 2.8, r))
			gerbe.multimesh.set_instance_transform(i, Transform3D(base, p))
			continue
		var angle := i * 2.39996
		var diffusion := t * (3.0 + (i % 7) * 0.6)
		var p := Vector3(t * (3.0 + i % 12) + cos(angle) * diffusion,
			t * (24.0 - 38.0 * t) + sin(angle) * diffusion,
			t * (25.0 + i % 13) + sin(angle) * diffusion)
		var taille := intensite * (0.95 + (i % 6) * 0.29) * (1.0 - 0.66 * t)
		gerbe.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, 1.45, 1) * taille), p))
