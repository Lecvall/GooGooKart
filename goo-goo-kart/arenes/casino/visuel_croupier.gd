extends Node3D

const CHEMIN_ARBRE := "res://assets/decors/arbre_meme/arbre_meme.glb"
const SEGMENTS_JETON := 32
const NOMBRE_JETONS := 9
const LONGUEUR_RAMURE := 18
const TOUR_RAMURE := 12
const POIGNET := Vector3(0, 3.58, 1.20)

var _piles: Array[MeshInstance3D] = []
var _main := Node3D.new()
var _phalanges: Array[Node3D] = []
var _bouts: Array[Node3D] = []
var _branche := MeshInstance3D.new()
var _tube := ImmediateMesh.new()
var _racine := Vector3.ZERO
var _dernier_poignet := Vector3.INF
var _voyant := Node3D.new()
var _anneau := StandardMaterial3D.new()
var _halo := StandardMaterial3D.new()
var _ovale := SphereMesh.new()


func installer(nombre_piles: int, pose_arbre: Transform3D, rayon: float, hauteur: float) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ovale.radius = 0.5
	_ovale.height = 1.0
	_ovale.radial_segments = 20
	_ovale.rings = 10
	var grenat := _maillage_pile(rayon, hauteur, Color("#a92749"), Color("#ef6678"))
	var canard := _maillage_pile(rayon, hauteur, Color("#145968"), Color("#52b6b5"))
	for i in nombre_piles:
		_piles.append(_maillage(self, grenat if i % 2 == 0 else canard, Vector3.ZERO))
	_installer_arbre(pose_arbre)
	_installer_main()
	_installer_voyant()
	masquer_main()


func poser_pile(i: int, pied: Vector3, visible_pile: bool) -> void:
	_piles[i].position = pied
	_piles[i].visible = visible_pile


func masquer_main() -> void:
	_main.hide()
	_branche.hide()
	_voyant.hide()


func animer_main(pose: Vector3, prise: float, cible: Vector3, signaler: bool, report: bool, temps: float) -> void:
	_main.show()
	_branche.show()
	_main.position = pose
	var direction := _racine - pose
	_main.rotation.y = atan2(direction.x, direction.z)
	for i in _phalanges.size():
		var sens := -1.0 if i == 4 else 1.0
		_phalanges[i].rotation.x = sens * lerpf(1.11, 0.17, prise)
		_bouts[i].rotation.x = sens * lerpf(-0.15, -0.75, prise)
	var poignet := _main.transform * POIGNET
	if not poignet.is_equal_approx(_dernier_poignet):
		_courber_branche(poignet)
		_dernier_poignet = poignet
	_voyant.visible = signaler
	if signaler:
		_voyant.position = cible + Vector3.UP * 0.034
		var pulsation := 0.5 + 0.5 * cos(temps * TAU * 1.8)
		var couleur := Color("#ff655b") if report else Color("#ffcd59")
		_anneau.albedo_color = couleur.lerp(Color("#fff0b0"), 0.46 * pulsation)
		_halo.albedo_color = Color(couleur, 0.13 + pulsation * 0.15)


func _installer_arbre(pose: Transform3D) -> void:
	var croupier := Node3D.new()
	croupier.name = "VenerarbreCroupier"
	croupier.set_meta("audit_exception", "Vénérarbre croupier placé en bordure de piste.")
	add_child(croupier)
	croupier.transform = pose
	croupier.scale *= 1.4
	var modele := load(CHEMIN_ARBRE) as PackedScene
	if modele:
		var arbre := modele.instantiate()
		croupier.add_child(arbre)
		for mesh: MeshInstance3D in arbre.find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var satin := _materiau(Color("#4b1040"))
	var laiton := _materiau(Color("#f4bd66"), 0.42)
	for sens: float in [-1.0, 1.0]:
		var aile := _ellipsoide(croupier, Vector3(sens * 0.34, 1.33, 1.06), Vector3(0.74, 0.41, 0.25), satin)
		aile.rotation.z = sens * 0.22
	_ellipsoide(croupier, Vector3(0.0, 1.33, 1.18), Vector3(0.29, 0.29, 0.20), laiton)
	for y: float in [0.63, 0.94]:
		_ellipsoide(croupier, Vector3(0, y, 0.93), Vector3(0.16, 0.16, 0.15), laiton)
	_racine = croupier.transform * Vector3(1.43, 4.12, 0.06)
	_branche.name = "BrancheArticulee"
	_branche.set_meta("audit_exception", "Branche aérienne animée du croupier.")
	_branche.mesh = _tube
	_branche.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ecorce := StandardMaterial3D.new()
	ecorce.vertex_color_use_as_albedo = true
	ecorce.vertex_color_is_srgb = true
	ecorce.roughness = 0.94
	_branche.material_override = ecorce
	add_child(_branche)


