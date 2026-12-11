extends Node3D

# Les karts joueurs simulent leur conduite chez le propriétaire, les bots sur le serveur.
const ECHELLE_PLAN := Vector2(48.0 / 76.0, 39.0 / 56.0)
const FLAQUES := [Vector2(-39.1, 28.9), Vector2(6.8, 35.7)]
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
		zone.position = Vector3(FLAQUES[i].x * ECHELLE_PLAN.x, 0.16, FLAQUES[i].y * ECHELLE_PLAN.y)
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
	_instancier_accessoires(BARIL, [
		Vector2(-31.0, -5.8), Vector2(-34.2, -6.45), Vector2(-32.8, -9.1),
		Vector2(26.4, 17.0), Vector2(29.2, 17.75), Vector2(27.4, 20.05),
		Vector2(3.43, -19.3), Vector2(2.58, -22.1)], Vector2(0.85, 1.94))
	# Le placement des Jersey suit les corps de la scène.
	var jersey: Array[Vector2] = []
	for corps in [$Defense0, $Defense1, $Defense2, $Glissiere0, $Glissiere1]:
		jersey.append(Vector2(corps.position.x, corps.position.z))
	_instancier_accessoires(JERSEY, jersey)
	_instancier_accessoires(PLOT, [Vector2(-30, -3.4), Vector2(-13, -2.7),
		Vector2(7, 21), Vector2(21.9, 20.6), Vector2(-44, 3.6),
		Vector2(-32, 3.6)], Vector2(0.39, 1.24))
	if is_processing():
		_prechauffer()

func _instancier_accessoires(modele: PackedScene, positions: Array[Vector2],
		dimensions := Vector2.ZERO) -> void:
	if dimensions != Vector2.ZERO:
		var corps := StaticBody3D.new()
		corps.name = "Barils" if modele == BARIL else "Plots"
		add_child(corps)
		var volume := CylinderShape3D.new()
		volume.radius = dimensions.x
		volume.height = dimensions.y
		for point in positions:
			var collision := CollisionShape3D.new()
			collision.position = Vector3(point.x, dimensions.y * 0.5, point.y)
			collision.shape = volume
			corps.add_child(collision, true)
	var source := modele.instantiate()
	var forme := source.get_child(0) as MeshInstance3D
	var exemplaires := MultiMesh.new()
	exemplaires.transform_format = MultiMesh.TRANSFORM_3D
	exemplaires.mesh = forme.mesh
	exemplaires.instance_count = positions.size()
	var poses: Array[Transform3D] = []
	for i in positions.size():
		var p := positions[i]
		var pose := Transform3D(Basis.IDENTITY, Vector3(p.x, 0, p.y))
		poses.append(pose)
		exemplaires.set_instance_transform(i, pose)
	source.free()
	var lot := MultiMeshInstance3D.new()
	lot.name = "Visuel" + modele.resource_path.get_file().get_basename().capitalize()
	lot.multimesh = exemplaires
	# Le serveur de rendu factice ne conserve pas les transformations MultiMesh.
	if DisplayServer.get_name() == "headless":
		lot.set_meta("audit_instances", poses)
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
