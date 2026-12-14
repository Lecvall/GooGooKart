@tool
extends Node3D
## Décor paramétré sur la Curve3D de la scène, dans le sens du tour.
## Le ruban et les dalles suivent les mêmes profils, y compris au croisement.

const EPAISSEUR := 0.65
const DEMI_CHAUSSEE := 6.4
const S3 := Vector2i(4, 7)
const PASSERELLE := Vector2i(7, 9)
const S2 := Vector2i(9, 12)
const AMPHI := Vector2i(22, 24)
const BU := Vector2i(26, 28)
const PALETTE := {
	"asphalte": "#414b58", "interieur": "#798994", "parking": "#495160",
	"ardoise": "#354458", "sable": "#c6b28b", "pave": "#969a98", "laiton": "#dda34c",
	"pin": "#26594c", "tilleul": "#8fba55", "orange": "#ff6029", "azur": "#168fa4",
	"acier": "#476475", "cerise": "#b0333e", "craie": "#efe9db", "nuit": "#17314a",
	"herbe": "#849959", "beton": "#d4ccbb", "creme": "#eee0bf",
	"pierre": "#999a89", "cadre": "#25333b", "sombre": "#17252f",
	"vitrage": "#43798a", "reflet": "#82aab0", "verre": "#82c5d5", "brique": "#9e5e47",
	"brique_claire": "#c48259", "olive": "#50583c", "olive_clair": "#8f9664",
	"jaune": "#f8bd54", "blanc": "#fff0cb", "rouge": "#cc503b",
	"signal": "#ee7e3c", "bleu": "#43858e", "vert": "#7f925a",
	"feuillage": "#546746", "feuillage_clair": "#779561", "tronc": "#5e5546",
	"livre_rouge": "#b0574b", "livre_bleu": "#5f9d9b", "livre_or": "#ce9c56",
	"bois": "#715344", "lumiere": "#ffe5aa",
}

@onready var piste := get_parent() as Path3D

var campus: Node3D
var solides: StaticBody3D
var longueur: float
var stations := PackedFloat32Array()
var materiaux: Dictionary
var boites: Dictionary
var volumes: Dictionary
var granulat: ImageTexture


func _ready() -> void:
	piste.connect("reperes_generes", construire)


func construire() -> void:
	if campus:
		campus.free()
	var courbe := piste.curve
	if courbe == null or courbe.point_count <= 39:
		return
	longueur = courbe.get_baked_length()
	stations.clear()
	# La projection est 3D : les deux points superposés du plan ont des abscisses propres.
	for i in courbe.point_count:
		stations.append(courbe.get_closest_offset(courbe.get_point_position(i)))
	materiaux.clear()
	boites.clear()
	volumes.clear()
	campus = Node3D.new()
	campus.name = "CampusConstruit"
	add_child(campus)
	solides = StaticBody3D.new()
	solides.name = "ObstaclesEtBatiments"
	solides.collision_mask = 0
	campus.add_child(solides)

	var pelouse := StaticBody3D.new()
	pelouse.name = "Pelouse"
	pelouse.collision_mask = 0
	pelouse.add_to_group("hors_piste")
	campus.add_child(pelouse)
	var terrain := Transform3D(Basis.IDENTITY, Vector3(-65, -0.58, -35))
	var emprise := Vector3(455, 1, 415)
	boite(terrain, emprise, "herbe")
	collision_boite(pelouse, terrain, emprise)
	# Les traits des repères Course seraient en concurrence avec la peinture du ruban.
	for porte in piste.get("portes"):
		porte.get_child(0).hide()
	grain()
	chaussee()
	porche_depart()
	couloir(S3, "SCIENCES 3", "beton", "vitrage", 8.6)
	couloir(PASSERELLE, "PASSERELLE", "cadre", "verre", 7.6)
	couloir(S2, "SCIENCES 2", "beton", "vitrage", 8.6)
	couloir(AMPHI, "AMPHI · S3", "beton", "brique", 10.1)
	couloir(BU, "BIBLIOTHÈQUE UNIVERSITAIRE", "brique", "brique_claire", 9.7)
	amenager_interieurs()
	batiments_exterieurs()
	parc_et_parkings()
	baliser()
	paysage()
	hall_s3()
	parvis_bu()
	blocus()
	afficher_elements()


func matiere(teinte: String) -> StandardMaterial3D:
	if not materiaux.has(teinte):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(PALETTE[teinte])
		m.roughness = 0.9
		if teinte == "lumiere":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		elif teinte == "verre":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color.a = 0.3
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		materiaux[teinte] = m
	return materiaux[teinte]


func boite(pose: Transform3D, taille: Vector3, teinte: String, solide := false) -> void:
	if not boites.has(teinte):
		boites[teinte] = [] as Array[Transform3D]
	boites[teinte].append(pose.scaled_local(taille))
	if solide:
		collision_boite(solides, pose, taille)


func collision_boite(corps: StaticBody3D, pose: Transform3D, taille: Vector3) -> void:
	var forme := BoxShape3D.new()
	forme.size = taille
	var collision := CollisionShape3D.new()
	collision.shape = forme
	collision.transform = pose
	corps.add_child(collision)


func volume(type: String, pose: Transform3D, taille: Vector3, teinte: String) -> void:
	var cle := Vector2i(["cylindre", "roue", "houppier"].find(type), PALETTE.keys().find(teinte))
	if not volumes.has(cle):
		volumes[cle] = [] as Array[Transform3D]
	volumes[cle].append(pose.scaled_local(taille))


# Un lot par maille et par forme, les couleurs passent par les instances.
# Les objets spéciaux (verre, éclairage, terrain) gardent leur matériau.
func afficher_elements() -> void:
	var cube := BoxMesh.new()
	var lots := {}
	for teinte: String in boites:
		if teinte.begins_with("livre_") or teinte in ["lumiere", "verre", "herbe"]:
			lot(cube, boites[teinte], matiere(teinte))
		else:
			regrouper(lots, 0, teinte, boites[teinte])
	var cylindre := CylinderMesh.new()
	cylindre.radial_segments = 8
	cylindre.top_radius = 0.5
	cylindre.bottom_radius = 0.5
	cylindre.height = 1.0
	var roue := TorusMesh.new()
	roue.inner_radius = 0.39
	roue.outer_radius = 0.5
	roue.rings = 12
	roue.ring_segments = 6
	var houppier := SphereMesh.new()
	houppier.height = 1.0
	houppier.radial_segments = 7
	houppier.rings = 4
	var meshes: Array[Mesh] = [cube, cylindre, roue, houppier]
	for cle: Vector2i in volumes:
		regrouper(lots, cle.x + 1, PALETTE.keys()[cle.y], volumes[cle])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.81
	for cle: Vector3i in lots:
		lot(meshes[cle.y], lots[cle][0], mat, lots[cle][1])


func regrouper(lots: Dictionary, type: int, teinte: String, poses: Array) -> void:
	for pose: Transform3D in poses:
		var cle := Vector3i(roundi(pose.origin.x / 62), type, roundi(pose.origin.z / 62))
		if not lots.has(cle):
			lots[cle] = [[], []]
		lots[cle][0].append(pose)
		lots[cle][1].append(Color(PALETTE[teinte]))


