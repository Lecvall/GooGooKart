extends SubViewportContainer

const PILOTES := preload("res://karts/pilotes.gd")
var reglages := load("res://ui/vitrine/vitrine_menu.tres")
var vue := SubViewport.new()
var kart: Node3D
var camera := Camera3D.new()

func _ready() -> void:
	stretch = true
	stretch_shrink = 1
	vue.transparent_bg = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vue.own_world_3d = true
	vue.handle_input_locally = false
	add_child(vue)
	vue.add_child(reglages.decor.instantiate())

	montrer_pilote(-1)
	var jour := Environment.new()
	jour.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	jour.ambient_light_color = Color.WHITE
	jour.ambient_light_energy = 0.7
	camera.environment = jour
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-55, -30, 0)
	vue.add_child(soleil)
	vue.add_child(camera)
	camera.position = reglages.camera
	camera.look_at(reglages.cible)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	resized.connect(_cadrer)
	set_process(reglages.rotation_lente)
	accueil(true)

func montrer_pilote(indice: int) -> void:
	if kart:
		vue.remove_child(kart)
		kart.queue_free()
	var apparence := PILOTES.skin(indice) if PILOTES.valide(indice) else KartSkin.new()
	apparence.modele = reglages.modele
	apparence.couleurs["Paint"] = reglages.peinture
	kart = apparence.instancier()
	vue.add_child(kart)
	if not reglages.rotation_lente:
		vue.render_target_update_mode = SubViewport.UPDATE_ONCE

var principal := true
func accueil(actif: bool) -> void:
	principal = actif
	_cadrer()

func _cadrer() -> void:
	var rapport := maxf(size.x, 1) / maxf(size.y, 1)
	camera.size = (3.2 if principal else 4.5) * maxf(1, (16.0/9.0) / rapport)
	var largeur := camera.size * size.x / maxf(size.y, 1)
	camera.h_offset = minf(largeur, camera.size * 16.0 / 9.0) * (-0.23 if principal else 0.33)
	if not reglages.rotation_lente:
		vue.render_target_update_mode = SubViewport.UPDATE_ONCE

func _process(delta: float) -> void:
	kart.rotate_y(delta * 0.15)
