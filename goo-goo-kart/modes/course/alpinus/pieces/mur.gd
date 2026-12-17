@tool
extends "res://modes/course/alpinus/pieces/piece.gd"

## Les murs en dévers conservent le profil local de la chaussée.
@export_storage var profil := PackedVector3Array()
@export_range(1, 150, 0.1, "suffix:m") var rayon := 10.0:
	set(v):
		rayon = v
		_actualiser()
## Zéro donne une ligne droite. L’arc part de +X vers +Z.
@export_range(0, 360, 0.5, "degrees") var angle := 90.0:
	set(v):
		angle = v
		_actualiser()
@export_range(0.5, 200, 0.1, "suffix:m") var longueur := 12.0:
	set(v):
		longueur = v
		_actualiser()
@export_range(0.05, 12, 0.05, "suffix:m") var hauteur := 1.3:
	set(v):
		hauteur = v
		_actualiser()
@export var interieur := false:
	set(v):
		interieur = v
		_actualiser()
@export var rose := false:
	set(v):
		rose = v
		_actualiser()
## Prolongement invisible pour retenir le kart lors d’un saut.
@export_range(0, 5, 0.05, "suffix:m") var protection := 2.35:
	set(v):
		protection = v
		_actualiser()

var faces := PackedVector3Array()

func _validate_property(p: Dictionary) -> void:
	super(p)
	if (not profil.is_empty() and p.name in ["rayon", "angle", "longueur", "interieur"]
			or angle > 0 and p.name == "longueur" or angle == 0 and p.name == "rayon"):
		p.usage &= ~PROPERTY_USAGE_EDITOR

func _ready() -> void:
	_actualiser()
	collision_autonome()

func _actualiser() -> void:
	if not is_node_ready():
		return
	notify_property_list_changed()
	var points := profil
	if points.is_empty():
		points = PackedVector3Array()
		# Limiter la flèche à 4 cm, même pour un grand rayon.
		var pas := minf(6.0, rad_to_deg(2 * acos(1 - 0.04 / rayon)))
		var n := maxi(1, ceili(angle / pas))
		for i in n + 1:
			var a := deg_to_rad(angle * i / n)
			points.append(Vector3(cos(a), 0, sin(a)) * rayon if angle else Vector3(0, 0, longueur * (i - 0.5)))
	var corps := SurfaceTool.new()
	var neon := SurfaceTool.new()
	corps.begin(Mesh.PRIMITIVE_TRIANGLES)
	neon.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sol := modele_local("Sol 0")
	corps.set_material(sol.surface_get_material(0))
	neon.set_material(sol.surface_get_material(1))
	faces.clear()
	var haut := Vector3.UP * hauteur
	var bas := Vector3.DOWN * 1.2
	var garde := haut + Vector3.UP * protection
	var precedent := Vector3.ZERO
	for i in points.size():
		var direction := points[mini(i + 1, points.size()-1)] - points[maxi(i-1, 0)]
		var bord := Vector3.UP.cross(direction).normalized() * (-1 if interieur else 1)
		if profil.is_empty() and angle > 0:
			bord = points[i].normalized() * (-1 if interieur else 1)
		if i:
			var a := points[i-1]
			var b := points[i]
			var c := a + precedent * 0.65
			var d := b + bord * 0.65
			_bande(corps, a+bas, a+haut, b+bas, b+haut, "26204b")
			_bande(corps, a+haut, c+haut, b+haut, d+haut, "753cdd")
			_bande(corps, c+haut, c+bas, d+haut, d+bas, "15112e")
			var u := a - precedent * 0.025
			var v := b - bord * 0.025
			_bande(neon, u+haut*.62, u+haut*.885, v+haut*.62, v+haut*.885, "ff359e" if rose else "39fbff")
			# Un ruban continu, sans cloison transversale entre deux sections.
			faces.append_array([a+bas, b+garde, a+garde, a+bas, b+bas, b+garde])
			faces.append_array([c+garde, d+bas, c+bas, c+garde, d+garde, d+bas])
			faces.append_array([a+garde, d+garde, c+garde, a+garde, b+garde, d+garde])
		precedent = bord
	corps.generate_normals()
	neon.generate_normals()
	corps.index()
	neon.index()
	mesh = neon.commit(corps.commit())
	if Engine.is_editor_hint() and has_node("ApercuCollisions"):
		var forme := ConcavePolygonShape3D.new()
		forme.set_faces(faces)
		$ApercuCollisions.mesh = forme.get_debug_mesh()

func _bande(outil: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, teinte: String) -> void:
	outil.set_color(Color(teinte).srgb_to_linear())
	for p in [a, d, b, a, c, d]:
		outil.add_vertex(p)

func faces_collision() -> PackedVector3Array:
	return faces