func lot(mesh: Mesh, poses: Array, mat: Material, couleurs: Array = []) -> void:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = not couleurs.is_empty()
	instances.mesh = mesh
	instances.instance_count = poses.size()
	for i in poses.size():
		instances.set_instance_transform(i, poses[i])
		if instances.use_colors:
			instances.set_instance_color(i, couleurs[i])
	var visuel := MultiMeshInstance3D.new()
	visuel.multimesh = instances
	visuel.material_override = mat
	if instances.use_colors:
		visuel.visibility_range_end = 178
	else:
		visuel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mat.albedo_texture == null:
			visuel.visibility_range_end = 122
	campus.add_child(visuel)


func plaque(pose: Transform3D, message: String, taille: float, couleur := Color("#fff0cb")) -> void:
	var texte := Label3D.new()
	texte.text = message
	texte.font_size = 100
	texte.pixel_size = taille / texte.font_size
	texte.outline_size = 0
	texte.visibility_range_end = 98
	texte.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	texte.modulate = couleur
	texte.transform = pose
	campus.add_child(texte)


func repere(d: float) -> Transform3D:
	return piste.call("repere", d)


func local(pose: Transform3D, x: float, y: float, z: float = 0.0) -> Transform3D:
	return pose.translated_local(Vector3(x, y, z))


func dans_section(d: float, section: Vector2i) -> bool:
	return d >= stations[section.x] and d < stations[section.y]


