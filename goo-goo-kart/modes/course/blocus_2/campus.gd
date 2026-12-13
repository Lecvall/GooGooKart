@tool
extends Node3D
## Décor paramétré sur la Curve3D de la scène, dans le sens du tour.
## Le ruban et sa collision partagent la même géométrie, y compris au croisement.

const DEMI_CHAUSSEE := 6.4
const S3 := Vector2i(4, 7)
const PASSERELLE := Vector2i(7, 9)
const S2 := Vector2i(9, 12)
const AMPHI := Vector2i(22, 24)
const BU := Vector2i(26, 28)
const PALETTE := {
	"asphalte": "#384751", "interieur": "#546772", "parking": "#535660",
	"herbe": "#61715a", "beton": "#d4ccbb", "creme": "#eee0bf",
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


func afficher_elements() -> void:
	var cube := BoxMesh.new()
	for teinte: String in boites:
		lot(cube, teinte, boites[teinte])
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
	var meshes: Array[Mesh] = [cylindre, roue, houppier]
	for cle: Vector2i in volumes:
		lot(meshes[cle.x], PALETTE.keys()[cle.y], volumes[cle])


func lot(mesh: Mesh, teinte: String, poses: Array[Transform3D]) -> void:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = poses.size()
	for i in poses.size():
		instances.set_instance_transform(i, poses[i])
	var visuel := MultiMeshInstance3D.new()
	visuel.multimesh = instances
	visuel.material_override = matiere(teinte)
	campus.add_child(visuel)


func plaque(pose: Transform3D, message: String, taille: float, couleur := Color("#fff0cb")) -> void:
	var texte := Label3D.new()
	texte.text = message
	texte.font_size = 100
	texte.pixel_size = taille / texte.font_size
	texte.outline_size = 0
	texte.modulate = couleur
	texte.transform = pose
	campus.add_child(texte)


func repere(d: float) -> Transform3D:
	return piste.call("repere", d)


func local(pose: Transform3D, x: float, y: float, z: float = 0.0) -> Transform3D:
	return pose.translated_local(Vector3(x, y, z))


func dans_section(d: float, section: Vector2i) -> bool:
	return d >= stations[section.x] and d < stations[section.y]


func chaussee() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var peint := SurfaceTool.new()
	peint.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nombre := ceili(longueur / 0.85)
	var precedent := repere(0)
	var sol := StandardMaterial3D.new()
	sol.vertex_color_use_as_albedo = true
	sol.roughness = 0.96
	surface.set_material(sol)
	peint.set_material(sol)
	for i in range(1, nombre + 1):
		var d := longueur * i / nombre
		var suivant := repere(d)
		var en_batiment := dans_section(d, S3) or dans_section(d, S2) or dans_section(d, PASSERELLE) or dans_section(d, AMPHI) or dans_section(d, BU)
		var parking := d > stations[30] and d < stations[37]
		var teinte := Color(PALETTE.asphalte)
		if en_batiment:
			teinte = Color(PALETTE.interieur)
		elif parking:
			teinte = Color(PALETTE.parking)
		bande(surface, precedent, suivant, -DEMI_CHAUSSEE, DEMI_CHAUSSEE, 0.0, teinte)
		for cote: float in [-1.0, 1.0]:
			bande(peint, precedent, suivant, cote * 5.85 - 0.08, cote * 5.85 + 0.08, 0.018, Color(PALETTE.jaune) if en_batiment else Color(PALETTE.blanc))
		if i % 9 < 4 and d > 1.7 and d < longueur - 1.7:
			bande(peint, precedent, suivant, -0.085, 0.085, 0.02, Color(PALETTE.blanc).darkened(0.27))
		precedent = suivant
	var corps := StaticBody3D.new()
	corps.name = "ChausseeEtPasserelle"
	corps.collision_mask = 0
	campus.add_child(corps)
	var mesh := surface.commit()
	var collision := CollisionShape3D.new()
	var forme := mesh.create_trimesh_shape()
	forme.backface_collision = true
	collision.shape = forme
	corps.add_child(collision)
	for ruban: Mesh in [mesh, peint.commit()]:
		var visuel := MeshInstance3D.new()
		visuel.mesh = ruban
		corps.add_child(visuel)


func bande(surface: SurfaceTool, a: Transform3D, b: Transform3D, gauche: float, droite: float,
		haut: float, teinte: Color) -> void:
	var ag := a * Vector3(gauche, haut, 0)
	var ad := a * Vector3(droite, haut, 0)
	var bg := b * Vector3(gauche, haut, 0)
	var bd := b * Vector3(droite, haut, 0)
	for sommet: Vector3 in [ag, bg, ad, ad, bg, bd]:
		surface.set_normal((a.basis.y + b.basis.y).normalized())
		surface.set_color(teinte)
		surface.add_vertex(sommet)


func porche_depart() -> void:
	var pose := repere(0)
	for cote: float in [-1.0, 1.0]:
		boite(local(pose, cote * 7.2, 3.05), Vector3(0.85, 6.1, 1.5), "cadre", true)
		boite(local(pose, cote * 7.22, 2.75, 0.77), Vector3(0.2, 4.65, 0.04), "jaune")
		boite(local(pose, cote * 7.2, 0.57), Vector3(1.6, 1.12, 2.6), "beton", true)
	boite(local(pose, 0, 5.9), Vector3(15, 2.05, 0.9), "sombre", true)
	boite(local(pose, 0, 4.88, 0.47), Vector3(15, 0.15, 0.035), "rouge")
	plaque(local(pose, 0, 6.15, 0.47), "LE BLOCUS 2", 1.65)
	plaque(local(pose, 0, 5.34, 0.47), "MARGENIOL–GARDENWARFER II  /  CAMPUS 2", 0.53, Color(PALETTE.jaune))
	for x in 14:
		boite(local(pose, x - 6.5, 0.047, 0.12 if x % 2 == 0 else -0.12),
			Vector3(0.99, 0.043, 0.23), "rouge")


func couloir(section: Vector2i, nom: String, facade: String, vitre: String, largeur: float) -> void:
	var debut := stations[section.x]
	var fin := stations[section.y]
	var pont := section == PASSERELLE
	var amphi := section == AMPHI
	var bibliotheque := section == BU
	var hauteur := 6.75 if amphi or bibliotheque else 5.05
	var modules := ceili((fin - debut) / 3.6)
	var pas := (fin - debut) / modules
	for i in modules:
		var pose := repere(debut + (i + 0.5) * pas)
		boite(local(pose, 0, hauteur), Vector3(largeur * 2 + 0.6, 0.38, pas + 0.4), facade, true)
		if i % 2 == 0:
			boite(local(pose, 0, hauteur - 0.23), Vector3(4.0, 0.07, 0.21), "lumiere")
		for cote: float in [-1.0, 1.0]:
			var bord := cote * largeur
			boite(local(pose, bord, 0.48), Vector3(0.46, 1.05, pas + 0.3), "cadre", true)
			boite(local(pose, bord, (hauteur + 1.0) / 2.0), Vector3(0.17, hauteur - 1.0, pas + 0.22), vitre, true)
			boite(local(pose, bord, hauteur / 2.0, -pas / 2.0), Vector3(0.64, hauteur, 0.34), "cadre", true)
			boite(local(pose, bord, 2.8), Vector3(0.4, 0.13, pas + 0.22), "cadre")
			if not pont:
				boite(local(pose, bord, hauteur + 2.65), Vector3(0.9, 5.33, pas + 0.26), facade)
				boite(local(pose, bord + 0.46 * cote, hauteur + 2.35), Vector3(0.05, 1.23, pas * 0.77), "cadre")
				boite(local(pose, bord + 0.49 * cote, hauteur + 2.35), Vector3(0.05, 0.92, pas * 0.70), vitre)
				if amphi or bibliotheque:
					boite(local(pose, bord + 0.52 * cote, hauteur + 2.6), Vector3(0.06, 3.8, 0.13), "creme")
			else:
				boite(local(pose, bord, -0.32), Vector3(0.45, 0.66, pas + 0.3), "cadre")
				boite(local(pose, bord, 1.2), Vector3(0.41, 0.13, pas + 0.26), "jaune")
		var tablier := 0.54 if pont else minf(pose.origin.y * 2.0, 0.54)
		if tablier > 0.04:
			boite(local(pose, 0, -0.04 - tablier / 2.0), Vector3(largeur * 2, tablier, pas + 0.19), "cadre")

	var plafonnier := OmniLight3D.new()
	plafonnier.name = "Éclairage" + nom.validate_node_name()
	plafonnier.position = local(repere((debut + fin) / 2.0), 0, hauteur - 0.65).origin
	plafonnier.light_color = Color("#ffe4ac")
	plafonnier.light_energy = 0.62 if pont else 0.88
	plafonnier.omni_range = 13.0
	campus.add_child(plafonnier)

	var seuil := repere(debut)
	enseigne(seuil, nom, hauteur - 0.35, 10.6)
	if pont:
		# La vue p1 est prise depuis le retour au sol, face à la tranche du tablier.
		var milieu := repere(stations[8])
		var tranche := milieu.rotated_local(Vector3.UP, PI / 2.0)
		boite(local(tranche, 0, -0.4, largeur + 0.24), Vector3(25.7, 0.96, 0.45), "sombre")
		plaque(local(tranche, 0, -0.37, largeur + 0.48), "SCIENCES 2   /   SCIENCES 3", 0.95)
		boite(local(tranche, 0, -0.79, largeur + 0.48), Vector3(25.4, 0.12, 0.06), "jaune")
		for cote: float in [-1.0, 1.0]:
			boite(local(milieu, cote * (largeur - 0.15), hauteur + 1.35), Vector3(0.8, 2.7, 17.0), "cadre")
		boite(local(milieu, 0, hauteur + 2.7, 8.0), Vector3(16, 0.4, 1.8), "cadre")
		boite(local(milieu, 0, hauteur + 2.7, -8.0), Vector3(16, 0.4, 1.8), "cadre")


func enseigne(pose: Transform3D, message: String, y: float, largeur: float) -> void:
	boite(local(pose, 0, y, 0.19), Vector3(largeur, 1.22, 0.34), "sombre")
	plaque(local(pose, 0, y, 0.38), message, 0.82)
	boite(local(pose, 0, y - 0.59, 0.39), Vector3(largeur, 0.08, 0.03), "jaune")


func amenager_interieurs() -> void:
	var d_amphi := stations[23]
	for gradin in 4:
		var pose := local(repere(d_amphi), -7.0 - gradin * 0.73, 0.21 + gradin * 0.26)
		boite(pose, Vector3(0.74, 0.45, 9.0), "bois", true)
		for siege in 7:
			boite(local(pose, -0.15, 0.40, (siege - 3) * 1.15), Vector3(0.32, 0.40, 0.74), "rouge")
	var ecran := local(repere(d_amphi + 1.3), 9.7, 2.9).rotated_local(Vector3.UP, -PI / 2)
	boite(ecran, Vector3(7.5, 3.35, 0.14), "cadre")
	plaque(local(ecran, 0, 0, 0.1), "AMPHI S3\nCONTRÔLE DU CAMPUS", 0.66)
	for rang in 6:
		for cote: float in [-1.0, 1.0]:
			var etagere := local(repere(stations[26] + 3.0 + rang * 4.3), cote * 7.65, 0)
			boite(local(etagere, 0, 1.55), Vector3(0.65, 3.1, 3.6), "bois", true)
			for planche in 3:
				var y := 0.45 + planche * 0.86
				boite(local(etagere, -cote * 0.38, y), Vector3(0.32, 0.12, 3.55), "beton")
				for livre in 7:
					var teinte: String = ["livre_rouge", "livre_bleu", "livre_or", "creme"][(livre + rang + planche) % 4]
					boite(local(etagere, -cote * 0.43, y + 0.27, (livre - 3) * 0.48),
						Vector3(0.32, 0.36 + livre % 3 * 0.05, 0.31), teinte)
	barriere(local(repere(stations[5] + 4.0), -5.1, 0))
	barriere(local(repere(stations[10] + 2.0), 5.15, 0))
	barriere(local(repere(stations[27] + 2.0), 5.25, 0))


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
	var vue := repere(stations[19])
	for cote: float in [-1.0, 1.0]:
		for rive: float in [-1.0, 1.0]:
			var aile := local(vue, cote * 14.8, 0.0, rive * 16.8)
			bloc(aile, Vector3(12.4, 17.1, 10.1), "SCIENCES 2" if cote > 0 else "SCIENCES 3", "beton")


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
		for etage in maxi(1, floori((taille.y - 0.9) / 3.05)):
			var y := 2.1 + etage * 3.0
			boite(local(facade, 0, y - 0.91, saillie + 0.14), Vector3(largeur, 0.22, 0.26), "cadre")
			for travee in travees:
				var x := (travee + 0.5) * pas - largeur / 2.0
				boite(local(facade, x, y, saillie + 0.04), Vector3(pas * 0.82, 1.62, 0.1), "cadre")
				boite(local(facade, x, y + 0.05, saillie + 0.10), Vector3(pas * 0.68, 1.34, 0.035), "vitrage")
				if (travee + etage) % 3 != 0:
					boite(local(facade, x, y + 0.58, saillie + 0.13), Vector3(pas * 0.68, 0.23, 0.024), "reflet")
		if face == 0 and not nom.is_empty():
			var p := local(facade, 0, taille.y - 0.93, saillie + 0.14)
			boite(p, Vector3(minf(largeur - 0.5, nom.length() * 0.82 + 1.4), 1.45, 0.22), "sombre")
			plaque(local(p, 0, 0, 0.13), nom, 1.05)


func parc_et_parkings() -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 3182
	for d in range(10, floori(longueur), 6):
		var pose := repere(d)
		if pose.origin.y > 0.15 or dans_section(d, AMPHI) or dans_section(d, BU):
			continue
		for cote: float in [-1.0, 1.0]:
			var p := local(pose, cote * hasard.randf_range(9.4, 16.8), 0)
			# Laisser libre l'embranchement et le passage au pied des façades.
			var proche := piste.curve.get_closest_point(p.origin)
			if Vector2(proche.x - p.origin.x, proche.z - p.origin.z).length() < 9.0:
				continue
			if hasard.randf() < 0.33:
				arbre(Transform3D(Basis.IDENTITY, Vector3(p.origin.x, 0, p.origin.z)), hasard.randf_range(0.75, 1.32))
	for px: float in [151, 191, 233, 273, 312, 352]:
		for cote: float in [-1.0, 1.0]:
			var p := au_plan(px, 522 + (px - 151) * 0.105 + cote * 23.0, 90)
			boite(p, Vector3(12.5, 0.05, 19), "parking")
			for place in 5:
				boite(local(p, 0, 0.04, (place - 2) * 3.15), Vector3(8.9, 0.025, 0.10), "blanc")
			voiture(local(p, 0, 0.03), ["rouge", "bleu", "olive_clair", "pierre"][hasard.randi_range(0, 3)])
	for obstacle: Vector2 in [Vector2(32, -4.65), Vector2(33, 4.65), Vector2(35, -4.65)]:
		var p := local(repere(stations[int(obstacle.x)]), obstacle.y, 0)
		voiture(p.rotated_local(Vector3.UP, deg_to_rad(-12)), "rouge" if obstacle.y < 0 else "bleu")
		balise(local(p, 0, 0, 3.72))
	for i in 5:
		var p := local(repere(stations[34] + (i - 2) * 1.7), 4.85, 0)
		velo(p.rotated_local(Vector3.UP, deg_to_rad(43)), ["bleu", "jaune", "rouge"][i % 3])
	balise(local(repere(stations[34] - 5.7), 5.32, 0))
	for secteur in [32, 33, 34, 35]:
		var place := repere(stations[secteur])
		for cote: float in [-1, 1]:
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
	for cime: Vector3 in [Vector3(-1.1, 3.8, 0.1), Vector3(0.87, 4.31, 0.0), Vector3(-0.2, 5.1, -0.3)]:
		volume("houppier", pose.translated_local(cime * echelle), Vector3(3.28, 4.6, 3.17) * echelle,
			"feuillage" if cime.x < -0.5 else "feuillage_clair")


func voiture(pose: Transform3D, carrosserie: String) -> void:
	boite(local(pose, 0, 0.64), Vector3(2.42, 0.84, 4.5), carrosserie, true)
	boite(local(pose, 0, 1.23, -0.29), Vector3(1.96, 0.67, 2.35), "vitrage")
	boite(local(pose, 0, 1.55, -0.32), Vector3(1.93, 0.17, 2.17), carrosserie)
	for cote: float in [-1.0, 1.0]:
		for essieu: float in [-1.3, 1.3]:
			var roue := local(pose, cote * 1.15, 0.37, essieu).rotated_local(Vector3.FORWARD, PI / 2)
			volume("cylindre", roue, Vector3(0.77, 0.29, 0.77), "sombre")
			volume("cylindre", local(roue, 0, cote * 0.17), Vector3(0.41, 0.06, 0.41), "pierre")
		boite(local(pose, cote * 0.78, 0.77, -2.265), Vector3(0.55, 0.21, 0.04), "lumiere")
		boite(local(pose, cote * 0.78, 0.77, 2.265), Vector3(0.55, 0.21, 0.04), "rouge")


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
	var approche := local(repere(stations[18] + 8.0), 8.3, 0)
	panneau(approche, "↓  SOUS LA PASSERELLE")
	panneau(local(repere(stations[24] + 8.0), -8.0, 0), "↑  BIBLIOTHÈQUE")
	panneau(local(repere(stations[30] + 7.0), -8.2, 0), "↑  S1  /  PARKING")
	panneau(local(repere(stations[32] - 8.0), 8.1, 0), "P  /  VÉLOS")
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
	boite(local(pose, 0, 2.3), Vector3(4.4, 0.82, 0.16), "sombre")
	plaque(local(pose, 0, 2.3, 0.10), message, 0.40, Color(PALETTE.jaune))
