extends Node3D
## Décor autonome. Une courbe parente remplace le huit utilisé en aperçu.

const SHADER_INGREDIENT := preload("res://modes/course/voie_lardon/decor_ingredient.gdshader")
const SHADER_PLANETE := preload("res://modes/course/voie_lardon/decor_planete.gdshader")
const DEMI_CHAUSSEE := 10.0 # Chaussée et épaules.
const MARGE_CHAUSSEE := 5.0
const DERIVE := 1.65

@export var installer_ciel := true
@export var panorama_nebuleuse: Texture2D

class Flotteur:
	var origine: Vector3
	var derive: Vector3
	var orientation: Basis
	var axe: Vector3
	var taille: float
	var phase: float
	var vitesse: float

var _lardons: Array[Flotteur] = []
var _sauce: Array[Flotteur] = []
var _lot_lardons: MultiMesh
var _lot_sauce: MultiMesh
var _temps := 0.0


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("dedicated_server") \
			or "--serveur" in OS.get_cmdline_user_args():
		set_process(false)
		return

	var chemin := get_parent() as Path3D
	var courbe := chemin.curve if chemin else null
	if courbe == null or courbe.get_baked_length() < 1.0:
		courbe = _courbe_apercu()
	if installer_ciel:
		_ajouter_ciel()
	_distribuer_ingredients(courbe)
	_ajouter_planetes(courbe)
	_actualiser_lot(_lot_lardons, _lardons)
	_actualiser_lot(_lot_sauce, _sauce)


func _process(delta: float) -> void:
	_temps += delta
	_actualiser_lot(_lot_lardons, _lardons)
	_actualiser_lot(_lot_sauce, _sauce)


func _ajouter_ciel() -> void:
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = panorama_nebuleuse
	var ciel := Sky.new()
	ciel.sky_material = panorama
	ciel.radiance_size = Sky.RADIANCE_SIZE_32
	ciel.process_mode = Sky.PROCESS_MODE_QUALITY
	var environnement := Environment.new()
	environnement.background_mode = Environment.BG_SKY
	environnement.sky = ciel
	environnement.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environnement.ambient_light_color = Color(0.65, 0.69, 0.93)
	environnement.ambient_light_energy = 0.48
	var monde := WorldEnvironment.new()
	monde.name = "Nebuleuse"
	monde.environment = environnement
	add_child(monde)


func _courbe_apercu() -> Curve3D:
	var courbe := Curve3D.new()
	for i in range(65):
		var angle := TAU * float(i) / 64.0
		courbe.add_point(Vector3(
			94.0 * sin(angle), 14.0 * cos(angle) + 8.0 * sin(3.0 * angle),
			51.0 * sin(2.0 * angle)))
		courbe.set_point_tilt(i, 0.65 * sin(2.0 * angle))
	return courbe


func _distribuer_ingredients(courbe: Curve3D) -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 923717
	var longueur := courbe.get_baked_length()
	var stations := clampi(roundi(longueur / 25.0), 11, 34)
	for i in stations:
		var cote := 1.0 if i % 2 == 0 else -1.0
		var distance := longueur * (float(i) + 0.28) / stations
		var repere := courbe.sample_baked_with_rotation(distance, false, courbe.up_vector_enabled)
		var taille := hasard.randf_range(3.0, 5.1)
		# Quelques gros lardons servent de repères et les satellites donnent l'échelle.
		if i % 5 == 0:
			taille *= 1.35
		var jet := repere.basis.x * cote * hasard.randf_range(19.0, 28.0)
		jet += repere.basis.y * hasard.randf_range(-6.0, 12.0)
		var centre := _poser(_lardons, courbe, repere.origin, jet, taille, hasard)
		if i % 2 == 0:
			var compagnon := centre + repere.basis * Vector3(cote * 6.0, -4.5, 5.5)
			_poser(_lardons, courbe, repere.origin, compagnon - repere.origin, taille * 0.35, hasard)

		var jet_sauce := -repere.basis.x * cote * hasard.randf_range(19.0, 28.0)
		jet_sauce += repere.basis.y * hasard.randf_range(-11.0, 11.0) + repere.basis.z * 7.0
		var taille_sauce := hasard.randf_range(3.2, 5.5)
		var sauce := _poser(_sauce, courbe, repere.origin, jet_sauce, taille_sauce, hasard)
		var goutte := sauce + repere.basis * Vector3(-cote * 4.5, 3.0, -6.0)
		_poser(_sauce, courbe, repere.origin, goutte - repere.origin, taille_sauce * 0.37, hasard)

	var mat_lardons := ShaderMaterial.new()
	mat_lardons.shader = SHADER_INGREDIENT
	var mat_sauce := ShaderMaterial.new()
	mat_sauce.shader = SHADER_INGREDIENT
	mat_sauce.set_shader_parameter("sauce", true)
	_lot_lardons = _creer_lot("Lardons", _maillage_lardon(), mat_lardons, _lardons)
	_lot_sauce = _creer_lot("SauceCarbonara", _maillage_sauce(), mat_sauce, _sauce)


