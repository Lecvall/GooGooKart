@tool
extends MeshInstance3D

# Ruban visuel sur le plateau de collision plat de la démonstration.
func _ready() -> void:
	get_parent().get_parent().reperes_generes.connect(reconstruire)

func reconstruire() -> void:
	var piste = get_parent().get_parent()
	if not piste.curve or piste.curve.get_baked_length() < 1:
		return
	var route := ImmediateMesh.new()
	var surface := StandardMaterial3D.new()
	surface.albedo_color = Color(0.13,0.16,0.21)
	route.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,surface)
	var longueur: float = piste.curve.get_baked_length()
	var pas := ceili(longueur)
	for i in pas+1:
		var pose: Transform3D = piste.repere(i*longueur/pas)
		for cote in [1,-1]:
			route.surface_set_normal(Vector3.UP)
			route.surface_add_vertex(pose * Vector3(cote*piste.largeur/2,-0.01,0))
	route.surface_end()
	mesh = route