func _courber_branche(poignet: Vector3) -> void:
	var portee := Vector3(poignet.x - _racine.x, 0, poignet.z - _racine.z)
	var axe := portee.normalized()
	var coude := _racine + axe * minf(portee.length() * 0.28, 12.0) + Vector3.UP * 7.5
	var poing := poignet - axe * minf(portee.length() * 0.20, 7.0) + Vector3.UP * 4.2
	var cote := axe.cross(Vector3.UP).normalized() if not axe.is_zero_approx() else Vector3.RIGHT
	_tube.clear_surfaces()
	_tube.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var centre := _racine
	var normale := _racine.bezier_derivative(coude, poing, poignet, 0.0).normalized().cross(cote)
	for i in LONGUEUR_RAMURE:
		var t := float(i + 1) / LONGUEUR_RAMURE
		var suivant := _racine.bezier_interpolate(coude, poing, poignet, t)
		var tangente := _racine.bezier_derivative(coude, poing, poignet, t).normalized()
		var transversal := tangente.cross(cote)
		var r1 := lerpf(0.67, 0.31, float(i) / LONGUEUR_RAMURE)
		var r2 := lerpf(0.67, 0.31, t)
		for j in TOUR_RAMURE:
			var angle1 := TAU * j / TOUR_RAMURE
			var angle2 := TAU * (j + 1) / TOUR_RAMURE
			var a := cote * cos(angle1) + normale * sin(angle1)
			var b := cote * cos(angle2) + normale * sin(angle2)
			var c := cote * cos(angle2) + transversal * sin(angle2)
			var d := cote * cos(angle1) + transversal * sin(angle1)
			var veinure := 0.24 + 0.24 * sin(j * 2.43 + t * 1.8)
			_tube.surface_set_color(Color("#694333").lerp(Color("#b98b59"), veinure))
			_sommet_branche(centre, a, r1)
			_sommet_branche(suivant, d, r2)
			_sommet_branche(centre, b, r1)
			_sommet_branche(centre, b, r1)
			_sommet_branche(suivant, d, r2)
			_sommet_branche(suivant, c, r2)
		centre = suivant
		normale = transversal
	_tube.surface_end()


func _sommet_branche(centre: Vector3, normale: Vector3, rayon: float) -> void:
	_tube.surface_set_normal(normale)
	_tube.surface_add_vertex(centre + normale * rayon)


func _installer_main() -> void:
	_main.name = "MainGantee"
	_main.set_meta("audit_exception", "Gant animé du croupier au-dessus de la piste.")
	add_child(_main)
	var ivoire := _materiau(Color("#efd8b2"))
	var couture := _materiau(Color("#c89277"))
	var manchette := _materiau(Color("#4b1040"))
	var ornement := _materiau(Color("#f8c56d"), 0.45)
	_ellipsoide(_main, Vector3(0, 2.51, 0.02), Vector3(2.07, 0.80, 2.15), ivoire)
	_ellipsoide(_main, Vector3(-0.77, 2.40, 0.57), Vector3(0.86, 0.70, 0.93), ivoire)
	_ellipsoide(_main, Vector3(0, 2.84, 0.62), Vector3(1.26, 0.87, 1.40), ivoire)
	for x: float in [-0.39, 0.0, 0.39]:
		_ellipsoide(_main, Vector3(x, 2.9, -0.30), Vector3(0.045, 0.04, 0.64), couture)
	_manchette(Vector3(0, 3.24, 0.96), 0.59, 0.50, manchette)
	_manchette(Vector3(0, 3.45, 1.10), 0.59, 0.075, ornement)
	_manchette(Vector3(0, 3.58, 1.20), 0.53, 0.28, manchette)
	_ellipsoide(_main, Vector3(0.44, 3.38, 0.75), Vector3(0.21, 0.21, 0.17), ornement)
	_doigt(Vector3(-0.75, 2.47, -0.82), 0.52, 0.52, 0.24, 0.10, ivoire)
	_doigt(Vector3(-0.25, 2.48, -1.04), 0.61, 0.57, 0.25, 0.03, ivoire)
	_doigt(Vector3(0.25, 2.48, -1.04), 0.62, 0.58, 0.25, -0.03, ivoire)
	_doigt(Vector3(0.73, 2.46, -0.80), 0.52, 0.49, 0.23, -0.11, ivoire)
	_doigt(Vector3(-0.88, 2.39, 0.82), 0.55, 0.55, 0.27, -0.62, ivoire)


func _manchette(pose: Vector3, rayon: float, hauteur: float, mat: Material) -> void:
	var cercle := CylinderMesh.new()
	cercle.top_radius = rayon
	cercle.bottom_radius = rayon
	cercle.height = hauteur
	cercle.radial_segments = 24
	cercle.rings = 0
	_maillage(_main, cercle, pose, mat).rotation.x = 0.56


func _doigt(pose: Vector3, longueur: float, bout: float, rayon: float, angle: float, mat: Material) -> void:
	var base := Node3D.new()
	_main.add_child(base)
	base.position = pose
	base.rotation.y = angle
	var phalange := Node3D.new()
	base.add_child(phalange)
	_ellipsoide(phalange, Vector3.DOWN * longueur * 0.5, Vector3(2.0 * rayon, longueur + rayon * 1.65, 2.0 * rayon), mat)
	var extremite := Node3D.new()
	phalange.add_child(extremite)
	extremite.position.y = -longueur
	_ellipsoide(extremite, Vector3.DOWN * bout * 0.44, Vector3(1.8 * rayon, bout + rayon * 1.3, 1.9 * rayon), mat)
	_phalanges.append(phalange)
	_bouts.append(extremite)


