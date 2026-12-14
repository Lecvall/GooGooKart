extends MeshInstance3D
## Cercle découpé là où le terrain s'arrête, projeté sur le relief réel.

var dessin := ImmediateMesh.new()

func _init(teinte := Color("#ffd451")) -> void:
	mesh = dessin
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = teinte
	material_override = mat

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY

func actualiser(centre: Vector3, rayon: float, axe := Vector3.UP) -> void:
	dessin.clear_surfaces()
	var espace := get_world_3d().direct_space_state
	var sol := preload("res://partie/pose_sol.gd").sonder(espace, centre, 1, 12, axe)
	if sol.is_empty():
		return
	centre = sol.position
	var base := preload("res://partie/pose_sol.gd").orientation(axe)
	var points: Array[Dictionary] = []
	for i in 49:
		var angle := TAU * i / 48
		var point := centre + base * Vector3(cos(angle), 0, sin(angle)) * rayon
		# Suivre le plan du sol puis le relief proche, sans dessiner sur un étage inférieur.
		point -= axe * sol.normal.dot(point - centre) / sol.normal.dot(axe)
		var contact := preload("res://partie/pose_sol.gd").sonder(espace, point, .8, .8, axe)
		points.append(contact)
	var commence := false
	for i in 48:
		if points[i].is_empty() or points[i + 1].is_empty():
			continue
		var a: Vector3 = points[i].position
		var b: Vector3 = points[i + 1].position
		# Ne jamais relier deux étages ou les deux côtés d'une rupture.
		if a.distance_to(b) > rayon * .36 or absf((a - centre).dot(axe)) > rayon * 1.5:
			continue
		if not commence:
			dessin.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			commence = true
		var largeur := (b - a).cross(points[i].normal).normalized() * .06
		a += points[i].normal * .055
		b += points[i + 1].normal * .055
		for sommet in [a - largeur, b - largeur, a + largeur, a + largeur, b - largeur, b + largeur]:
			dessin.surface_add_vertex(sommet)
	if commence:
		dessin.surface_end()
