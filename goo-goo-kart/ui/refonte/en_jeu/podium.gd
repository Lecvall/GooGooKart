extends SubViewportContainer
## Modèle du vrai gagnant, isolé de la scène physique et du réseau.
var miroir := false
var vue := SubViewport.new()
var pivot := Node3D.new()
var modele: Node3D
var skin_courant: KartSkin
func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	stretch = true
	vue.transparent_bg = true
	vue.own_world_3d = true
	vue.handle_input_locally = false
	vue.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vue)
	vue.add_child(pivot)
	var camera := Camera3D.new()
	vue.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.45
	camera.position = Vector3(-3.45 if miroir else 3.45, 2.6, -5)
	camera.look_at(Vector3(0, 1.12, 0))
	var environnement := Environment.new()
	environnement.background_mode = Environment.BG_CLEAR_COLOR
	environnement.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environnement.ambient_light_color = Color.WHITE
	environnement.ambient_light_energy = .8
	camera.environment = environnement
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-45, -35, 0)
	soleil.light_energy = 1.4
	vue.add_child(soleil)
func afficher(skin: KartSkin) -> void:
	if skin == skin_courant: return
	skin_courant = skin
	if is_instance_valid(modele): modele.queue_free()
	if skin:
		modele = skin.instancier()
		modele.scale = Vector3.ONE * 2
		pivot.add_child(modele)
