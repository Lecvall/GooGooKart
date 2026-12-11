## godot --path goo-goo-kart -s ../outils/blender/remy/capturer.gd -- <dossier>
extends SceneTree

var dossier := OS.get_cmdline_user_args()[0]
var vue := SubViewport.new()
var monde := Node3D.new()
var camera := Camera3D.new()

func _initialize() -> void:
	call_deferred("_rendre")

func _photo(nom: String, cible: Vector3, direction: Vector3, taille: float) -> void:
	camera.position = cible + direction.normalized() * 5
	camera.look_at(cible)
	camera.size = taille
	for i in 3:
		await RenderingServer.frame_post_draw
	vue.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))

func _rendre() -> void:
	root.add_child(vue)
	vue.size = Vector2i(700, 700)
	vue.mesh_lod_threshold = 0.0
	vue.msaa_3d = Viewport.MSAA_4X
	vue.transparent_bg = true
	vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vue.world_3d = World3D.new()
	vue.add_child(monde)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ffefdc")
	env.ambient_light_energy = 0.48
	vue.world_3d.environment = env
	for rot: Vector3 in [Vector3(-38,148,0), Vector3(-26,-38,0)]:
		var soleil := DirectionalLight3D.new()
		soleil.rotation_degrees = rot
		soleil.light_energy = 0.8 if rot.y > 0 else 0.22
		monde.add_child(soleil)
	monde.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var corps := load("res://assets/pilotes/remy/debout.glb").instantiate() as Node3D
	var tete := load("res://assets/pilotes/remy/tete.glb").instantiate() as Node3D
	corps.add_child(tete)
	tete.position.y = .42
	monde.add_child(corps)
	await _photo("face", Vector3(.045,.325,0), Vector3(.01,.07,-1), 1.44)
	await _photo("profil", Vector3(.04,.325,.075), Vector3(-.99,.1,-1), 1.44)
	tete.rotation.y = PI
	await _photo("buste", Vector3(.015,.515,0), Vector3(.66,.15,1), 1.07)
	corps.hide()
	var kart := load("res://karts/visual/modele_remy.tscn").instantiate() as Node3D
	monde.add_child(kart)
	await _photo("kart", Vector3(0,.66,0), Vector3(-.86,.43,-1), 2.45)
	quit()
