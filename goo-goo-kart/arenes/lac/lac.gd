extends Node3D

@export var palette: StandardMaterial3D
@export var glace: ShaderMaterial

const VITESSE_RUPTURE := 10.0

var blocs_brises := 0


func _ready() -> void:
	for surface: MeshInstance3D in $Paysage.get_children():
		surface.material_override = glace if surface.name == &"Patinoire" else palette
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	$Eau.body_entered.connect(_replacer_kart)
	for i in $Blocs.get_child_count():
		var declencheur := $Blocs.get_child(i).get_node("Declencheur") as Area3D
		declencheur.monitoring = multiplayer.is_server()
		if declencheur.monitoring:
			declencheur.body_entered.connect(_heurter_bloc.bind(i, declencheur))
	if DisplayServer.get_name() != "headless":
		_prechauffer()


func _replacer_kart(corps: Node3D) -> void:
	if corps is Kart and corps.is_multiplayer_authority() and corps.visible:
		corps.replacer.call_deferred()


func _heurter_bloc(corps: Node3D, indice: int, declencheur: Area3D) -> void:
	if not corps is Kart or not corps.visible or blocs_brises & (1 << indice):
		return
	var rayon := declencheur.global_position - corps.global_position
	rayon.y = 0.0
	if corps.velocity.dot(rayon.normalized()) >= VITESSE_RUPTURE:
		_briser_bloc.call_deferred(indice)


func _briser_bloc(indice: int) -> void:
	var masque := blocs_brises | (1 << indice)
	if masque == blocs_brises:
		return
	_diffuser_blocs(masque)


func reinitialiser_decor() -> void:
	if blocs_brises:
		_diffuser_blocs(0)


func _diffuser_blocs(masque: int) -> void:
	appliquer_blocs_brises(masque)
	var partie := get_parent()
	if not partie.has_node("Karts"):
		return
	for id in multiplayer.get_peers():
		if partie.get_node("Karts").has_node(str(id)):
			appliquer_blocs_brises.rpc_id(id, masque)


func synchroniser_decor(id: int) -> void:
	if blocs_brises:
		appliquer_blocs_brises.rpc_id(id, blocs_brises)


@rpc("authority", "reliable")
func appliquer_blocs_brises(masque: int) -> void:
	var changements := masque ^ blocs_brises
	blocs_brises = masque
	for i in $Blocs.get_child_count():
		if changements & (1 << i):
			var brise := (masque & (1 << i)) != 0
			var bloc := $Blocs.get_child(i) as StaticBody3D
			bloc.collision_layer = 0 if brise else 1
			bloc.get_node("Declencheur").monitoring = not brise and multiplayer.is_server()
			$Paysage.get_node(NodePath(bloc.name)).visible = not brise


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