func grain() -> void:
	# Texture répétable de granulat fin avec mipmaps pour la vue rasante.
	var bruit := RandomNumberGenerator.new()
	bruit.seed = 221
	var image := Image.create_empty(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var v := bruit.randf_range(0.83, 1.0)
			image.set_pixel(x, y, Color(v, v, v))
	image.generate_mipmaps()
	granulat = ImageTexture.create_from_image(image)
	var gazon := matiere("herbe")
	gazon.albedo_texture = granulat
	gazon.uv1_scale = Vector3(66, 66, 1)


func ruban(texture := false) -> SurfaceTool:
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sol := StandardMaterial3D.new()
	sol.vertex_color_use_as_albedo = true
	sol.roughness = 0.96
	if texture:
		sol.albedo_texture = granulat
		sol.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	outil.set_material(sol)
	return outil


func largeur_pavee(d: float) -> float:
	if dans_section(d, PASSERELLE):
		return 7.55
	if dans_section(d, AMPHI) or dans_section(d, BU):
		return 9.9
	return 7.02 + 1.13 * smoothstep(3, 10, absf(d - stations[16]))


func chaussee() -> void:
	var corps := StaticBody3D.new()
	corps.name = "ChausseeEtPasserelle"
	corps.collision_mask = 0
	campus.add_child(corps)
	var surface := ruban(true)
	var peint := ruban()
	var abords := ruban(true)
	var nombre := ceili(longueur / 0.54)
	var precedent := repere(0)
	var debut_dalle := precedent
	var largeur_dalle := 0.0
	for i in range(1, nombre + 1):
		var d := longueur * i / nombre
		var suivant := repere(d)
		var bord := largeur_pavee(d)
		# Porter aussi la bande entre les pavés et le pied des vitrages.
		var appui := bord
		var debut := d - longueur / nombre
		if (d >= stations[S3.x] and debut <= stations[S3.y]
				or d >= stations[S2.x] and debut <= stations[S2.y]):
			appui = 8.6
		# Regrouper jusqu'à six profils plats dans une boîte. Garder la
		# résolution du ruban dans les pentes et les virages serrés.
		if precedent.origin.y != suivant.origin.y:
			if largeur_dalle > 0:
				dalle(corps, debut_dalle, precedent, largeur_dalle)
			dalle(corps, precedent, suivant, appui)
			debut_dalle = suivant
			largeur_dalle = 0
		else:
			largeur_dalle = maxf(largeur_dalle, appui)
			if i % 6 == 0 or i == nombre or debut_dalle.basis.z.dot(suivant.basis.z) < 0.995:
				dalle(corps, debut_dalle, suivant, largeur_dalle)
				debut_dalle = suivant
				largeur_dalle = 0
		var interieur := dans_section(d, S3) or dans_section(d, S2) or dans_section(d, PASSERELLE) or dans_section(d, AMPHI) or dans_section(d, BU)
		var parking := d > stations[30] and d < stations[37]
		var teinte := Color(PALETTE.parking if parking else PALETTE.asphalte)
		if interieur:
			teinte = Color("#a07659" if dans_section(d, BU) else PALETTE.interieur)
			if dans_section(d, PASSERELLE):
				teinte = Color("#598590")
		# Même découpe pour le support et les marquages sur les rampes en courbe.
		for cote: float in [-1.0, 1.0]:
			# Décaler la couture longitudinale du centre évite les rayons tangents
			# à une arête commune sur toute la ligne droite.
			bande(surface, precedent, suivant, -0.62, cote * 5.85, 0, teinte)
			bande(surface, precedent, suivant, cote * 5.85, cote * DEMI_CHAUSSEE, 0, teinte.darkened(0.24))
			bande(peint, precedent, suivant, cote * 5.76, cote * 5.94, 0.014,
				Color(PALETTE.jaune if interieur or parking else PALETTE.blanc))
			var courbe := precedent.basis.z.cross(suivant.basis.z).y * cote
			if courbe < -0.009 or parking or interieur:
				var couleur := "orange" if i % 6 < 3 else "blanc"
				if interieur:
					couleur = "lumiere" if i % 8 < 2 else "acier"
				bande(peint, precedent, suivant, cote * 5.99, cote * 6.39, 0.016, Color(PALETTE[couleur]))
			bande(abords, precedent, suivant, cote * 6.4, cote * bord, -0.012, Color(PALETTE.pave if i % 4 else PALETTE.pierre))
			bande(abords, precedent, suivant, cote * 6.41, cote * 6.67, 0.004, Color(PALETTE.beton))
			if not interieur and i % 4 == 0:
				bande(abords, precedent, suivant, cote * (bord - 0.29), cote * (bord - 0.03), 0, Color(PALETTE.beton))
		if interieur and i % 6 == 0:
			bande(peint, precedent, suivant, -5.7, 5.7, 0.008, teinte.darkened(0.12))
		elif not interieur and i % 14 < 6 and d > 2 and d < longueur - 2:
			bande(peint, precedent, suivant, -0.085, 0.085, 0.016, Color(PALETTE.jaune if parking else PALETTE.blanc))
		precedent = suivant
	var mesh := surface.commit()
	for ruban: Mesh in [mesh, peint.commit(), abords.commit()]:
		var visuel := MeshInstance3D.new()
		visuel.mesh = ruban
		corps.add_child(visuel)


func dalle(corps: StaticBody3D, a: Transform3D, b: Transform3D, largeur: float) -> void:
	if a.origin.y == b.origin.y:
		# Couvrir la plus longue des deux rives, même à l'extérieur des virages.
		var pose := entre(a.origin, b.origin)
		var biais := maxf(absf(pose.basis.z.dot(a.basis.x)), absf(pose.basis.z.dot(b.basis.x)))
		var profondeur := a.origin.distance_to(b.origin) + 2 * largeur * biais + 0.1
		collision_boite(corps, local(pose, 0, -EPAISSEUR / 2), Vector3(2 * largeur + 0.24, EPAISSEUR, profondeur))
		return
	# Une rampe qui tourne n'est pas plane. Limiter la torsion de chaque
	# convexe et prolonger ses rives selon leur pente pour recouvrir les joints.
	const BANDES := 4
	for i in BANDES:
		var points := PackedVector3Array()
		for j in [i, i + 1]:
			var x := lerpf(-largeur, largeur, float(j) / BANDES)
			x += -0.025 if j == i else 0.025
			var debut := a * Vector3(x, 0, 0)
			var fin := b * Vector3(x, 0, 0)
			var marge := (fin - debut) * 0.1
			for sommet: Vector3 in [debut - marge, fin + marge]:
				points.append(sommet - a.origin)
				points.append(sommet - a.origin - Vector3.UP * EPAISSEUR)
		var forme := ConvexPolygonShape3D.new()
		forme.margin = 0.001
		forme.points = points
		var collision := CollisionShape3D.new()
		collision.position = a.origin
		collision.shape = forme
		corps.add_child(collision)


func bande(surface: SurfaceTool, a: Transform3D, b: Transform3D, gauche: float, droite: float,
		haut: float, teinte: Color) -> void:
	var g := minf(gauche, droite)
	var d := maxf(gauche, droite)
	var ag := a * Vector3(g, haut, 0)
	var ad := a * Vector3(d, haut, 0)
	var bg := b * Vector3(g, haut, 0)
	var bd := b * Vector3(d, haut, 0)
	var normale := (a.basis.y + b.basis.y).normalized()
	surface.set_normal(normale)
	surface.set_color(teinte)
	for sommet: Vector3 in [ag, bg, ad, ad, bg, bd]:
		surface.set_uv(Vector2(sommet.x, sommet.z) / 4.0)
		surface.add_vertex(sommet)


func porche_depart() -> void:
	var pose := repere(0)
	for cote: float in [-1.0, 1.0]:
		boite(local(pose, cote * 7.7, 3.05), Vector3(0.85, 6.1, 1.5), "cadre", true)
		boite(local(pose, cote * 7.72, 2.75, 0.77), Vector3(0.2, 4.65, 0.04), "jaune")
		boite(local(pose, cote * 7.7, 0.57), Vector3(1.6, 1.12, 2.6), "beton", true)
	boite(local(pose, 0, 5.9), Vector3(16.2, 2.05, 0.9), "sombre", true)
	boite(local(pose, 0, 4.88, 0.47), Vector3(16.2, 0.15, 0.035), "rouge")
	plaque(local(pose, 0, 6.15, 0.47), "LE BLOCUS 2", 1.42)
	plaque(local(pose, 0, 5.34, 0.47), "MARGENIOL–GARDENWARFER II  /  CAMPUS 2", 0.44, Color(PALETTE.jaune))
	for x in 14:
		for rang in 2:
			boite(local(pose, x - 6.5, 0.03, (rang - 0.5) * 0.74),
				Vector3(0.998, 0.026, 0.737), "blanc" if (rang + x) % 2 else "cerise")


func couloir(section: Vector2i, nom: String, facade: String, vitre: String, largeur: float) -> void:
	var debut := stations[section.x]
	var fin := stations[section.y]
	var pont := section == PASSERELLE
	var amphi := section == AMPHI
	var bibliotheque := section == BU
	var hauteur := 6.75 if amphi or bibliotheque else 5.05
	var modules := ceili((fin - debut) / 3.2)
	var pas := (fin - debut) / modules
	var ossature := ruban()
	var accent := "laiton" if bibliotheque else ("orange" if section == S3 or amphi else "azur")
	for i in modules:
		var a := repere(debut + i * pas)
		var b := repere(debut + (i + 1) * pas)
		var pose := repere(debut + (i + 0.5) * pas)
		# La toiture suit les deux rives, même à la sortie en épingle du S2.
		bande(ossature, a, b, -largeur - 0.25, largeur + 0.25, hauteur, Color(PALETTE[facade]))
		if not pont:
			bande(ossature, a, b, -largeur - 0.42, largeur + 0.42, hauteur + 5.2, Color(PALETTE.cadre))
		boite(local(a, 0, hauteur - 0.12), Vector3(largeur * 2, 0.26, 0.28), "bois" if bibliotheque else "acier")
		for cote: float in [-1.0, 1.0]:
			var bord := cote * largeur
			var cote_a := local(a, bord, 0)
			var cote_b := local(b, bord, 0)
			var mur := entre(cote_a.origin, cote_b.origin)
			var longueur_mur := cote_a.origin.distance_to(cote_b.origin)
			boite(local(mur, 0, 0.48), Vector3(0.42, 1.08, longueur_mur + 0.1), "cadre", true)
			boite(local(mur, 0, hauteur / 2), Vector3(0.19, hauteur, longueur_mur + 0.12), vitre, true)
			boite(local(cote_a, 0, hauteur / 2), Vector3(0.61, hauteur, 0.38), "cadre", true)
			boite(local(mur, 0, 1.06), Vector3(0.47, 0.18, longueur_mur + 0.08), accent)
			boite(local(mur, 0, 3.32), Vector3(0.35, 0.14, longueur_mur + 0.08), "cadre")
			var rail := cote * (4.4 if bibliotheque else 3.4)
			var ligne := entre(local(a, rail, hauteur - 0.3).origin, local(b, rail, hauteur - 0.3).origin)
			boite(ligne, Vector3(0.53, 0.13, pas + 0.25), "cadre")
			boite(local(ligne, 0, -0.084), Vector3(0.32, 0.06, pas * 0.74), "lumiere")
			if pont:
				boite(local(mur, 0, -0.34), Vector3(0.48, 0.7, longueur_mur + 0.1), "cadre")
				boite(local(mur, 0, 2.24).rotated_local(Vector3.RIGHT, cote * 0.9), Vector3(0.28, 0.19, 3.9), "acier")
			else:
				boite(local(mur, 0, hauteur + 2.5), Vector3(0.9, 5.4, longueur_mur + 0.15), facade)
				boite(local(mur, cote * 0.46, hauteur + 2.4), Vector3(0.1, 2, longueur_mur * 0.88), "cadre")
				boite(local(mur, cote * 0.52, hauteur + 2.4), Vector3(0.1, 1.67, longueur_mur * 0.79), "vitrage")
				if not bibliotheque and not amphi and i % 4 == 2:
					boite(local(mur, -cote * 0.31, 2.1), Vector3(0.14, 3.8, 1.82), accent)
					var signe := local(mur, -cote * 0.4, 2.42).rotated_local(Vector3.UP, -cote * PI / 2)
					plaque(signe, "S3" if section == S3 else "S2", 0.89)
		if pont or section == S3 or section == S2:
			bande(ossature, a, b, -largeur, largeur, -0.53, Color(PALETTE.acier))
			boite(local(a, 0, -0.46), Vector3(largeur * 2, 0.22, 0.5), "cadre")
		if not pont and pose.origin.y > 1:
			var base := Transform3D(Basis.looking_at(-Vector3(pose.basis.z.x, 0, pose.basis.z.z)), pose.origin)
			boite(local(base, 0, -pose.origin.y / 2 - 0.5), Vector3(largeur * 1.86, pose.origin.y - 0.72, pas + 0.41), "pierre")
		if i % 4 == 1:
			eclairer(local(pose, 0, hauteur - 0.85), "#ffcd85" if bibliotheque else "#c1eeff")
	var toit := MeshInstance3D.new()
	toit.mesh = ossature.commit()
	var materiau := toit.mesh.surface_get_material(0) as StandardMaterial3D
	materiau.cull_mode = BaseMaterial3D.CULL_DISABLED
	toit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	campus.add_child(toit)
	var seuil := repere(debut)
	if not pont:
		for extremite: Transform3D in [seuil, repere(fin).rotated_local(Vector3.UP, PI)]:
			boite(local(extremite, 0, hauteur + 2.5), Vector3(largeur * 2 + 0.95, 5.3, 0.66), facade)
			boite(local(extremite, 0, hauteur + 2.68, 0.38), Vector3(largeur * 1.9, 2.96, 0.21), "nuit")
			for j in 10:
				boite(local(extremite, (j - 4.5) * largeur * 0.18, hauteur + 2.7, 0.55), Vector3(largeur * 0.16, 2.62, 0.16), "vitrage" if j % 3 else "reflet")
			boite(local(extremite, 0, hauteur + 5.15, 0.72), Vector3(largeur * 2 + 1.7, 0.3, 2.35), "cadre")
			for cote in [-1, 1]:
				boite(local(extremite, cote * (largeur - 0.62), hauteur / 2, 0.36), Vector3(0.92, hauteur, 1.02), accent)
	enseigne(seuil, nom, hauteur - 0.56, 13.8 if bibliotheque else 10.6)


func eclairer(pose: Transform3D, teinte: String) -> void:
	var lampe := OmniLight3D.new()
	lampe.position = pose.origin
	lampe.light_color = Color(teinte)
	lampe.light_energy = 1.52
	lampe.omni_range = 11
	lampe.omni_attenuation = 0.71
	lampe.distance_fade_enabled = true
	lampe.distance_fade_begin = 28
	lampe.distance_fade_length = 12
	campus.add_child(lampe)


func entre(a: Vector3, b: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(b - a), (a + b) / 2)


func enseigne(pose: Transform3D, message: String, y: float, largeur: float) -> void:
	boite(local(pose, 0, y, 0.19), Vector3(largeur, 1.22, 0.34), "sombre")
	plaque(local(pose, 0, y, 0.38), message, 0.82)
	boite(local(pose, 0, y - 0.59, 0.39), Vector3(largeur, 0.08, 0.03), "jaune")


func amenager_interieurs() -> void:
	var d_amphi := stations[23]
	for i in range(-1, 2):
		var bloc_sieges := repere(d_amphi + i * 10)
		for gradin in 4:
			var pose := local(bloc_sieges, -7.42 - gradin * 0.73, 0.21 + gradin * 0.26)
			boite(pose, Vector3(0.74, 0.45, 9.0), "bois", true)
			for siege in 7:
				boite(local(pose, -0.15, 0.40, (siege - 3) * 1.15), Vector3(0.32, 0.40, 0.74), "rouge")
	var ecran := local(repere(d_amphi + 1.3), 9.7, 2.9).rotated_local(Vector3.UP, -PI / 2)
	boite(ecran, Vector3(7.5, 3.35, 0.14), "cadre")
	plaque(local(ecran, 0, 0, 0.1), "AMPHI S3\nCONTRÔLE DU CAMPUS", 0.66)
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 612
	for rang in 13:
		for cote: float in [-1, 1]:
			var etagere := local(repere(stations[26] + 2.7 + rang * 4.26), cote * 7.96, 0)
			boite(local(etagere, 0, 2.16), Vector3(0.82, 4.32, 3.92), "bois", true)
			boite(local(etagere, -cote * 0.21, 4.24), Vector3(1.51, 0.23, 4.03), "laiton")
			for z in [-1.9, 1.9]:
				boite(local(etagere, -cote * 0.55, 2.1, z), Vector3(0.82, 4.2, 0.16), "bois")
			if rang % 3 == 0:
				var p := local(etagere, -cote * 0.82, 4.81, 1.97)
				boite(p, Vector3(1.42, 1.52, 0.26), "cerise" if cote > 0 else "azur")
				plaque(local(p, 0, 0.2), "%02d" % (rang + (1 if cote > 0 else 2)), 0.83)
			for planche in 5:
				var y := 0.29 + planche * 0.77
				boite(local(etagere, -cote * 0.64, y), Vector3(0.65, 0.09, 3.74), "sable")
				for livre in 14:
					var teinte: String = ["livre_rouge", "livre_bleu", "livre_or", "creme", "pin", "cerise", "nuit"][hasard.randi_range(0, 6)]
					var h := hasard.randf_range(0.42, 0.69)
					var p := local(etagere, -cote * 0.63, y + 0.045 + h / 2, (livre - 6.5) * 0.25)
					boite(p, Vector3(0.46, h, hasard.randf_range(0.17, 0.247)), teinte)
					if livre % 3 == 1:
						boite(local(p, -cote * 0.237, -h * 0.24), Vector3(0.02, 0.086, 0.158), "craie")


func au_plan(x: float, z: float, angle := 0.0) -> Transform3D:
	# Origine sur le trait rouge. 1 pixel du plan de travail vaut 0,55 m.
	return Transform3D(Basis(Vector3.UP, deg_to_rad(angle)), Vector3((x - 475) * 0.55, 0, (z - 370) * 0.55))


func batiments_exterieurs() -> void:
	bloc(au_plan(522, 293, -90), Vector3(41, 12.5, 24), "ENS", "pierre")
	bloc(au_plan(518, 428, -90), Vector3(70, 13.5, 23), "GÉNIE BIOLOGIQUE", "beton")
	bloc(au_plan(404, 228, 90), Vector3(42, 16, 24), "SCIENCES 3", "beton")
	bloc(au_plan(369, 367, 4), Vector3(62, 10.6, 21), "GÉNIE CIVIL", "pierre")
	bloc(au_plan(362, 407, -21), Vector3(34, 8.5, 19), "", "beton")
	bloc(au_plan(563, 201), Vector3(54, 15, 17), "IUT", "beton")
	bloc(au_plan(593, 254, -90), Vector3(39, 13.5, 23), "IUT · AMPHIS", "pierre")
	bloc(au_plan(657, 237), Vector3(50, 11, 21), "", "beton")
	bloc(au_plan(599, 329), Vector3(45, 10, 21), "", "beton")
	bloc(au_plan(681, 334, -90), Vector3(36, 11.6, 20), "", "brique")
	bloc(au_plan(224, 599, 179), Vector3(65, 12.9, 20), "SCIENCES 1", "beton")
	bloc(au_plan(151, 565, 142), Vector3(23, 13.5, 22), "S1", "pierre")
	bloc(au_plan(283, 471, -32), Vector3(45, 9.5, 15), "CROUS", "brique")
	bloc(au_plan(115, 113, 42), Vector3(51, 10.6, 17), "", "brique")
	bloc(au_plan(198, 71, -40), Vector3(43, 9.8, 15), "", "pierre")
	bloc(au_plan(234, 280, -44), Vector3(23, 5.5, 13), "", "pierre")
	bloc(au_plan(562, 74), Vector3(52, 13.9, 23), "", "beton")
	bloc(au_plan(738, 111), Vector3(47, 11.3, 26), "", "brique")
	# À l’approche du pont, les deux ailes verticales encadrent la vue p1.
	pont_sciences()


func bloc(pose: Transform3D, taille: Vector3, nom: String, teinte: String) -> void:
	boite(local(pose, 0, taille.y / 2), taille, teinte, true)
	boite(local(pose, 0, taille.y, 0), Vector3(taille.x + 0.65, 0.53, taille.z + 0.75), "cadre")
	boite(local(pose, 0, 0.44, 0), Vector3(taille.x + 0.26, 0.94, taille.z + 0.26), "pierre")
	for face in 4:
		var facade := pose.rotated_local(Vector3.UP, face * PI / 2.0)
		var largeur := taille.x if face % 2 == 0 else taille.z
		var saillie := taille.z / 2.0 if face % 2 == 0 else taille.x / 2.0
		var travees := maxi(2, roundi(largeur / 3.8))
		var pas := largeur / travees
		var sciences := nom.begins_with("S") or taille.y > 20
		var brique := nom in ["ENS", "GÉNIE BIOLOGIQUE", "IUT"]
		if face == 0 and not nom.is_empty():
			var entree := local(facade, 0, 0, saillie + 0.56)
			boite(local(entree, 0, 2.3), Vector3(8.7, 4.6, 0.38), "nuit")
			for j in 6:
				boite(local(entree, (j - 2.5) * 1.35, 2.2, 0.24), Vector3(1.23, 4.2, 0.14), "vitrage" if j % 3 else "acier")
			boite(local(entree, 0, 4.63, 1.23), Vector3(10, 0.36, 3.84), "cadre")
			for cote in [-1, 1]:
				boite(local(entree, cote * 4.54, 2.36, 2.6), Vector3(0.4, 4.73, 0.44), "beton")
			if sciences:
				boite(local(entree, 0, 5.34, 3.08), Vector3(10, 1.27, 0.35), "craie")
				plaque(local(entree, 0, 5.34, 3.29), nom, 0.96, Color("#162a42"))
		if sciences:
			boite(local(facade, 0, taille.y, saillie), Vector3(largeur + 1.45, 0.32, 2.32), "cadre")
			for j in travees:
				boite(local(facade, j * pas - largeur / 2, taille.y / 2, saillie + 0.24), Vector3(0.32, taille.y, 0.64), "craie")
		if brique:
			for etage in 3:
				boite(local(facade, 0, 3.57 + 3 * etage, saillie + 0.05), Vector3(largeur, 1.05, 0.15), "brique_claire")
			for j in travees:
				boite(local(facade, j * pas - largeur / 2, taille.y / 2, saillie + 0.21), Vector3(0.23, taille.y, 0.47), "beton")
		for etage in maxi(1, floori((taille.y - 0.9) / 3.05)):
			var y := 2.1 + etage * 3.0
			boite(local(facade, 0, y - 0.91, saillie + 0.14), Vector3(largeur, 0.22, 0.26), "cadre")
			for travee in travees:
				var x := (travee + 0.5) * pas - largeur / 2.0
				boite(local(facade, x, y, saillie + 0.04), Vector3(pas * (0.99 if sciences else 0.82), 1.62, 0.1), "cadre")
				boite(local(facade, x, y + 0.05, saillie + 0.10), Vector3(pas * (0.91 if sciences else 0.68), 1.34, 0.035), "acier" if (travee + etage) % 4 == 0 else "vitrage")
				if (travee + etage) % 3 != 0:
					boite(local(facade, x, y + 0.58, saillie + 0.13), Vector3(pas * 0.68, 0.23, 0.024), "reflet")
		if face == 0 and not nom.is_empty() and not sciences:
			var p := local(facade, 0, taille.y - 0.93, saillie + 0.47)
			boite(p, Vector3(minf(largeur - 0.5, nom.length() * 0.82 + 1.4), 1.45, 0.22), "sombre")
			plaque(local(p, 0, 0, 0.13), nom, 1.05)


func parc_et_parkings() -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 3182
	for d in range(10, floori(longueur), 6):
		var pose := repere(d)
		if absf(d - stations[19]) < 30 or dans_section(d, S3) or dans_section(d, S2) or pose.origin.y > 0.15 or dans_section(d, AMPHI) or dans_section(d, BU):
			continue
		for cote: float in [-1.0, 1.0]:
			var p := local(pose, cote * hasard.randf_range(9.4, 16.8), 0)
			# Laisser libre l'embranchement et le passage au pied des façades.
			var proche := piste.curve.get_closest_point(p.origin)
			if Vector2(proche.x - p.origin.x, proche.z - p.origin.z).length() < 9.0:
				continue
			if hasard.randf() < 0.33 and not (stations[32] - 22 < d and d < stations[35] + 8) and not (295 < d and d < 346):
				arbre(Transform3D(Basis.IDENTITY, Vector3(p.origin.x, 0, p.origin.z)), hasard.randf_range(0.75, 1.32))
	# Les places suivent la tangente locale, en retrait de la bande peinte.
	for cote: float in [-1, 1]:
		for i in 37:
			var d: float = stations[32] - 18 + i * 3.56
			var p := local(repere(d), cote * 11.6, -0.035).rotated_local(Vector3.UP, cote * PI / 2)
			boite(p, Vector3(3.65, 0.058, 6.8), "parking")
			collision_boite(campus.get_node("Pelouse"), local(p, 0, 0.029 - EPAISSEUR / 2),
				Vector3(3.65, EPAISSEUR, 6.8))
			boite(local(p, 1.72, 0.036), Vector3(0.105, 0.024, 6.25), "blanc")
			if i % 7 == 0:
				boite(local(p, 0, 0.17), Vector3(3.12, 0.32, 6.5), "beton")
				boite(local(p, 0, 0.36), Vector3(2.84, 0.18, 6.18), "feuillage")
				arbre(local(p, 0, 0.37), hasard.randf_range(1.16, 1.72))
			elif hasard.randf() < 0.76:
				var couleur: String = ["cerise", "azur", "craie", "acier", "jaune", "olive", "cadre"][hasard.randi_range(0, 6)]
				voiture(local(p, 0, 0.035, hasard.randf_range(-0.45, 0.45)).rotated_local(Vector3.UP, PI if i % 2 else 0.0), couleur)
	for obstacle: Vector2 in [Vector2(32, -5.04), Vector2(33, 5.04), Vector2(35, -5.04)]:
		var p := local(repere(stations[int(obstacle.x)]), obstacle.y, 0)
		voiture(p.rotated_local(Vector3.UP, deg_to_rad(-12)), "rouge" if obstacle.y < 0 else "bleu")
		balise(local(p, 0, 0, 3.72))
	for i in 5:
		var p := local(repere(stations[34] + (i - 2) * 1.7), 5.14, 0)
		velo(p.rotated_local(Vector3.UP, deg_to_rad(43)), ["bleu", "jaune", "rouge"][i % 3])
	balise(local(repere(stations[34] - 5.7), 5.32, 0))
	for secteur in [32, 33, 34, 35]:
		var place := repere(stations[secteur])
		var cote := -1 if secteur in [32, 35] else 1
		for rayure in 5:
			boite(local(place, cote * 4.9, 0.025, 3.2 + rayure * 0.43).rotated_local(Vector3.UP, cote * 0.42),
					Vector3(1.78, 0.025, 0.12), "jaune")
	for secteur in [0, 1, 20, 25, 30, 37, 39]:
		var p := repere(stations[secteur])
		for cote: float in [-1, 1]:
			var mat := local(p, cote * 8.45, 0)
			boite(local(mat, 0, 3.15), Vector3(0.15, 6.3, 0.15), "cadre", true)
			boite(local(mat, -cote * 0.48, 6.05), Vector3(1.17, 0.18, 0.38), "cadre")
			boite(local(mat, -cote * 0.63, 5.94), Vector3(0.69, 0.07, 0.29), "lumiere")


func arbre(pose: Transform3D, echelle: float) -> void:
	volume("cylindre", local(pose, 0, 1.65 * echelle), Vector3(0.49, 3.3, 0.49) * echelle, "tronc")
	var nuance := floori(absf(pose.origin.x * 2.72 + pose.origin.z)) % 4
	for cime: Vector3 in [Vector3(-1.1, 3.8, 0.1), Vector3(0.87, 4.31, 0.0), Vector3(-0.2, 5.1, -0.3)]:
		volume("houppier", pose.translated_local(cime * echelle), Vector3(3.28, 4.6, 3.17) * echelle,
			"feuillage" if cime.x < -0.5 else ["tilleul", "pin", "feuillage_clair", "vert"][nuance])


func voiture(pose: Transform3D, carrosserie: String) -> void:
	boite(local(pose, 0, 0.47, 2.25), Vector3(2.4, 0.16, 0.18), "cadre")
	boite(local(pose, 0, 0.36, 2.21), Vector3(2.38, 0.18, 0.28), "cadre")
	boite(local(pose, 0, 0.63, 2.26), Vector3(0.66, 0.18, 0.05), "craie")
	boite(local(pose, 0, 1.1, 1.16).rotated_local(Vector3.RIGHT, -0.75), Vector3(1.88, 0.59, 0.1), carrosserie)
	boite(local(pose, 0, 1.36, 0.88), Vector3(1.87, 0.42, 0.12), "nuit")
	for cote in [-1, 1]:
		boite(local(pose, cote * 0.99, 1.29, -0.15), Vector3(0.1, 0.61, 0.16), "cadre")
		boite(local(pose, cote * 1.11, 1.11, -1.04), Vector3(0.31, 0.18, 0.27), carrosserie)
	boite(local(pose, 0, 0.64), Vector3(2.42, 0.84, 4.5), carrosserie, true)
	boite(local(pose, 0, 1.23, -0.29), Vector3(1.96, 0.67, 2.35), "vitrage")
	boite(local(pose, 0, 1.55, -0.32), Vector3(1.93, 0.17, 2.17), carrosserie)
	for cote: float in [-1.0, 1.0]:
		for essieu: float in [-1.3, 1.3]:
			var roue := local(pose, cote * 1.15, 0.37, essieu).rotated_local(Vector3.FORWARD, PI / 2)
			volume("cylindre", roue, Vector3(0.77, 0.29, 0.77), "sombre")
			volume("cylindre", local(roue, 0, cote * 0.17), Vector3(0.41, 0.06, 0.41), "pierre")
		boite(local(pose, cote * 0.78, 0.77, -2.265), Vector3(0.55, 0.21, 0.04), "lumiere")
		boite(local(pose, cote * 0.83, 0.83, 2.252), Vector3(0.7, 0.31, 0.05), "cadre")
		boite(local(pose, cote * 0.83, 0.83, 2.29), Vector3(0.56, 0.22, 0.04), "cerise")


func velo(pose: Transform3D, teinte: String) -> void:
	collision_boite(solides, local(pose, 0, 0.55), Vector3(0.54, 1.1, 1.87))
	for essieu: float in [-0.62, 0.62]:
		volume("roue", local(pose, 0, 0.34, essieu).rotated_local(Vector3.FORWARD, PI / 2),
			Vector3(0.68, 0.68, 0.68), "sombre")
		for inclinaison: float in [-0.6, 0.6]:
			boite(local(pose, 0, 0.54, essieu * 0.76).rotated_local(Vector3.RIGHT, inclinaison),
				Vector3(0.055, 0.58, 0.057), teinte)
	boite(local(pose, 0, 0.69), Vector3(0.057, 0.055, 1.03), teinte)
	boite(local(pose, 0, 0.96, 0.24), Vector3(0.2, 0.09, 0.25), "cadre")
	boite(local(pose, 0, 1.02, -0.50), Vector3(0.61, 0.055, 0.07), "cadre")


func balise(pose: Transform3D) -> void:
	boite(local(pose, 0, 0.11), Vector3(0.59, 0.21, 0.59), "cadre")
	var cone := local(pose, 0, 0.41)
	volume("cylindre", cone, Vector3(0.30, 0.67, 0.30), "signal")
	volume("cylindre", local(cone, 0, 0.08), Vector3(0.32, 0.13, 0.32), "lumiere")


func barriere(pose: Transform3D) -> void:
	boite(local(pose, 0, 0.42), Vector3(1.5, 0.85, 0.92), "beton", true)
	for i in 6:
		boite(local(pose, (i - 2.5) * 0.23, 0.56, 0.47), Vector3(0.19, 0.30, 0.033),
			"signal" if i % 2 == 0 else "cadre")
	balise(local(pose, 0, 0, 1.52))


func baliser() -> void:
	var approche := local(repere(stations[18] - 15.0), 9.5, 0)
	panneau(approche, "↓  SOUS LA PASSERELLE")
	panneau(local(repere(stations[24] + 8.0), -9.1, 0), "↑  BIBLIOTHÈQUE")
	panneau(local(repere(stations[30] + 7.0), -9.1, 0), "↑  S1  /  PARKING")
	panneau(local(repere(stations[32] - 8.0), 9.1, 0), "P  /  VÉLOS")
	for section in [1, 14, 20, 25, 31, 37]:
		var pose := repere(stations[section])
		for cote: float in [-1, 1]:
			var cloture := local(pose, cote * 8.45, 0)
			barriere(local(cloture, 0, 0, 1.75))
			barriere(local(cloture, 0, 0, -1.75))
			for z: float in [-3.1, 0.0, 3.1]:
				boite(local(cloture, 0, 1.1, z), Vector3(0.14, 2.2, 0.14), "olive")
			for fil in 6:
				boite(local(cloture, 0, 0.45 + fil * 0.29), Vector3(0.036, 0.047, 6.2), "olive_clair")
			for dent in 14:
				var pointe := local(cloture, 0, 2.13, (dent - 6.5) * 0.43)
				boite(pointe.rotated_local(Vector3.RIGHT, 0.6 if dent % 2 == 0 else -0.6),
					Vector3(0.055, 0.35, 0.055), "cadre")
			boite(local(cloture, cote * 1.35, 0.51, 0.0), Vector3(1.3, 1.02, 1.5), "olive", true)
			boite(local(cloture, cote * 1.35, 0.76, 0.77), Vector3(1.26, 0.11, 0.04), "jaune")


func panneau(pose: Transform3D, message: String) -> void:
	boite(local(pose, 0, 1.05), Vector3(0.17, 2.1, 0.17), "cadre")
	boite(local(pose, 0, 2.3), Vector3(5.1, 0.82, 0.16), "sombre")
	plaque(local(pose, 0, 2.3, 0.10), message, 0.36, Color(PALETTE.jaune))


func pont_sciences() -> void:
	# La normale de la travée regarde la ligne droite du retour (p1).
	var axe := repere(stations[8]).rotated_local(Vector3.UP, PI / 2)
	axe.origin.y = 0
	for cote: float in [-1, 1]:
		for rive: float in [-1, 1]:
			var aile := local(axe, cote * 22.8, 0, rive * (20.8 if cote < 0 and rive > 0 else 16.65))
			bloc(aile, Vector3(14.5, 22.4, 10.6), "", "beton")
			if rive == 1:
				var front := local(aile, 0, 17.55, 5.9)
				boite(front, Vector3(12.85, 5.15, 0.72), "craie")
				plaque(local(front, 0, 1, 0.38), "S C I E N C E S", 1.45, Color("#162a42"))
				plaque(local(front, -cote * 4.28, -1.02, 0.38), "3" if cote < 0 else "2", 2.5, Color("#162a42"))
			boite(local(aile, 0, 22.6), Vector3(15, 0.65, 14), "cadre")
	for etage in 2:
		var y := 13.1 + etage * 3.67
		boite(local(axe, 0, y), Vector3(34, 0.5, 16.7), "cadre")
		boite(local(axe, 0, y + 1.8), Vector3(33, 3.32, 16), "reflet")
		for montant in range(-6, 7):
			boite(local(axe, montant * 2, y + 1.8, 8.04), Vector3(0.1, 3.36, 0.16), "acier")
	boite(local(axe, 0, 20.48), Vector3(34, 0.61, 17.3), "cadre")
	# Auvent percé d'un oculus entre les deux ailes.
	# Les rives recouvrent la toiture des ailes et reprennent la couronne.
	for cote: float in [-1, 1]:
		boite(local(axe, cote * 13.5, 22.64, 15), Vector3(15, 0.53, 14), "acier")
		boite(local(axe, cote * 14.8, 21.54, 8.3), Vector3(0.65, 2.14, 1.55), "cadre")
		boite(local(axe, cote * 16, 22.32, 21.72), Vector3(20, 0.27, 0.41), "cadre")
		# Appuis sous la travée, en dehors du gabarit du retour.
		var pilier := local(axe, cote * 13.6, 0, 0)
		boite(local(pilier, 0, 3.55), Vector3(2.4, 7.1, 15.9), "acier", true)
		boite(local(pilier, 0, 0.55), Vector3(2.9, 1.1, 16.37), "cadre")
		for j in 4:
			boite(local(pilier, 0, 3.55, j * 5.2 - 7.8), Vector3(2.82, 7.1, 0.66), "beton")
		boite(local(pilier, 0, 2.97, 8.29), Vector3(2.15, 4.6, 0.27), "azur" if cote > 0 else "orange")
		plaque(local(pilier, 0, 3.42, 8.48), "S2" if cote > 0 else "S3", 1.19)
		for j in 3:
			boite(local(pilier, 0, 1.23 + j * 0.41, 8.46), Vector3(1.82, 0.15, 0.09), "craie")
	boite(local(axe, 0, 22.64, 8), Vector3(15, 0.53, 3.7), "acier")
	boite(local(axe, 0, 22.64, 21.1), Vector3(15, 0.53, 2.1), "acier")
	for i in 36:
		var p := local(axe, 0, 22.65, 15).rotated_local(Vector3.UP, TAU * i / 36)
		boite(local(p, 0, 0, 7.1), Vector3(1.73, 0.49, 4.4), "acier")
		boite(local(p, 0, -0.18, 4.94), Vector3(0.91, 0.38, 0.22), "beton")
	for i in 6:
		boite(local(axe, 0, 6.99, i * 2.51 - 6.2), Vector3(25.3, 0.23, 0.39), "cadre")
		boite(local(axe, 0, 6.85, i * 2.51 - 6.2), Vector3(6.7, 0.07, 0.17), "lumiere")
	boite(local(axe, 0, 7.45, 7.99), Vector3(34, 0.92, 0.62), "cadre")
	boite(local(axe, 0, 7.07, 8.33), Vector3(34, 0.13, 0.07), "jaune")
	plaque(local(axe, 0, 7.55, 8.33), "C A M P U S   2     /     U N I C A E N", 0.73)


func paysage() -> void:
	# Les percées au bout des axes sont fermées par les résidences et les haies.
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 789
	for i in 12:
		var cote := -1 if i % 2 == 0 else 1
		var p := Transform3D(Basis.IDENTITY, Vector3(-276 + i * 32, 0, -235 + cote * 6))
		if i % 3 != 1:
			residence(p, 4 + i % 4)
		var sud := local(p, 0, 0, 392).rotated_local(Vector3.UP, PI)
		if i % 3 != 0:
			residence(sud, 3 + i % 3)
		if i < 9:
			residence(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-265, 0, -170 + i * 36)), 3 + i % 4)
	for i in 125:
		var p := repere(i * longueur / 125)
		p.origin.y = 0
		var cote := 1 if i % 2 == 0 else -1
		var massif := local(p, cote * hasard.randf_range(24, 53), 0)
		massif = Transform3D(Basis.IDENTITY, Vector3(massif.origin.x, 0, massif.origin.z))
		if piste.curve.get_closest_point(massif.origin).distance_to(massif.origin) > 17:
			arbre(massif, hasard.randf_range(1.45, 2.47))
			arbre(local(massif, 4, 0, 2), hasard.randf_range(1.0, 1.8))
	for d in [12, 27, 44, 66, 79, 245, 269, 280, 398, 416, 505, 523, 615, 655, 853, 879, 911]:
		var cote := -1 if d == 280 or d % 2 == 1 else 1
		var jardin := local(repere(d), cote * 11.35, 0)
		boite(local(jardin, 0, 0.18), Vector3(3.35, 0.45, 8.3), "pierre")
		boite(local(jardin, 0, 0.42), Vector3(3.03, 0.15, 8.04), "pin")
		arbre(local(jardin, 0, 0.4), hasard.randf_range(1.35, 1.9))
		for touffe in 9:
			var p := local(jardin, hasard.randf_range(-1, 1), 0.66, hasard.randf_range(-3.2, 3.2))
			volume("houppier", p, Vector3(1.56, hasard.randf_range(0.7, 1.69), 1.63), "tilleul" if touffe % 3 else "feuillage")
	for secteur in [3, 12, 15, 16, 29, 36, 37]:
		var d := stations[secteur]
		var sens := -1 if secteur in [3, 36, 37] else 1
		for i in range(-1, 2):
			var p := local(repere(d + 3.1 * i), -sens * 8.29, 0)
			chevron(p.rotated_local(Vector3.UP, sens * 0.72), sens)


