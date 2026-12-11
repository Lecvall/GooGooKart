extends Node3D
## Arc et empreintes créés uniquement sur le pair du tireur pendant le maintien.

const FORMES := preload("res://partie/formes_pouvoirs.gd")
const ZONE := preload("res://effets/zone_sol.gd")
var dessin := ImmediateMesh.new()
var cercles: Array[MeshInstance3D] = []
var prochaine_image := 0
var consigne := Label3D.new()

func _ready() -> void:
	var arc := MeshInstance3D.new()
	arc.mesh = dessin
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#ffd451")
	arc.material_override = mat
	add_child(arc)
	consigne.font = preload("res://ui/polices/texte.tres")
	consigne.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	consigne.font_size = 36
	consigne.pixel_size = .012
	consigne.text = "Relâchez pour tirer"
	add_child(consigne)
	for i in 3:
		var cercle := ZONE.new()
		add_child(cercle)
		cercles.append(cercle)

func actualiser(depart: Vector3, destinations: Array[Vector3], rayon: float) -> void:
	# Les rayons des cercles restent bornés à vingt mises à jour par seconde.
	if Time.get_ticks_msec() < prochaine_image:
		return
	prochaine_image = Time.get_ticks_msec() + 50
	consigne.position = depart + Vector3.UP * 1.4
	dessin.clear_surfaces()
	dessin.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in destinations.size():
		for pas in 24:
			for u in [pas / 24.0, (pas + 1) / 24.0]:
				dessin.surface_add_vertex(FORMES.position_caca(depart, destinations[i], u))
		cercles[i].actualiser(destinations[i], rayon)
	dessin.surface_end()
