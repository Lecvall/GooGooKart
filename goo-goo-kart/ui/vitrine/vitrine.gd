extends SubViewportContainer

const REGLAGES = preload("res://ui/vitrine/vitrine_menu.tres")
var vue := SubViewport.new()
var kart: Node3D
var camera := Camera3D.new()

func _ready() -> void:
	stretch = true
	stretch_shrink = 2
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vue.own_world_3d = true
	vue.handle_input_locally = false
	add_child(vue)
	vue.add_child(REGLAGES.decor.instantiate())
	kart = REGLAGES.modele.instantiate()
	var skin := KartSkin.new()
	skin.couleurs["Paint"] = REGLAGES.peinture
	skin.appliquer(kart)
	vue.add_child(kart)
	var jour := Environment.new()
	jour.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	jour.ambient_light_color = Color.WHITE
	jour.ambient_light_energy = 0.7
	camera.environment = jour
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-55, -30, 0)
	vue.add_child(soleil)
	vue.add_child(camera)
	camera.position = REGLAGES.camera
	camera.look_at(REGLAGES.cible)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	resized.connect(_cadrer)
	set_process(REGLAGES.rotation_lente)
	accueil(true)

var principal := true
func accueil(actif: bool) -> void:
	principal = actif
	_cadrer()

func _cadrer() -> void:
	var rapport := maxf(size.x, 1) / maxf(size.y, 1)
	camera.size = (3.2 if principal else 4.5) * maxf(1, (16.0/9.0) / rapport)
	var largeur := camera.size * size.x / maxf(size.y, 1)
	camera.h_offset = minf(largeur, camera.size * 16.0 / 9.0) * (-0.23 if principal else 0.33)
	if not REGLAGES.rotation_lente:
		vue.render_target_update_mode = SubViewport.UPDATE_ONCE

func _process(delta: float) -> void:
	kart.rotate_y(delta * 0.15)