func hall_s3() -> void:
	# Hall vitré et aile courbe du S3 côté ENS (p2 et p7).
	for i in 7:
		var angle := 0.23 * i
		var p := Transform3D(Basis(Vector3.UP, angle), Vector3(-27 + 22 * sin(angle), 0, -148 + 22 * cos(angle)))
		boite(local(p, 0, 9.5), Vector3(5.35, 19, 3), "beton", true)
		boite(local(p, 0, 19.2, 0.6), Vector3(6, 0.5, 6), "cadre")
		for y in [4, 10, 14, 17]:
			boite(local(p, 0, y, 1.58), Vector3(5.22, 6.9 if y == 4 else 2.3, 0.36), "nuit")
			for x in [-1.6, 0, 1.6]:
				boite(local(p, x, y, 1.8), Vector3(1.48, 6.6 if y == 4 else 1.94, 0.14), "vitrage" if i % 3 else "acier")


func parvis_bu() -> void:
	# Parvis dallé, verrière et filtres de bois de la BU (p3 à p5).
	var entree := repere(stations[26])
	for cote in [-1, 1]:
		var aile := local(entree, cote * 15.9, 0, -20)
		boite(local(aile, 0, 5.9), Vector3(12, 11.8, 42), "brique", true)
		boite(local(aile, 0, 1.8, 21), Vector3(12, 3.6, 0.36), "nuit")
		boite(local(aile, 0, 11.84), Vector3(12.6, 0.9, 44), "craie")
		for j in 17:
			boite(local(aile, (j - 8) * 0.71, 7.5, 21.3), Vector3(0.21, 7.7, 0.96), "brique_claire" if j % 4 else "craie")
		for j in 10:
			boite(local(aile, cote * 6.12, 6.1, j * 4.4 - 20), Vector3(0.64, 12.2, 0.43), "craie")
		for i in 8:
			for j in 5:
				boite(local(entree, cote * (9.5 + j * 2.9), -0.052, i * 2.16 + 2.2), Vector3(2.87, 0.09, 2.12), "pave" if (i + j) % 4 else "pierre")
		boite(local(entree, cote * 10.2, 3.24, 2), Vector3(1.8, 6.48, 1.5), "cadre")
	boite(local(entree, 0, 6.52, 1.41), Vector3(22.8, 0.34, 3.68), "laiton")


