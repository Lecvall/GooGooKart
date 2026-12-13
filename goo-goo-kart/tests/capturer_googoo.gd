extends SceneTree
## godot --path goo-goo-kart --fixed-fps 60 --resolution 1280x720 -s res://tests/capturer_googoo.gd -- /tmp/captures-googoo

const PISTE := preload("res://modes/course/googoo/googoo.tscn")


func _initialize() -> void:
	capturer.call_deferred()


func capturer() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Fournir le dossier des captures et lancer avec un écran.")
		quit(2)
		return
	var dossier := args[0]
	DirAccess.make_dir_recursive_absolute(dossier)
	var piste := PISTE.instantiate() as Path3D
	root.add_child(piste)
	var variante: Node = piste.get_node("Variante")
	var kart := preload("res://karts/kart.tscn").instantiate() as Kart
	kart.commandes = KartInput.new()
	kart.commandes.gaz = 0.85
	kart.add_child(kart.commandes)
	kart.terrain_course = variante
	piste.add_child(kart)
	var camera := KartCamera.new()
	camera.cible = kart
	piste.add_child(camera)
	camera.make_current()
	var vues := [
		["depart", 1, -12], ["courbe", 1, 53], ["allee", 1, 99], ["plaine", 1, 226],
		["tour-1", 1, 389], ["grille", 1, 401], ["pont", 1, 19, true],
		["tour-2", 2, 371], ["acide", 3, 252], ["tour-3", 3, 392],
		["deviation", 3, 418], ["fonte", 3, 0], ["plan", 1, 0],
	]
	var vue_haute := Camera3D.new()
	piste.add_child(vue_haute)
	for vue in vues:
		var etat: Array = [[1, 0.0, 0.0, false, false, 0.0], [2, 43.0, 43.0, false, false, 0.0],
			[3, 38.0, 94.0, true, true, 35.0]][vue[1] - 1]
		if vue[0] == "fonte":
			etat = [3, 3.7, 63.0, true, true, 0.7]
		variante.appliquer(etat)
		if vue[0] in ["fonte", "plan"]:
			kart.visible = false
			vue_haute.make_current()
			if vue[0] == "fonte":
				vue_haute.position = Vector3(-80, 14, 63)
				vue_haute.look_at(Vector3(-60, 0, 43))
			else:
				vue_haute.position = Vector3(0, 153, 10)
				vue_haute.look_at(Vector3.ZERO)
		else:
			var d: float = vue[2] - 2.0
			var pose: Transform3D = variante.jardin.repere(variante.PONT, d) if vue.size() > 3 else piste.repere(d)
			kart.reapparaitre(pose.translated_local(Vector3.UP * 0.08))
			kart.vitesse_avant = kart.stats.vitesse_max * 0.85
			kart.velocity = -pose.basis.z * kart.vitesse_avant
		for j in 9:
			await RenderingServer.frame_post_draw
		if kart.visible:
			print("%s à %.2f m/s" % [vue[0], kart.vitesse_avant])
		var chemin := dossier.path_join(vue[0] + ".png")
		if root.get_texture().get_image().save_png(chemin) != OK:
			quit(1)
			return
	quit()
