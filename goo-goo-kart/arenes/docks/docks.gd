extends Node3D

# Les karts joueurs simulent leur conduite chez le propriétaire, les bots sur le serveur.
const FLAQUES := [Vector2(-23, 17), Vector2(4, 21)]
const RAYONS := [Vector2(6, 3.4), Vector2(5.1, 2.7)]
const BARIL := preload("res://assets/arenes/docks/baril.glb")
const JERSEY := preload("res://assets/arenes/docks/jersey.glb")
const PLOT := preload("res://assets/arenes/docks/plot.glb")
var stats_seches: Dictionary[Kart, KartStats] = {}
var phase := 0.0

func _ready() -> void:
	for objet in [$Quai/quai, $Rade/rade, $Fleche/fleche]:
		objet.material_override = preload("res://arenes/docks/peinture.tres")
	$Rade/rade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in FLAQUES.size():
		var zone := Area3D.new()
		zone.collision_layer = 0
		zone.collision_mask = 0xffffffff
		add_child(zone)
		zone.position = Vector3(FLAQUES[i].x, 0.16, FLAQUES[i].y)
		var collision := CollisionShape3D.new()
		var forme := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for j in 16:
			var angle := TAU * j / 16
			for y: float in [-0.24, 0.24]:
				points.append(Vector3(cos(angle)*RAYONS[i].x, y, sin(angle)*RAYONS[i].y))
		forme.points = points
		collision.shape = forme
		zone.add_child(collision)
		zone.body_entered.connect(_mouiller)
		zone.body_exited.connect(_secher)
	set_process(DisplayServer.get_name() != "headless")
	if is_processing():
		_instancier_accessoires(BARIL, [
			Vector2(-26.6,-5.3), Vector2(-28.3,-5.5), Vector2(-27.55,-6.95),
			Vector2(25.1,14.2), Vector2(26.75,14.65), Vector2(25.7,16.0),
			Vector2(2.8,-17.4), Vector2(2.3,-19.05)])
		_instancier_accessoires(JERSEY, [Vector2(-17,-5), Vector2(17,17.4), Vector2(10,-14.5),
			Vector2(-22.15,-5), Vector2(11.85,17.4)])
		_instancier_accessoires(PLOT, [Vector2(-27.4,-3.8), Vector2(-14,-4.8),
			Vector2(8.7,17.4), Vector2(19.9,17.4), Vector2(-40,3), Vector2(-30,3)])
		_prechauffer()

func _instancier_accessoires(modele: PackedScene, positions: Array[Vector2]) -> void:
	var source := modele.instantiate()
	var forme := source.get_child(0) as MeshInstance3D
	var exemplaires := MultiMesh.new()
	exemplaires.transform_format = MultiMesh.TRANSFORM_3D
	exemplaires.mesh = forme.mesh
	exemplaires.instance_count = positions.size()
	for i in positions.size():
		var p := positions[i]
		exemplaires.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x, 0, p.y)))
	source.free()
	var lot := MultiMeshInstance3D.new()
	lot.multimesh = exemplaires
	lot.material_override = preload("res://arenes/docks/peinture.tres")
	add_child(lot)

func _prechauffer() -> void:
	var vue := SubViewport.new()
	vue.size = Vector2i(16, 16)
	# Dessine le quai réel sous l'écran de connexion : mer, ciel, peinture et ombres.
	vue.world_3d = get_world_3d()
	add_child(vue)
	var camera := Camera3D.new()
	vue.add_child(camera)
	camera.position = Vector3(0, 30, 60)
	camera.look_at(Vector3.ZERO)
	vue.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	vue.queue_free()

func _process(delta: float) -> void:
	phase = fmod(phase + delta * 0.29, TAU)
	$Fleche.rotation.y = -0.5 + 0.54 * sin(phase)

func _mouiller(corps: Node3D) -> void:
	var kart := corps as Kart
	if not kart or not kart.is_multiplayer_authority() or stats_seches.has(kart):
		return
	stats_seches[kart] = kart.stats
	kart.stats = kart.stats.duplicate()
	kart.stats.adherence *= 0.25
	kart.stats.derapage_adherence *= 0.25

func _secher(corps: Node3D) -> void:
	var kart := corps as Kart
	if kart and stats_seches.has(kart):
		kart.stats = stats_seches[kart]
		stats_seches.erase(kart)
