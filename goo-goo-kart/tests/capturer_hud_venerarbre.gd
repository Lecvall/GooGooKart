extends SceneTree
const DOSSIER := "/tmp/claude-1000/s/649980178419/scratchpad/rendus/venerarbre/finition/"
func _initialize() -> void:
	executer.call_deferred()
func photo(nom: String) -> void:
	await create_timer(.8).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(DOSSIER + nom + ".png")
func executer() -> void:
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	for taille in [Vector2i(1280,720), Vector2i(844,390)]:
		root.size = taille
		var partie = load("res://partie/partie.tscn").instantiate()
		partie.serveur = true
		partie.solo = true
		partie.choisir_arene_initiale("palais")
		root.add_child(partie)
		partie.phase = "en_cours"
		partie.fin_ms = Time.get_ticks_msec() + 180000
		partie.set_physics_process(false)
		var hud = get_first_node_in_group("hud_venerarbre")
		if taille.x == 844:
			hud.touches = load("res://ui/hud/commandes_tactiles.gd").new()
			hud.touches.solo = true
			hud.get_node("Interface").add_child(hud.touches)
			hud.touches.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			hud.get_node("Interface/Grille").tactile = true
			for panneau in hud.get_node("Interface/Grille").panneaux.values(): panneau.tactile = true
		await create_timer(.5).timeout
		var gestionnaire = partie.get_node("Venerarbre")
		var kart = partie.get_node("Karts/1")
		kart.set_physics_process(false)
		kart.global_position = Vector3(0,.1,12)
		gestionnaire.charges[1] = true
		await photo("kart_charge_%dx%d" % [taille.x,taille.y])
		gestionnaire.demander_activation()
		await photo("premiere_personne_%dx%d" % [taille.x,taille.y])
		for type in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
			for son in partie.find_children("*",type,true,false):
				son.stop()
				son.stream = null
		partie.queue_free()
		await process_frame
	quit()
