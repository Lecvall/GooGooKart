## Base des pilotes sculptés en formes simples (voir modele_hmigo.gd et modele_googoo.gd).
## Les formes sont fondues en un maillage par matériau pour limiter les appels de dessin.
extends Node3D

## Le menu et les karts réutilisent les mêmes surfaces. Chaque pilote garde
## ses propres nœuds animés et ses éventuelles surcharges de matériaux.
static var _sculptures := {}

## Tableaux de sommets en cours d'assemblage, par teinte.
var _lots := {}


func _init() -> void:
	var tete := Node3D.new()
	tete.name = "Head"
	tete.position.y = 0.42
	add_child(tete)
	var cle: String = get_script().resource_path
	# Le circuit des menus n’a pas de tête et retouche ses matériaux : il se sculpte à chaque fois.
	if not _sculptures.get(cle, {}).has(&"tete"):
		_sculpter(tete)
		return
	_poser(self, _sculptures[cle][&"buste"])
	_poser(tete, _sculptures[cle][&"tete"])


## À redéfinir : assembler les formes, puis les fondre dans le pilote et dans sa tête.
func _sculpter(_tete: Node3D) -> void:
	pass


func _bille(teinte: String, centre: Vector3, rayons: Vector3, repere := Transform3D.IDENTITY) -> void:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	var grosse := maxf(rayons.x, rayons.y) > 0.1
	m.radial_segments = 20 if grosse else 12
	m.rings = 10 if grosse else 6
	_ajouter(teinte, m, repere * Transform3D(Basis.from_scale(rayons), centre))


func _tronc(teinte: String, a: Vector3, b: Vector3, rayon_a: float, rayon_b: float, repere := Transform3D.IDENTITY) -> void:
	var m := CylinderMesh.new()
	m.bottom_radius = rayon_a
	m.top_radius = rayon_b
	m.height = a.distance_to(b)
	m.radial_segments = 16 if rayon_a > 0.05 else 8
	m.rings = 0
	var base := Basis(Quaternion(Vector3.UP, a.direction_to(b)))
	_ajouter(teinte, m, repere * Transform3D(base, (a + b) / 2))


## Un tronc aux deux bouts arrondis.
func _membre(teinte: String, a: Vector3, b: Vector3, rayon_a: float, rayon_b: float, repere := Transform3D.IDENTITY) -> void:
	_tronc(teinte, a, b, rayon_a, rayon_b, repere)
	_bille(teinte, a, Vector3.ONE * rayon_a, repere)
	_bille(teinte, b, Vector3.ONE * rayon_b, repere)


func _tube(teinte: String, points: Array[Vector3], rayon: float, repere: Transform3D) -> void:
	for i in points.size() - 1:
		_tronc(teinte, points[i], points[i + 1], rayon, rayon, repere)


func _ajouter(teinte: String, mesh: PrimitiveMesh, repere: Transform3D) -> void:
	if not _lots.has(teinte):
		_lots[teinte] = [PackedVector3Array(), PackedVector3Array(), PackedInt32Array()]
	var lot: Array = _lots[teinte]
	var source := mesh.get_mesh_arrays()
	var debut: int = lot[0].size()
	lot[0].append_array(repere * (source[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	# Une forme étirée exige l'inverse transposée pour garder des normales justes.
	var normales := Transform3D(repere.basis.inverse().transposed(), Vector3.ZERO)
	lot[1].append_array(normales * (source[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	for indice: int in source[Mesh.ARRAY_INDEX]:
		lot[2].append(debut + indice)


## `teintes` donne la couleur de chaque matériau, `rugosites` ceux qui ne sont pas mats.
func _fondre(parent: Node3D, teintes: Dictionary, rugosites := {}) -> void:
	var mesh := ArrayMesh.new()
	for teinte: String in _lots:
		var tableaux := []
		tableaux.resize(Mesh.ARRAY_MAX)
		tableaux[Mesh.ARRAY_VERTEX] = _lots[teinte][0]
		tableaux[Mesh.ARRAY_NORMAL] = _lots[teinte][1]
		tableaux[Mesh.ARRAY_INDEX] = _lots[teinte][2]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tableaux)
		var mat := StandardMaterial3D.new()
		mat.resource_name = teinte
		mat.roughness = rugosites.get(teinte, 0.6)
		mat.albedo_color = Color(teintes[teinte])
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	_lots.clear()
	var cle: String = get_script().resource_path
	if not _sculptures.has(cle):
		_sculptures[cle] = {}
	_sculptures[cle][&"buste" if parent == self else &"tete"] = mesh
	_poser(parent, mesh)

func _poser(parent: Node3D, mesh: ArrayMesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	parent.add_child(mi)