func blocus() -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 789
	for d in [17, 91, 310, 408, 532, 650, 873]:
		poste(local(repere(d), -11.9 if d in [17, 310, 532, 873] else 12.1, 0), d)
	for d in [8, 31, 57, 387, 506, 639, 854, 896]:
		for cote in [-1, 1]:
			var p := local(repere(d), cote * 7.52, 0)
			volume("cylindre", local(p, 0, 2.77), Vector3(0.12, 5.56, 0.12), "acier")
			boite(local(p, cote * 0.64, 4), Vector3(1.26, 3.1, 0.11), "orange" if cote > 0 else "azur")
			plaque(local(p, cote * 0.64, 4.3, 0.07), "C\n2", 0.94)
			for j in 3:
				boite(local(p, cote * 0.64, 2.64 + j * 0.16, 0.07), Vector3(1.22, 0.07, 0.04), "blanc")
	for cote in [-1, 1]:
		for i in 4:
			var p := local(repere(0), cote * 7.5, 0, 4 + i * 4)
			boite(local(p, 0, 0.59), Vector3(1.04, 1.22, 3.96), "cadre", true)
			for j in 6:
				boite(local(p, -cote * 0.53, 0.6, (j - 2.5) * 0.65).rotated_local(Vector3.RIGHT, 0.38), Vector3(0.07, 0.91, 0.28), "orange" if i % 2 else "craie")
		for i in 4:
			var feu := local(repere(0), cote * (5.65 + i * 0.57), 5.87, 0.53)
			volume("cylindre", feu.rotated_local(Vector3.RIGHT, PI / 2), Vector3(0.48, 0.23, 0.48), "cerise")
	# Un foyer en toiture et sa fumée au bout de l'allée, hors du tracé.
	for point: Vector3 in [Vector3(37, 15, -95), Vector3(-112, 9.5, 57), Vector3(-22, 19, -127)]:
		for i in 9:
			var p := point + Vector3(hasard.randf_range(-3, 3), 0.5, hasard.randf_range(-2, 2))
			volume("houppier", Transform3D(Basis.IDENTITY, p), Vector3(2.6, hasard.randf_range(4, 8), 2.3), "orange" if i % 2 else "jaune")
		for i in 12:
			var p := point + Vector3(i * 1.8 + hasard.randf_range(-1, 1), 3 + i * 1.65, 0)
			volume("houppier", Transform3D(Basis.IDENTITY, p), Vector3(1.4, 1, 1) * (4 + i * 0.46), "cadre" if i < 5 else "acier")