func _poser(lot: Array[Flotteur], courbe: Curve3D, origine: Vector3, jet: Vector3,
		taille: float, hasard: RandomNumberGenerator) -> Vector3:
	# La borne comprend tout le volume, son animation et les autres branches du huit.
	var rayon := taille * 1.3 + DERIVE
	var distance_libre := DEMI_CHAUSSEE + MARGE_CHAUSSEE + rayon
	var direction := jet.normalized()
	var centre := origine + jet
	while centre.distance_to(courbe.get_closest_point(centre)) < distance_libre:
		centre += direction * 4.0
	var objet := Flotteur.new()
	objet.origine = centre
	objet.derive = hasard.randf_range(0.65, DERIVE) * direction.cross(Vector3.UP).normalized()
	objet.orientation = Basis.from_euler(Vector3(
		hasard.randf_range(-0.65, 0.65), hasard.randf_range(-PI, PI),
		hasard.randf_range(-0.70, 0.70)))
	objet.axe = Vector3(0.4, 1.0, 0.6).normalized()
	objet.taille = taille
	objet.phase = hasard.randf_range(0.0, TAU)
	objet.vitesse = hasard.randf_range(0.08, 0.19)
	lot.append(objet)
	return centre


func _creer_lot(nom: String, mesh: Mesh, materiau: Material, objets: Array[Flotteur]) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = objets.size()
	var limites := AABB(objets[0].origine, Vector3.ZERO)
	for objet in objets:
		var rayon := Vector3.ONE * (objet.taille * 1.3 + DERIVE)
		limites = limites.expand(objet.origine - rayon).expand(objet.origine + rayon)
	multimesh.custom_aabb = limites
	var affichage := MultiMeshInstance3D.new()
	affichage.name = nom
	affichage.multimesh = multimesh
	affichage.material_override = materiau
	affichage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	affichage.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(affichage)
	return multimesh


func _actualiser_lot(multimesh: MultiMesh, objets: Array[Flotteur]) -> void:
	for i in objets.size():
		var objet := objets[i]
		var angle := _temps * objet.vitesse
		var position_locale := objet.origine + objet.derive * sin(angle * 2.0 + objet.phase)
		var rotation_locale := objet.orientation * Basis(objet.axe, angle)
		multimesh.set_instance_transform(i, Transform3D(rotation_locale.scaled(
			Vector3.ONE * objet.taille), position_locale))


func _maillage_lardon() -> ArrayMesh:
	var boite := BoxMesh.new()
	boite.size = Vector3(2.0, 0.94, 1.12)
	boite.subdivide_width = 11
	boite.subdivide_height = 7
	boite.subdivide_depth = 7
	var tableaux := boite.get_mesh_arrays()
	var sommets: PackedVector3Array = tableaux[Mesh.ARRAY_VERTEX]
	var normales: PackedVector3Array = tableaux[Mesh.ARRAY_NORMAL]
	var coeur := boite.size * 0.5 - Vector3.ONE * 0.18
	for i in sommets.size():
		var appui := sommets[i].clamp(-coeur, coeur)
		normales[i] = (sommets[i] - appui).normalized()
		var p := appui + normales[i] * 0.18
		p.y += 0.028 * sin(p.x * 13.0 + p.z * 5.0) + 0.014 * sin(p.z * 19.0)
		sommets[i] = p
	return _maillage_deforme(tableaux, sommets, normales)