func _installer_voyant() -> void:
	_voyant.name = "CaseAnnoncee"
	_voyant.set_meta("audit_exception", "Marquage lumineux au ras du sol.")
	add_child(_voyant)
	_anneau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var bord := TorusMesh.new()
	bord.inner_radius = 1.33
	bord.outer_radius = 1.45
	bord.rings = 48
	bord.ring_segments = 8
	var cercle := _maillage(_voyant, bord, Vector3.UP * 0.04, _anneau)
	cercle.scale.y = 0.35
	cercle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var disque := CylinderMesh.new()
	disque.top_radius = 1.36
	disque.bottom_radius = 1.36
	disque.height = 0.012
	disque.radial_segments = 48
	disque.rings = 0
	_maillage(_voyant, disque, Vector3.ZERO, _halo).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var segment := BoxMesh.new()
	segment.size = Vector3(0.10, 0.018, 0.34)
	for i in 4:
		var axe := Basis(Vector3.UP, i * PI * 0.5)
		for sens: float in [-1.0, 1.0]:
			var chevron := _maillage(_voyant, segment, axe * Vector3(sens * 0.12, 0.04, 1.75), _anneau)
			chevron.rotation.y = i * PI * 0.5 + sens * 0.61
			chevron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _materiau(couleur: Color, metal := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = couleur
	mat.metallic = metal
	return mat


func _maillage(parent: Node3D, mesh: Mesh, pose: Vector3, mat: Material = null) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	parent.add_child(instance)
	instance.position = pose
	return instance


func _ellipsoide(parent: Node3D, pose: Vector3, dimensions: Vector3, mat: Material) -> MeshInstance3D:
	var instance := _maillage(parent, _ovale, pose, mat)
	instance.scale = dimensions
	return instance


func _maillage_pile(rayon: float, hauteur: float, fonce: Color, clair: Color) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.62
	surface.set_material(mat)
	var creme := Color("#ffdf9a")
	var epaisseur := hauteur / NOMBRE_JETONS
	var chanfrein := rayon - 0.045
	_bande(surface, 0.0, 0.0, chanfrein, 0.0, 0.0, fonce, fonce)
	for i in NOMBRE_JETONS:
		var y := i * epaisseur
		var haut := y + epaisseur
		var rotation_jeton := i * 0.12
		_bande(surface, chanfrein, y, rayon - 0.03, y + 0.02, rotation_jeton, fonce.darkened(0.47), fonce)
		_bande(surface, rayon - 0.03, y + 0.02, rayon, y + 0.046, rotation_jeton, fonce, creme)
		_bande(surface, rayon, y + 0.046, rayon, haut - 0.036, rotation_jeton, clair, creme)
		_bande(surface, rayon, haut - 0.036, chanfrein, haut, rotation_jeton, fonce, creme)
	var rotation_dessus := (NOMBRE_JETONS - 1) * 0.12
	_bande(surface, chanfrein, hauteur, 0.91, hauteur, rotation_dessus, fonce, creme)
	_bande(surface, 0.91, hauteur, 0.85, hauteur, 0.0, creme, creme)
	_bande(surface, 0.85, hauteur, 0.73, hauteur, 0.0, fonce, fonce)
	_bande(surface, 0.73, hauteur, 0.69, hauteur, 0.0, creme, creme)
	_bande(surface, 0.69, hauteur, 0.0, hauteur, 0.0, clair, clair)
	var dessus := hauteur + 0.001
	var gauche := Vector3(-0.33, dessus, 0)
	var droite := Vector3(0.33, dessus, 0)
	_triangle(surface, gauche, droite, Vector3(0, dessus, 0.50), creme)
	_triangle(surface, droite, gauche, Vector3(0, dessus, -0.50), creme)
	surface.generate_normals()
	surface.index()
	return surface.commit()


func _bande(surface: SurfaceTool, r1: float, y1: float, r2: float, y2: float,
		rotation_segment: float, fond: Color, incrustation: Color) -> void:
	for i in SEGMENTS_JETON:
		var angle := rotation_segment + TAU * i / SEGMENTS_JETON
		var suivant := angle + TAU / SEGMENTS_JETON
		var a := Vector3(cos(angle) * r1, y1, sin(angle) * r1)
		var b := Vector3(cos(suivant) * r1, y1, sin(suivant) * r1)
		var c := Vector3(cos(suivant) * r2, y2, sin(suivant) * r2)
		var d := Vector3(cos(angle) * r2, y2, sin(angle) * r2)
		var couleur := incrustation if i % 4 == 0 else fond
		if r1 > 0.0:
			_triangle(surface, a, b, c, couleur)
		if r2 > 0.0:
			_triangle(surface, a, c, d, couleur)


func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, couleur: Color) -> void:
	surface.set_color(couleur)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
