## Captures locales de l'intégration, avec le rendu GL Compatibility.
## godot --audio-driver Dummy --path goo-goo-kart -s res://tests/capturer_venerarbre.gd -- --bots 0
extends SceneTree

const Catalogue := preload("res://arenes/catalogue.gd")
const DOSSIER := "/tmp/claude-1000/s/649980178419/scratchpad/rendus/venerarbre/"

func _initialize() -> void:
	executer.call_deferred()

func photographier(nom: String) -> void:
	await create_timer(.65).timeout
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var erreur := image.save_png(DOSSIER + nom + ".png")
	print("Capture %s : %s" % [nom, error_string(erreur)])

func executer() -> void:
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	root.size = Vector2i(1280, 720)
	for id: String in Catalogue.ARENES:
		var args := OS.get_cmdline_user_args()
		var filtre := args.find("--arene")
		if filtre >= 0 and filtre + 1 < args.size() and args[filtre + 1] != id:
			continue
		var partie = load("res://partie/partie.tscn").instantiate()
		partie.serveur = true
		partie.solo = true
		partie.choisir_arene_initiale(id)
		root.add_child(partie)
		partie.phase = "en_cours"
		partie.fin_ms = Time.get_ticks_msec() + 180000
		partie.set_physics_process(false)
		var gestionnaire = partie.get_node("Venerarbre")
		for i in 5:
			await physics_frame
		var camera := Camera3D.new()
		partie.add_child(camera)
		var point: Vector3 = gestionnaire.position_arbre
		camera.global_position = point + Vector3(12, 8, 15)
		camera.look_at(point + Vector3.UP * 3)
		camera.make_current()
		await photographier("arbre_" + id)
		if id == "palais":
			var kart: Kart = partie.get_node("Karts/1")
			kart.set_physics_process(false)
			kart.global_position = Vector3(0, .1, 12)
			gestionnaire.charges[1] = true
			gestionnaire.demander_activation()
			for i in 5:
				await physics_frame
			await photographier("premiere_personne")
			var origine: Vector3 = gestionnaire.personnages[1].position + Vector3.UP * 1.55
			gestionnaire.coup(1, origine, origine + Vector3.FORWARD * 12, true)
			var controle: Node
			for enfant in gestionnaire.get_children():
				if enfant.get_script() == load("res://ui/venerarbre_controles.gd"):
					controle = enfant
			if controle and controle.camera:
				controle.set_process(false)
				controle.camera.fov = 45
				if controle.fusil:
					controle.fusil.viser(true)
				await photographier("premiere_personne_visee")
			var personnage: Node3D = gestionnaire.personnages.get(1)
			if personnage:
				if controle and controle.fusil:
					controle.fusil.hide()
				for enfant in personnage.get_children():
					if enfant is Node3D and not enfant is Camera3D:
						enfant.show()
				camera.global_position = personnage.global_position + Vector3(4, 2.2, -4)
				camera.look_at(personnage.global_position + Vector3.UP)
				camera.make_current()
				await photographier("pilote_vu_par_autrui")
		for type in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
			for son in partie.find_children("*", type, true, false):
				son.stop()
				son.stream = null
		await create_timer(.2).timeout
		partie.free()
		await process_frame
	print("Captures Vénérarbre terminées")
	quit()
