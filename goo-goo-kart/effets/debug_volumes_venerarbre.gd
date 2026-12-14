extends MeshInstance3D

const Volumes := preload("res://partie/volumes_venerarbre.gd")
var lignes := ImmediateMesh.new()
var materiau := StandardMaterial3D.new()

func _init() -> void:
	mesh = lignes
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	materiau.vertex_color_use_as_albedo = true
	materiau.no_depth_test = true
	materiau.render_priority = 10

func commencer() -> void:
	lignes.clear_surfaces()
	lignes.surface_begin(Mesh.PRIMITIVE_LINES, materiau)

func ajouter(pose: Transform3D, pilote: String, pieton: bool) -> void:
	if not pieton:
		for boite in Volumes.boites(pilote):
			lignes.surface_set_color(Color.CYAN if boite == Volumes.CHASSIS else Color.YELLOW)
			for i in 8:
				for bit in [1, 2, 4]:
					if not (i & bit):
						lignes.surface_add_vertex(pose * boite.get_endpoint(i))
						lignes.surface_add_vertex(pose * boite.get_endpoint(i | bit))
		return
	lignes.surface_set_color(Color.GREEN_YELLOW)
	var rayon: float = Volumes.RAYONS.get(pilote, Volumes.RAYONS.googoo)
	for sens in [-1, 1]:
		var y := Volumes.BAS if sens < 0 else Volumes.HAUT
		for i in 32:
			for j in [i, i + 1]:
				lignes.surface_add_vertex(pose * (Vector3.UP * y + Vector3.RIGHT.rotated(Vector3.UP, j * TAU / 32) * rayon))
		for i in 8:
			var axe := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8) * rayon
			lignes.surface_add_vertex(pose * (Vector3.UP * (Volumes.HAUT + Volumes.BAS) * .5 + axe))
			lignes.surface_add_vertex(pose * (Vector3.UP * y + axe))
			for j in 8:
				for k in [j, j + 1]:
					var a: float = k * PI / 16
					lignes.surface_add_vertex(pose * (Vector3.UP * (y + sens * Volumes.CALOTTE * sin(a)) + axe * cos(a)))

func terminer() -> void:
	lignes.surface_end()
