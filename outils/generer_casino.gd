extends SceneTree
## godot --headless --path goo-goo-kart -s "$PWD/outils/generer_casino.gd"

const DESTINATION := "res://arenes/casino/casino.tscn"
const ASSETS := "res://assets/arenes/casino/"
const CENTRE := Vector3(-30.5, 0, 0)
const ECHELLE_ROULETTE := 1.22
const PROFIL_CUVETTE := [
	Vector2(18.5, 0), Vector2(18.32, 0), Vector2(17.92, 0.17), Vector2(17.45, 0.17),
	Vector2(16.9, 0.04), Vector2(13.45, -0.84), Vector2(11.25, -1.30),
	Vector2(10.75, -1.30), Vector2(0, -1.30),
]
const PROFIL_BORD := [
	Vector2(1.00, -0.22), Vector2(0.82, 0.28), Vector2(0.81, 1.29),
	Vector2(0.64, 1.80), Vector2(0.30, 2.14), Vector2(-0.31, 2.14),
	Vector2(-0.71, 1.82), Vector2(-0.92, 1.28), Vector2(-0.89, 0.27),
	Vector2(-0.76, -0.22),
]
const ORDRE := [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23,
	10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26]
const ROUGES := [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36]
const PAS_ROULETTE := 148

var scene: Node3D
var feutre := mat("14543a", 1.0, 0.0, 0.02)
var or_poli := mat("bd8037", 0.37, 0.33, 0.05)
var ivoire := mat("e1c489", 0.75, 0.05, 0.12)
var bois := mat("713e27", 0.54, 0.05)
var bois_clair := mat("7e472d", 0.62, 0.05)
var noyer := mat("502421", 0.48, 0.04)
var cuir := mat("63172c", 0.45, 0.04)
var rouge := mat("a5253d", 0.84, 0.03, 0.05)
var noir := mat("202328", 0.85, 0.04, 0.10)
var vert := mat("277b42", 0.78, 0.03, 0.11)
var bronze := mat("5d3740", 0.47, 0.1)
var lumiere := mat("ffc566", 0.39, 0.0, 1.1)
var moquette := mat("442039", 1.0, 0.0, 0.11)
var murs := mat("321c31", 0.79, 0.0, 0.13)
var velours := mat("601a31", 0.94, 0.0, 0.09)


func _initialize() -> void:
	executer.call_deferred()


func executer() -> void:
	scene = Node3D.new()
	scene.name = "RouletteDuCasino"
	root.add_child(scene)
	eclairage()
	var pieces := noeud(scene, "Pieces")
	table(pieces)
	roulette(pieces)
	grille(pieces)
	salon(pieces)
	reperes()
	marque(scene, "ArbreCroupier", Vector3(13.5, -5.8, -45))
	scene.get_node("ArbreCroupier").scale = Vector3.ONE * 1.95
	noeud(scene, "MainCroupier").set_script(load("res://arenes/casino/main_croupier.gd"))
	scene.set_script(load("res://arenes/casino/casino.gd"))
	var packed := PackedScene.new()
	var resultat := packed.pack(scene)
	if resultat == OK:
		resultat = ResourceSaver.save(packed, DESTINATION)
	scene.free()
	quit(resultat)


func noeud(parent: Node3D, nom: String) -> Node3D:
	var enfant := Node3D.new()
	ajouter(parent, enfant, nom)
	return enfant


func ajouter(parent: Node, enfant: Node, nom: String) -> void:
	enfant.name = nom
	parent.add_child(enfant, true)
	enfant.owner = scene


func mat(teinte: String, rugosite: float, metal: float, emission := 0.0) -> StandardMaterial3D:
	var materiau := StandardMaterial3D.new()
	materiau.albedo_color = Color(teinte)
	materiau.roughness = rugosite
	materiau.metallic = metal
	if emission > 0.0:
		materiau.emission_enabled = true
		materiau.emission = materiau.albedo_color
		materiau.emission_energy_multiplier = emission
	return materiau


func toile(materiau: StandardMaterial3D, texture: Texture2D) -> StandardMaterial3D:
	var resultat := materiau.duplicate() as StandardMaterial3D
	resultat.albedo_texture = texture
	resultat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return resultat