func poste(p: Transform3D, numero: int) -> void:
	boite(local(p, 0, 1.63), Vector3(5.4, 3.35, 4), "olive", true)
	boite(local(p, 0, 3.42), Vector3(6.1, 0.28, 5.21), "olive_clair")
	for i in 3:
		boite(local(p, (i - 1) * 1.69, 2.41, 2.05), Vector3(1.55, 1.12, 0.16), "nuit")
	boite(local(p, 0, 1.34, 2.08), Vector3(5.42, 0.65, 0.2), "cadre")
	plaque(local(p, 0, 1.34, 2.22), "CONTRÔLE   /   %02d" % (numero % 100), 0.45)
	for i in 4:
		for j in 3:
			volume("houppier", local(p, i * 1.34 - 2 + 0.34 * (j % 2), 0.15 + j * 0.29, 2.74), Vector3(1.56, 0.43, 0.91), "sable" if (i + j) % 3 else "olive_clair")
	boite(local(p, 1.95, 4.85), Vector3(0.11, 3.4, 0.11), "cadre")
	boite(local(p, 1.95, 6.44), Vector3(1.55, 0.74, 0.4), "cadre")
	for i in 3:
		boite(local(p, 1.51 + i * 0.44, 6.44, 0.22), Vector3(0.36, 0.5, 0.06), "lumiere")


func chevron(p: Transform3D, sens: int) -> void:
	boite(local(p, 0, 0.64), Vector3(0.18, 1.4, 0.24), "cadre")
	boite(local(p, 0, 1.64), Vector3(2.3, 1.65, 0.21), "nuit")
	for x in [-0.5, 0.5]:
		for y in [-1, 1]:
			boite(local(p, x, 1.64 + y * 0.29, 0.13).rotated_local(Vector3.BACK, sens * y * 0.76), Vector3(0.37, 1.01, 0.08), "jaune")


func residence(p: Transform3D, etages: int) -> void:
	boite(local(p, 0, etages * 1.55), Vector3(27, etages * 3.1, 16), "pierre" if etages % 2 else "beton")
	boite(local(p, 6, etages * 3.1), Vector3(8, 3.46, 9), "acier")
	for i in etages:
		boite(local(p, 0, i * 3.1 + 1.55, 8.1), Vector3(25, 1.56, 0.35), "acier")
	for i in 8:
		boite(local(p, (i - 3.5) * 3.34, etages * 1.55, 8.32), Vector3(0.7, etages * 3.1, 0.59), "brique" if i % 4 == 0 else "beton")
