extends Node3D

# Les karts joueurs simulent leur conduite chez le propriétaire, les bots sur le serveur.
const ECHELLE_PLAN := Vector2(48.0 / 76.0, 39.0 / 56.0)
const FLAQUES := [Vector2(-39.1, 28.9), Vector2(6.8, 35.7)]
const RAYONS := [Vector2(6, 3.4), Vector2(5.1, 2.7)]
const Fusion := preload("res://arenes/fusion.gd")
var stats_seches: Dictionary[Kart, KartStats] = {}
var phase := 0.0
@onready var fleche := get_node_or_null("Pieces/Grue/Fleche") as Node3D

func _ready() -> void:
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
	set_process(DisplayServer.get_name() != "headless" and fleche != null)
	# Chaque pièce reste un GLB séparé dans l'éditeur ; le jeu les dessine d'un bloc.
	Fusion.fusionner(self, [$Quai, $Pieces])
	if DisplayServer.get_name() != "headless":
		_prechauffer()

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
	fleche.rotation.y = -0.5 + 0.54 * sin(phase)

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
