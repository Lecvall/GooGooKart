## Depuis la racine, après import, avec affichage (ou xvfb-run -a) :
## nice -n 10 godot --path goo-goo-kart --audio-driver Dummy --fixed-fps 60 -s ../outils/capturer_maps.gd
## Ajouter par exemple « -- palais googoo » pour limiter la sélection.
extends SceneTree

const ARENES := preload("res://arenes/catalogue.gd")
# Position de l'appareil, point visé et champ vertical en degrés.
const VUES := {
	"palais": [Vector3(14, 19, 39), Vector3(0, 10.5, -9), 49],
	"docks": [Vector3(22, 30, 48), Vector3(4, 4, -3), 50],
	"mine": [Vector3(-22, 24, 35), Vector3(0, 2, 0), 52],
	"toits": [Vector3(30, 25, 45), Vector3(0, 1, 0), 50],
	"lac": [Vector3(-27, 24, 48), Vector3(0, 2, 0), 49],
	"casino": [Vector3(19, 20, 35), Vector3(0, 5, 0), 53],
	"voie_lardon": [Vector3(-21, 48, 69), Vector3(42, 8, 8), 46],
	"blocus_2": [Vector3(7, 15, 21), Vector3(-3, 3, -14), 47],
	"googoo": [Vector3(-86, 39, 43), Vector3(-19, 1, 0), 47],
	"hmigo": [Vector3(32, 27, 85), Vector3(9, 14, 6), 39],
	"alpinus": [Vector3(10, 23, -359), Vector3(0, 25, -488), 45],
}

func _initialize() -> void:
	_capturer.call_deferred()

func _capturer() -> void:
	var selection := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless":
		printerr("Utiliser un affichage ou xvfb-run pour rendre les cartes.")
		quit(1)
		return
	for id in selection:
		if id not in VUES:
			printerr("Cadrage inconnu : " + id)
			quit(1)
			return
	var dossier := ProjectSettings.globalize_path("res://../captures/maps").simplify_path()
	DirAccess.make_dir_recursive_absolute(dossier)
	var vue := SubViewport.new()
	vue.size = Vector2i(960, 540)
	vue.msaa_3d = Viewport.MSAA_4X
	vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vue)
	var camera := Camera3D.new()
	vue.add_child(camera)
	for id: String in VUES:
		if not selection.is_empty() and id not in selection:
			continue
		var chemin := ARENES.scene(id)
		if chemin.is_empty():
			chemin = "res://modes/course/%s/%s.tscn" % [id, id]
		var carte := (load(chemin) as PackedScene).instantiate()
		vue.add_child(carte)
		camera.look_at_from_position(VUES[id][0], VUES[id][1])
		camera.fov = VUES[id][2]
		camera.make_current()
		for i in 4:
			await RenderingServer.frame_post_draw
		var image := vue.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		var png := dossier.path_join(id + ".png")
		var webp := "res://ui/vitrine/arenes/%s.webp" % id
		if image.save_png(png) != OK or image.save_webp(webp, true, 0.9) != OK:
			push_error("Écriture impossible pour " + id)
			quit(1)
			return
		print(png)
		carte.free()
	quit()