func modele(parent: Node3D, nom: String, mesh: Mesh, position := Vector3.ZERO,
		materiau: Material = null) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	instance.material_override = materiau
	ajouter(parent, instance, nom)
	return instance


func asset(parent: Node3D, nom: String, mesh: ArrayMesh) -> MeshInstance3D:
	var chemin := ASSETS + nom.to_snake_case() + ".res"
	var erreur := ResourceSaver.save(mesh, chemin, ResourceSaver.FLAG_COMPRESS)
	assert(erreur == OK, "Écriture impossible de " + chemin)
	mesh.take_over_path(chemin)
	return modele(parent, nom, mesh)


func boite(parent: Node3D, nom: String, position: Vector3,
		dimensions: Vector3, materiau: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return modele(parent, nom, mesh, position, materiau)


func cylindre(parent: Node3D, nom: String, position: Vector3, bas: float,
		haut: float, hauteur: float, materiau: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bas
	mesh.top_radius = haut
	mesh.height = hauteur
	mesh.radial_segments = 24
	mesh.rings = 0
	return modele(parent, nom, mesh, position, materiau)


func globe(parent: Node3D, position: Vector3, rayon: float, materiau: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = rayon
	mesh.height = rayon * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	modele(parent, "Globe", mesh, position, materiau)


func surface() -> SurfaceTool:
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	return outil


func triangle(outil: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normale := (c - a).cross(b - a).normalized()
	if normale.is_zero_approx():
		return
	for p in [a, b, c]:
		outil.set_normal(normale)
		outil.set_uv(Vector2(p.x + p.y * 0.61, p.z + p.y * 0.91) / 4.0)
		outil.add_vertex(p)


func quad(outil: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	triangle(outil, a, b, c)
	triangle(outil, a, c, d)


func poser_surface(outil: SurfaceTool, mesh: ArrayMesh, materiau: Material) -> void:
	outil.index()
	outil.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, materiau)


func collision(parent: Node3D, nom: String, forme: Shape3D, centre := Vector3.ZERO) -> void:
	var corps := StaticBody3D.new()
	var volume := CollisionShape3D.new()
	var chemin := ASSETS + nom.to_snake_case() + ".res"
	var erreur := ResourceSaver.save(forme, chemin, ResourceSaver.FLAG_COMPRESS)
	assert(erreur == OK, "Écriture impossible de " + chemin)
	forme.take_over_path(chemin)
	volume.shape = forme
	volume.position = centre
	ajouter(parent, corps, nom)
	ajouter(corps, volume, "Volume")


func bord(angle: float, demi_taille: Vector2, origine := Vector2.ZERO) -> Vector2:
	var vecteur := Vector2.from_angle(angle)
	var bas := 0.0
	var haut := 130.0
	for i in 22:
		var milieu := (bas + haut) * 0.5
		var coin := (origine + vecteur * milieu).abs() - (demi_taille - Vector2(13, 13))
		if coin.max(Vector2.ZERO).length() > 13.0:
			haut = milieu
		else:
			bas = milieu
	return origine + vecteur * bas


func anneau_table(taille: Vector2, y: float, pas := 192) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in pas:
		var p := bord(TAU * i / pas, taille)
		points.append(Vector3(p.x, y, p.y))
	return points


func anneau_roulette(rayon: float, y: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in PAS_ROULETTE:
		var angle := TAU * i / PAS_ROULETTE
		points.append(Vector3(cos(angle) * rayon * ECHELLE_ROULETTE, y,
			sin(angle) * rayon * ECHELLE_ROULETTE))
	return points


## Les deux anneaux sont dans le même ordre. En allant du bord vers le centre,
## la face est orientée vers le haut et vers le côté jouable du garde-corps.
func bande(outil: SurfaceTool, exterieur: PackedVector3Array, interieur: PackedVector3Array) -> void:
	for i in exterieur.size():
		var j := (i + 1) % exterieur.size()
		quad(outil, exterieur[i], exterieur[j], interieur[j], interieur[i])


func table(parent: Node3D) -> void:
	var plateau := noeud(parent, "Plateau")
	var contour := PackedVector2Array()
	for p in anneau_table(Vector2(58.65, 34.65), 0.0, 96):
		contour.append(Vector2(p.x, p.z))
	scene.set_meta("audit_contour", contour)
	scene.set_meta("audit_altitudes", Vector2(-1.6, 7.0))
	scene.set_meta("audit_circulation", {
		"traversee": PackedVector2Array([Vector2(-42, 25), Vector2(42, 25)]),
		"couloir": Rect2(-7, -4, 22, 8),
		"rotation": Vector3(34, 0, 10),
	})
	var rayon := float(PROFIL_CUVETTE[0].x) * ECHELLE_ROULETTE
	var rampes: Array[PackedVector3Array] = []
	for sens: float in [1.0, -1.0]:
		rampes.append(PackedVector3Array([
			CENTRE + Vector3(sens * 10 * ECHELLE_ROULETTE, -1.30, 0),
			CENTRE + Vector3(sens * (rayon + 1.5), 0, 0),
		]))
	scene.set_meta("audit_rampes", rampes)
	plateau.set_meta("audit_sondes", PackedVector3Array([
		Vector3(14, 0, 0), Vector3(-56, 0, 0), Vector3(0, 0, 33),
		Vector3(0, 2.14, 34.72), Vector3(58.72, 2.14, 0),
	]))
	var exterieur := PackedVector3Array()
	var interieur := anneau_roulette(PROFIL_CUVETTE[0].x, 0.0)
	for i in PAS_ROULETTE:
		var p := bord(TAU * i / PAS_ROULETTE, Vector2(59, 35), Vector2(CENTRE.x, CENTRE.z))
		exterieur.append(Vector3(p.x, 0, p.y))
		interieur[i] += CENTRE
	var outil := surface()
	bande(outil, exterieur, interieur)
	var mesh := ArrayMesh.new()
	poser_surface(outil, mesh, toile(feutre, load(ASSETS + "fibres.tres")))
	asset(plateau, "Feutre", mesh)
	collision(plateau, "Sol", mesh.create_trimesh_shape())

	var profil := profil_bord()
	outil = surface()
	for j in profil.size() - 1:
		var a: Vector2 = profil[j]
		var b: Vector2 = profil[j + 1]
		bande(outil, anneau_table(Vector2(59, 35) - Vector2.ONE * b.x, b.y),
			anneau_table(Vector2(59, 35) - Vector2.ONE * a.x, a.y))
	mesh = ArrayMesh.new()
	poser_surface(outil, mesh, cuir)
	asset(plateau, "Boudin", mesh)
	collision(plateau, "GardeCorps", mesh.create_trimesh_shape())
	finition_table(plateau, profil)


func profil_bord() -> PackedVector2Array:
	var points := PackedVector2Array([PROFIL_BORD.front()])
	for i in range(1, PROFIL_BORD.size() - 1):
		var centre: Vector2 = PROFIL_BORD[i]
		var debut := centre.lerp(PROFIL_BORD[i - 1], 0.22)
		var fin := centre.lerp(PROFIL_BORD[i + 1], 0.22)
		for j in 4:
			var t := j / 3.0
			points.append(debut.lerp(centre, t).lerp(centre.lerp(fin, t), t))
	points.append(PROFIL_BORD.back())
	return points


func finition_table(parent: Node3D, profil: PackedVector2Array) -> void:
	var finitions := noeud(parent, "Finitions")
	finitions.set_meta("audit_exception", "Placage et filets du garde-corps hors du feutre.")
	var mesh := ArrayMesh.new()
	var outil := surface()
	bande(outil, anneau_table(Vector2(59.3, 35.3), -5.7), anneau_table(Vector2(59.6, 35.6), 0.0))
	poser_surface(outil, mesh, noyer)
	outil = surface()
	for y in [-5.5, -4.95, -0.62, -0.27]:
		bande(outil, anneau_table(Vector2(59.9, 35.9), y),
			anneau_table(Vector2(59.96, 35.96), y + 0.12))
	for i in 28:
		var angle := TAU * (i + 0.5) / 28.0
		var centre := bord(angle, Vector2(59, 35))
		var largeur := 0.27 / centre.length()
		for j in profil.size() - 1:
			var a := profil[j]
			var b := profil[j + 1]
			var normale := Vector2(a.y - b.y, b.x - a.x).normalized() * 0.022
			a -= normale
			b -= normale
			var a1 := bord(angle - largeur, Vector2(59, 35) - Vector2.ONE * a.x)
			var a2 := bord(angle + largeur, Vector2(59, 35) - Vector2.ONE * a.x)
			var b1 := bord(angle - largeur, Vector2(59, 35) - Vector2.ONE * b.x)
			var b2 := bord(angle + largeur, Vector2(59, 35) - Vector2.ONE * b.x)
			quad(outil, Vector3(b1.x, b.y, b1.y), Vector3(b2.x, b.y, b2.y),
				Vector3(a2.x, a.y, a2.y), Vector3(a1.x, a.y, a1.y))
	poser_surface(outil, mesh, or_poli)
	asset(finitions, "Boiserie", mesh)
	for signe in [-1, 1]:
		for x in [-42, -28, -14, 0, 14, 28, 42]:
			var z: float = signe * 35.0
			boite(finitions, "Pied", Vector3(x, -3.1, z), Vector3(1.55, 4.4, 1.7), bois)
			boite(finitions, "Sabot", Vector3(x, -4.86, z), Vector3(1.95, 0.42, 1.95), or_poli)


func roulette(parent: Node3D) -> void:
	var roue := noeud(parent, "Roulette")
	roue.position = CENTRE
	roue.set_meta("audit_sondes", PackedVector3Array([
		Vector3(17.68 * ECHELLE_ROULETTE, 0.17, 0), Vector3(15 * ECHELLE_ROULETTE, -0.44, 0),
		Vector3(-10 * ECHELLE_ROULETTE, -1.30, 0), Vector3(0, 3.35, 0),
	]))
	var mesh := ArrayMesh.new()
	var outils := [surface(), surface(), surface(), surface()]
	var materiaux := [or_poli, bois, bois_clair, noir]
	for j in PROFIL_CUVETTE.size() - 1:
		var a: Vector2 = PROFIL_CUVETTE[j]
		var b: Vector2 = PROFIL_CUVETTE[j + 1]
		var exterieur := anneau_roulette(a.x, a.y)
		var interieur := anneau_roulette(b.x, b.y)
		if j == 4 or j == 5:
			# Douelles aux nuances alternées, sur le même profil physique.
			for i in PAS_ROULETTE:
				var k := (i + 1) % PAS_ROULETTE
				var outil: SurfaceTool = outils[2 if int(i / 4.0) % 3 == 0 else 1]
				quad(outil, exterieur[i], exterieur[k], interieur[k], interieur[i])
		else:
			var indice := 0 if j in [0, 1, 6] else (3 if j == 7 else 1)
			bande(outils[indice], exterieur, interieur)
	for i in outils.size():
		poser_surface(outils[i], mesh, materiaux[i])
	asset(roue, "Cuvette", mesh)
	collision(roue, "SurfaceDeRoulement", mesh.create_trimesh_shape())
	rotor(roue)
	fuseau(roue)


func rotor(roue: Node3D) -> void:
	var mobile := noeud(roue, "Rotor")
	mobile.set_meta("fusion_exclue", true)
	mobile.set_meta("audit_exception", "Impression animée au ras du disque physique fixe.")
	var mesh := ArrayMesh.new()
	var outils := [surface(), surface(), surface(), surface()]
	var materiaux := [or_poli, rouge, noir, vert]
	var grand := anneau_roulette(10.73, -1.245)
	var cases := anneau_roulette(10.45, -1.245)
	var bord_interieur := anneau_roulette(5.85, -1.245)
	var petit := anneau_roulette(5.61, -1.245)
	bande(outils[0], grand, cases)
	bande(outils[0], bord_interieur, petit)
	for i in PAS_ROULETTE:
		var j := (i + 1) % PAS_ROULETTE
		var numero: int = ORDRE[int(i / 4.0)]
		var indice := 3 if numero == 0 else (1 if numero in ROUGES else 2)
		var a := cases[i]
		var b := bord_interieur[i]
		if i % 4 == 0:
			a = a.lerp(cases[j], 0.075)
			b = b.lerp(bord_interieur[j], 0.12)
			quad(outils[0], cases[i], a, b, bord_interieur[i])
		quad(outils[indice], a, cases[j], bord_interieur[j], b)
	for i in outils.size():
		poser_surface(outils[i], mesh, materiaux[i])
	asset(mobile, "Poches", mesh)
	for i in ORDRE.size():
		var angle := TAU * (i + 0.5) / ORDRE.size()
		var rayon := 9.15 * ECHELLE_ROULETTE
		var p := Vector3(cos(angle) * rayon, -1.181, sin(angle) * rayon)
		var chiffre := texte(mobile, "Numero", str(ORDRE[i]), p, 0.013)
		chiffre.rotation = Vector3(-PI / 2.0, 0, angle - PI / 2.0)


func fuseau(roue: Node3D) -> void:
	var outil := surface()
	# Silhouette de la pièce physique. Aucun appendice ne balaie la piste.
	var profil := [Vector2(2.85, -1.30), Vector2(2.85, -0.98), Vector2(2.44, -0.73),
		Vector2(2.29, -0.39), Vector2(1.57, -0.13), Vector2(1.31, 0.22),
		Vector2(0.98, 1.13), Vector2(1.23, 1.44), Vector2(1.23, 1.63),
		Vector2(0.72, 1.77), Vector2(0.84, 1.99), Vector2(0.97, 2.32),
		Vector2(0.95, 2.62), Vector2(0.71, 3.02), Vector2(0.37, 3.27), Vector2(0, 3.35)]
	for j in profil.size() - 1:
		var a: Vector2 = profil[j]
		var b: Vector2 = profil[j + 1]
		bande(outil, anneau_roulette(a.x, a.y), anneau_roulette(b.x, b.y))
	var mesh := ArrayMesh.new()
	poser_surface(outil, mesh, or_poli)
	asset(roue, "Fuseau", mesh)
	collision(roue, "ObstacleCentral", mesh.create_trimesh_shape())


func texte(parent: Node3D, nom: String, libelle: String,
		position: Vector3, taille: float) -> Label3D:
	var label := Label3D.new()
	label.text = libelle
	label.modulate = Color("fff0ba")
	label.outline_modulate = Color("38221d")
	label.outline_size = 3
	label.font_size = 80
	label.pixel_size = taille
	label.position = position
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ajouter(parent, label, nom)
	return label


func rectangle(outil: SurfaceTool, x1: float, x2: float, z1: float, z2: float, y: float) -> void:
	quad(outil, Vector3(x1, y, z1), Vector3(x2, y, z1), Vector3(x2, y, z2), Vector3(x1, y, z2))


func grille(parent: Node3D) -> void:
	var tapis := noeud(parent, "GrilleDesMises")
	tapis.set_meta("audit_exception", "Impression au ras du feutre ; même plan de roulement.")
	var cases := noeud(scene, "CasesJetons")
	var bordure := surface()
	var fond := surface()
	var cases_colorees := [surface(), surface()]
	var mesh := ArrayMesh.new()
	var gauche := 12.0
	var droite := 52.0
	var pas := (droite - gauche) / 12.0
	var profondeur_case := 11.0
	var demi_case := profondeur_case * 0.5
	var demi_grille := 3 * demi_case
	var demi_tapis := demi_grille + 4.0
	var y := 0.065
	rectangle(bordure, gauche - 0.30, gauche, -demi_tapis, demi_tapis, y)
	rectangle(bordure, droite, droite + 0.30, -demi_tapis, demi_tapis, y)
	for signe in [-1, 1]:
		var min_z := -demi_tapis if signe < 0 else demi_tapis - 0.28
		rectangle(bordure, gauche, droite, min_z, min_z + 0.28, y)
		min_z = -demi_tapis + 0.28 if signe < 0 else demi_grille
		rectangle(fond, gauche, droite, min_z, min_z + 3.72, y)
	for ligne in 3:
		for colonne in 12:
			var numero := ligne * 12 + colonne + 1
			var x := gauche + (colonne + 0.5) * pas
			var z := (ligne - 1) * profondeur_case
			var a := x - pas * 0.5
			var b := x + pas * 0.5
			var haut := z - demi_case
			var bas := z + demi_case
			rectangle(bordure, a, b, haut, haut + 0.055, y)
			rectangle(bordure, a, b, bas - 0.055, bas, y)
			rectangle(bordure, a, a + 0.055, haut + 0.055, bas - 0.055, y)
			rectangle(bordure, b - 0.055, b, haut + 0.055, bas - 0.055, y)
			rectangle(cases_colorees[0 if numero in ROUGES else 1],
				a + 0.055, b - 0.055, haut + 0.055, bas - 0.055, y)
			marque(cases, "Case%02d" % numero, Vector3(x, 0, z))
			var label := texte(tapis, "Numero", str(numero), Vector3(x, 0.134, z + 2.2), 0.023)
			label.rotation.x = -PI / 2.0
	poser_surface(bordure, mesh, ivoire)
	poser_surface(fond, mesh, feutre)
	poser_surface(cases_colorees[0], mesh, rouge)
	poser_surface(cases_colorees[1], mesh, noir)
	asset(tapis, "Mises", mesh)
	for signe in [-1, 1]:
		var label := texte(tapis, "Inscription", "◆    R O U L E T T E    ◆",
			Vector3((gauche + droite) * 0.5, 0.134, signe * (demi_grille + 1.9)), 0.019)
		label.rotation.x = -PI / 2.0
		label.rotation.y = PI if signe == -1 else 0.0


func salon(parent: Node3D) -> void:
	var decor := noeud(parent, "Salon")
	decor.set_meta("audit_exception", "Salle en contrebas, entièrement hors du garde-corps.")
	boite(decor, "Moquette", Vector3(0, -6.0, 0), Vector3(173, 0.4, 119), moquette)
	var filets := surface()
	for z in range(-54, 55, 6):
		for x in range(-81, 82, 6):
			if abs(x) < 56 and abs(z) < 34:
				continue
			var centre := Vector3(x, -5.79, z)
			for i in 4:
				var a := Vector3(cos(i * PI / 2.0), 0, sin(i * PI / 2.0))
				var b := Vector3(-a.z, 0, a.x)
				quad(filets, centre + a * 2.5, centre + b * 2.5,
					centre + b * 2.30, centre + a * 2.30)
	var mesh := ArrayMesh.new()
	poser_surface(filets, mesh, bronze)
	asset(decor, "MotifMoquette", mesh)
	for direction in 4:
		var mur := noeud(decor, "Mur")
		var lateral := direction % 2 == 1
		mur.rotation.y = direction * PI / 2.0
		var largeur := 118.0 if lateral else 171.0
		var profondeur := 85.0 if lateral else 58.0
		boite(mur, "Fond", Vector3(0, 9.0, -profondeur), Vector3(largeur, 30, 1.5), murs)
		for y in [-4.6, -2.7, 9.1, 21.3]:
			boite(mur, "Corniche", Vector3(0, y, -profondeur + 1.0),
				Vector3(largeur, 0.30, 0.8), or_poli)
		var panneaux := 5 if lateral else 7
		var entre_axe := (largeur - 2) / panneaux
		for i in panneaux:
			var x := (i + 0.5 - panneaux * 0.5) * entre_axe
			var z := -profondeur + 1.65
			var pilier := x - entre_axe * 0.5 + 0.8
			boite(mur, "Pilastre", Vector3(pilier, 7.3, z),
				Vector3(1.35, 26.0, 1.5), noyer)
			for dx in [-0.46, 0.46]:
				boite(mur, "Filet", Vector3(pilier + dx, 7.0, z + 0.80),
					Vector3(0.11, 24.9, 0.16), or_poli)
			for y in [-3.6, 8.6, 20.25]:
				boite(mur, "Chapiteau", Vector3(pilier, y, z + 0.20),
					Vector3(2.0, 0.51, 2.1), or_poli)
			globe(mur, Vector3(pilier, 6.7, z + 1.22), 0.58, lumiere)
			cylindre(mur, "Applique", Vector3(pilier, 5.86, z + 1.22),
				0.19, 0.54, 0.52, or_poli)
			if i == floori(panneaux / 2.0):
				enseigne(mur, Vector3(x, 12.0, z + 0.32))
			else:
				rideau(mur, Vector3(x, 0, z), entre_axe * 0.82)
	for x in [-48, 0, 48]:
		for z in [-44, 44]:
			lustre(decor, Vector3(x, 15.9, z))
	for x in [-70, 70]:
		for z in [-28, 0, 28]:
			guéridon(decor, Vector3(x, -5.8, z))
	fusionner_decor(decor)


func enseigne(parent: Node3D, centre: Vector3) -> void:
	boite(parent, "Cadre", centre, Vector3(16, 8.2, 0.38), or_poli)
	boite(parent, "Cartouche", centre + Vector3(0, 0, 0.25), Vector3(15.6, 7.8, 0.24), noyer)
	texte(parent, "Casino", "C A S I N O", centre + Vector3(0, 0.65, 0.40), 0.032)
	texte(parent, "Frise", "◆   ♠   ◆", centre + Vector3(0, -1.95, 0.40), 0.023)


func rideau(parent: Node3D, centre: Vector3, largeur: float) -> void:
	var outil := surface()
	for i in 36:
		var a := float(i) / 36
		var b := float(i + 1) / 36
		for cote in [-1, 1]:
			var p := pli(a, cote, largeur)
			var q := pli(b, cote, largeur)
			quad(outil, centre + p[0], centre + q[0], centre + q[1], centre + p[1])
			quad(outil, centre + p[1], centre + q[1], centre + q[2], centre + p[2])
	var mesh := ArrayMesh.new()
	var tissu := velours.duplicate() as StandardMaterial3D
	tissu.cull_mode = BaseMaterial3D.CULL_DISABLED
	poser_surface(outil, mesh, tissu)
	modele(parent, "Rideau", mesh)
	boite(parent, "Tringle", centre + Vector3(0, 20.1, 0.25), Vector3(largeur + 0.9, 0.35, 0.68), or_poli)
	for cote in [-1, 1]:
		var attache := centre + Vector3(cote * largeur * 0.36, 7.75, 0.65)
		boite(parent, "Embrasse", attache, Vector3(largeur * 0.27, 0.26, 0.22), or_poli)


func pli(u: float, cote: int, largeur: float) -> PackedVector3Array:
	var onde := 0.24 * cos(u * TAU * 4.0) + 0.42
	var x := (0.50 - 0.45 * u) * largeur * cote
	return PackedVector3Array([Vector3(x, 20, onde),
		Vector3(cote * (0.50 - 0.26 * u) * largeur, 7.75, onde + 0.22),
		Vector3(cote * (0.51 - 0.34 * u) * largeur, -3.2, onde)])


func lustre(parent: Node3D, p: Vector3) -> void:
	cylindre(parent, "Suspension", p + Vector3.UP * 5.0, 0.13, 0.13, 8.5, or_poli)
	cylindre(parent, "Couronne", p, 3.17, 3.35, 0.28, or_poli)
	cylindre(parent, "Couronne", p - Vector3.UP * 0.79, 2.1, 2.3, 0.22, or_poli)
	cylindre(parent, "Pointe", p - Vector3.UP * 1.31, 0.48, 1.64, 0.83, or_poli)
	globe(parent, p - Vector3.UP * 1.90, 0.55, lumiere)
	for i in 14:
		var v := Vector3(cos(TAU * i / 14), 0, sin(TAU * i / 14))
		globe(parent, p + v * 3.15 + Vector3.UP * 0.38, 0.33, lumiere)
		globe(parent, p + v * 2.09 - Vector3.UP * 0.49, 0.28, lumiere)


func guéridon(parent: Node3D, p: Vector3) -> void:
	cylindre(parent, "PiedGuéridon", p + Vector3.UP * 0.48, 1.30, 0.36, 0.96, or_poli)
	cylindre(parent, "FûtGuéridon", p + Vector3.UP * 1.36, 0.36, 0.36, 1.75, noyer)
	cylindre(parent, "BordGuéridon", p + Vector3.UP * 2.25, 2.28, 2.31, 0.26, or_poli)
	cylindre(parent, "DessusGuéridon", p + Vector3.UP * 2.40, 2.20, 2.20, 0.13, cuir)
	globe(parent, p + Vector3.UP * 2.81, 0.31, lumiere)
	for i in 3:
		var angle := TAU * i / 3.0
		var v := Vector3(cos(angle), 0, sin(angle))
		var assise := p + v * 3.05 + Vector3.UP * 0.95
		cylindre(parent, "Tabouret", assise, 0.57, 0.57, 1.88, noyer)
		cylindre(parent, "Coussin", assise + Vector3.UP, 0.78, 0.78, 0.32, velours)


func fusionner_decor(decor: Node3D) -> void:
	# Une surface par matériau à la livraison, sans fusion au démarrage du jeu.
	var surfaces := {}
	for instance: MeshInstance3D in decor.find_children("*", "MeshInstance3D"):
		if instance.mesh.resource_path.begins_with(ASSETS):
			continue
		for i in instance.mesh.get_surface_count():
			var materiau := instance.get_active_material(i)
			if not surfaces.has(materiau):
				surfaces[materiau] = surface()
			surfaces[materiau].append_from(instance.mesh, i, instance.global_transform)
		instance.free()
	var mesh := ArrayMesh.new()
	for materiau in surfaces:
		poser_surface(surfaces[materiau], mesh, materiau)
	asset(decor, "Mobilier", mesh)


func marque(parent: Node3D, nom: String, position: Vector3, groupe := "") -> void:
	var marker := Marker3D.new()
	marker.position = position
	if groupe != "":
		marker.add_to_group(groupe, true)
	ajouter(parent, marker, nom)
	if groupe == "points_reapparition":
		marker.look_at_from_position(position, Vector3(2, position.y, 0))


func reperes() -> void:
	var sources := noeud(scene, "SourcesJetons")
	for rang in 2:
		for i in 8:
			marque(sources, "Pile%02d" % (rang * 8 + i + 1),
				Vector3(-8.05 + i * 2.3, 0, -12.0 if rang == 0 else 12.0))
	var departs := [Vector2(-49, -19), Vector2(-49, 19), Vector2(-23, -25), Vector2(-23, 25),
		Vector2(9, -25), Vector2(9, 25), Vector2(49, -19), Vector2(49, 19)]
	for i in departs.size():
		marque(scene, "Depart%d" % (i + 1), Vector3(departs[i].x, 0.045, departs[i].y),
			"points_reapparition")
	var cubes := [Vector2(-50, 15), Vector2(-10, -22), Vector2(-10, 22),
		Vector2(31, -24), Vector2(31, 24), Vector2(55, 0)]
	for i in cubes.size():
		marque(scene, "Cube%d" % (i + 1), Vector3(cubes[i].x, 0.58, cubes[i].y), "points_cubes")
	var arbres := [Vector2(-37, -26), Vector2(-37, 26), Vector2(46, -26), Vector2(46, 26)]
	for i in arbres.size():
		marque(scene, "Arbre%d" % (i + 1), Vector3(arbres[i].x, 0.03, arbres[i].y),
			"emplacements_venerarbre")


func eclairage() -> void:
	var environnement := Environment.new()
	environnement.background_mode = Environment.BG_COLOR
	environnement.background_color = Color("271a2a")
	environnement.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environnement.ambient_light_color = Color("fff0df")
	environnement.ambient_light_energy = 0.46
	environnement.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var ambiance := WorldEnvironment.new()
	ambiance.environment = environnement
	ajouter(scene, ambiance, "Ambiance")
	var projecteur := DirectionalLight3D.new()
	projecteur.rotation_degrees = Vector3(-60, -26, 0)
	projecteur.light_color = Color("ffe4c5")
	projecteur.light_energy = 0.73
	projecteur.shadow_enabled = true
	projecteur.directional_shadow_max_distance = 120.0
	ajouter(scene, projecteur, "Projecteur")
	for x in [-44, 44]:
		for z in [-42, 42]:
			var lampe := OmniLight3D.new()
			lampe.position = Vector3(x, 11, z)
			lampe.light_color = Color("ffa657")
			lampe.light_energy = 1.5
			lampe.omni_range = 38.0
			ajouter(scene, lampe, "RefletDesLustres")
