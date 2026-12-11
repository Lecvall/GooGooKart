extends Node3D

@export var palette: StandardMaterial3D
@export var glace: ShaderMaterial

# Chaque pilote possède ses propres réglages pendant sa traversée de la glace.
var reglages := {}


func _ready() -> void:
	$Paysage/CirqueAlpin.material_override = palette
	$Paysage/Patinoire.material_override = glace
	$SurfaceGelee.body_entered.connect(_entrer)
	$SurfaceGelee.body_exited.connect(_sortir)
	if DisplayServer.get_name() != "headless":
		_prechauffer()


func _entrer(corps: Node3D) -> void:
	if corps is Kart and corps.stats != null and not reglages.has(corps):
		reglages[corps] = corps.stats
		corps.stats = corps.stats.duplicate()
		corps.stats.adherence *= 0.32
		corps.stats.derapage_adherence *= 0.65


func _sortir(corps: Node3D) -> void:
	if reglages.has(corps):
		corps.stats = reglages[corps]
		reglages.erase(corps)


func _prechauffer() -> void:
	var vue := SubViewport.new()
	vue.size = Vector2i(16, 16)
	vue.own_world_3d = true
	add_child(vue)
	var camera := Camera3D.new()
	vue.add_child(camera)
	camera.position.z = 3
	for surface in $Paysage.get_children():
		if surface is MeshInstance3D:
			var forme := MeshInstance3D.new()
			forme.mesh = BoxMesh.new()
			forme.material_override = surface.get_active_material(0)
			vue.add_child(forme)
			forme.position.x = -0.55 if surface.name == &"Patinoire" else 0.55
	vue.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	vue.queue_free()