func _maillage_sauce() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 22
	sphere.rings = 11
	var tableaux := sphere.get_mesh_arrays()
	var sommets: PackedVector3Array = tableaux[Mesh.ARRAY_VERTEX]
	var normales: PackedVector3Array = tableaux[Mesh.ARRAY_NORMAL]
	for i in sommets.size():
		var p := sommets[i]
		var tangent := p.cross(Vector3.UP if absf(p.y) < 0.9 else Vector3.RIGHT).normalized()
		var bitangent := p.cross(tangent)
		var ici := _courber_sauce(p)
		var dp := _courber_sauce((p + 0.005 * tangent).normalized()) - ici
		var dq := _courber_sauce((p + 0.005 * bitangent).normalized()) - ici
		normales[i] = dp.cross(dq).normalized()
		sommets[i] = ici
	return _maillage_deforme(tableaux, sommets, normales)


func _courber_sauce(p: Vector3) -> Vector3:
	var epaisseur := 0.46 + p.x * 0.23 + 0.09 * sin(p.x * 6.5)
	return Vector3(
		p.x * 1.12,
		p.y * epaisseur + 0.48 * p.x * p.x - 0.15,
		p.z * epaisseur * 1.12 + 0.10 * sin(p.x * 4.0))


func _maillage_deforme(tableaux: Array, sommets: PackedVector3Array,
		normales: PackedVector3Array) -> ArrayMesh:
	tableaux[Mesh.ARRAY_VERTEX] = sommets
	tableaux[Mesh.ARRAY_NORMAL] = normales
	tableaux[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tableaux)
	return mesh


func _ajouter_planetes(courbe: Curve3D) -> void:
	var limites := AABB(courbe.get_point_position(0), Vector3.ZERO)
	for point in courbe.get_baked_points():
		limites = limites.expand(point)
	var centre := limites.get_center()
	var rayon := maxf(limites.size.length() * 0.5, 70.0)
	var sphere := SphereMesh.new()
	sphere.radial_segments = 40
	sphere.rings = 22

	var orange := _planete("GeanteMandarine", sphere,
		centre + Vector3(0.97, 0.43, -0.78) * rayon * 1.85, rayon * 0.25,
		Color("#ffc26c"), Color("#d7503d"), 0.2)
	orange.rotation_degrees = Vector3(25.0, -20.0, -22.0)
	_anneaux(orange)
	_planete("GeanteGlacee", sphere, centre + Vector3(-1.0, -0.64, 0.59) * rayon * 2.0,
		rayon * 0.33, Color("#6fe8df"), Color("#3655ba"), 0.92)
	_planete("LuneMauve", sphere, centre + Vector3(-0.44, 1.05, 0.89) * rayon * 1.68,
		rayon * 0.125, Color("#ffbbf0"), Color("#71359f"), 0.52)


func _planete(nom: String, sphere: SphereMesh, centre: Vector3, rayon: float,
		clair: Color, sombre: Color, bandes: float) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_PLANETE
	mat.set_shader_parameter("couleur_claire", clair)
	mat.set_shader_parameter("couleur_sombre", sombre)
	mat.set_shader_parameter("bandes", bandes)
	var planete := MeshInstance3D.new()
	planete.name = nom
	planete.mesh = sphere
	planete.material_override = mat
	planete.position = centre
	planete.scale = Vector3(2.0, 1.88, 2.0) * rayon
	planete.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(planete)
	return planete


func _anneaux(planete: MeshInstance3D) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	outil.set_material(mat)
	var rayons := [Vector2(0.64, 0.70), Vector2(0.73, 0.80), Vector2(0.83, 0.84)]
	var couleurs := [Color("#4ac5d9"), Color("#95f8ed"), Color("#62a1cd")]
	for i in rayons.size():
		var bande: Vector2 = rayons[i]
		for secteur in 64:
			var a := TAU * float(secteur) / 64.0
			var b := TAU * float(secteur + 1) / 64.0
			var debut := Vector3(cos(a), 0.0, sin(a))
			var fin := Vector3(cos(b), 0.0, sin(b))
			var teinte: Color = couleurs[i]
			outil.set_color(teinte.darkened(0.32 + 0.27 * cos(a)))
			outil.add_vertex(debut * bande.x)
			outil.add_vertex(debut * bande.y)
			outil.add_vertex(fin * bande.y)
			outil.add_vertex(debut * bande.x)
			outil.add_vertex(fin * bande.y)
			outil.add_vertex(fin * bande.x)
	var anneaux := MeshInstance3D.new()
	anneaux.name = "Anneaux"
	anneaux.mesh = outil.commit()
	anneaux.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	planete.add_child(anneaux)
