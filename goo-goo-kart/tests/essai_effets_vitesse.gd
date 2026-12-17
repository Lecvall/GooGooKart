extends SceneTree
## Depuis le dépôt : XDG_DATA_HOME="$(mktemp -d)" godot --headless --audio-driver Dummy \
##     --fixed-fps 60 --path goo-goo-kart -s res://tests/essai_effets_vitesse.gd

var erreurs := 0


func _initialize() -> void:
	essayer.call_deferred()


func verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		printerr("ÉCHEC : ", message)


func sans_effet(camera: Camera3D, kart: Node3D) -> bool:
	return is_equal_approx(camera.fov, kart.stats.camera_fov_base) \
		and is_zero_approx(camera._recul_vitesse) and is_zero_approx(camera._intensite_vitesse) \
		and (camera._traits == null or not camera._traits.visible)


func attendre_camera() -> void:
	# La transition garde son lissage dans l’essai. À 60 images/s, deux
	# secondes suffisent pour observer sa cible à moins de 0,01 degré.
	for image in 120:
		await process_frame


func essayer() -> void:
	var commandes := root.get_node("Commandes")
	if FileAccess.file_exists(commandes.FICHIER):
		printerr("Lancer l’essai avec XDG_DATA_HOME=$(mktemp -d) pour isoler le profil.")
		quit(2)
		return

	var kart := (load("res://karts/kart.tscn") as PackedScene).instantiate()
	kart.commandes = load("res://karts/input/player_kart_input.gd").new()
	kart.add_child(kart.commandes)
	root.add_child(kart)
	kart.set_physics_process(false)
	var camera := load("res://karts/kart_camera.gd").new() as Camera3D
	camera.cible = kart
	kart.add_child(camera)
	camera.make_current()

	var cylindree = load("res://modes/course/cylindree.gd")
	var modes: Dictionary = commandes.EffetsVitesse
	verifier(commandes.effets_vitesse == modes.NORMAUX, "Normaux par défaut")
	commandes.changer_effets_vitesse(-2)
	commandes.effets_vitesse = modes.NORMAUX
	commandes.charger_reglages()
	verifier(commandes.effets_vitesse == modes.DESACTIVES, "Désactivés relu sur disque")

	kart.stats = cylindree.reglages(1000)
	kart.vitesse_avant = kart.stats.vitesse_max * 1.24
	kart.turbo_restant = 5.0
	await attendre_camera()
	verifier(sans_effet(camera, kart), "Désactivés en survitesse avec turbo")
	commandes.changer_effets_vitesse(2)

	for cc in [300, 500, 1000]:
		kart.stats = cylindree.reglages(cc)
		var ancien_fov: float = kart.stats.camera_fov_base + kart.stats.camera_fov_vitesse
		kart.vitesse_avant = kart.stats.vitesse_max
		kart.turbo_restant = 0.0
		await attendre_camera()
		verifier(camera.fov >= ancien_fov - 0.01, "%d cc à fond : champ de vision d’origine" % cc)
		kart.vitesse_avant *= 1.24
		kart.turbo_restant = 5.0
		await attendre_camera()
		verifier(camera.fov >= ancien_fov + kart.stats.camera_fov_turbo - 0.01,
			"%d cc au turbo : champ de vision d’origine" % cc)

	var intensite_normale: float = camera._intensite_vitesse
	var variation_fov: float = camera.fov - kart.stats.camera_fov_base
	commandes.changer_effets_vitesse(-1)
	await attendre_camera()
	verifier(absf(camera._intensite_vitesse - intensite_normale * 0.5) < 0.01,
		"Légers : traits deux fois moins intenses")
	verifier(absf(camera.fov - kart.stats.camera_fov_base - variation_fov * 0.5) < 0.01,
		"Légers : élargissement du champ divisé par deux")
	paused = true
	verifier(sans_effet(camera, kart), "Pause : remise à zéro immédiate")
	await process_frame
	verifier(sans_effet(camera, kart), "Pause : aucun effet pendant la suspension")
	paused = false
	await attendre_camera()
	verifier(camera._intensite_vitesse > 0.0, "Reprise après la pause")

	commandes.changer_effets_vitesse(-2)
	verifier(sans_effet(camera, kart), "Désactivation immédiate des effets déjà visibles")
	commandes.changer_effets_vitesse(2)
	await attendre_camera()

	kart.course_bloquee = true
	await process_frame
	await process_frame
	verifier(sans_effet(camera, kart), "Décompte malgré la vitesse et le turbo")
	kart.course_bloquee = false
	kart.vitesse_avant = 0.0
	await process_frame
	await process_frame
	verifier(sans_effet(camera, kart), "Arrêt malgré le turbo")

	kart.vitesse_avant = kart.stats.vitesse_max * 1.24
	await attendre_camera()
	verifier(camera._intensite_vitesse > 0.0, "Effets actifs avant le replacement")
	kart.replacer()
	verifier(sans_effet(camera, kart), "Replacement : remise à zéro immédiate")
	await process_frame
	await process_frame
	verifier(sans_effet(camera, kart), "Replacement : remise à zéro persistante")

	kart.queue_free()
	await process_frame
	DirAccess.remove_absolute(commandes.FICHIER)
	print("Effets de vitesse : ", "OK" if erreurs == 0 else "%d échec(s)" % erreurs)
	quit(0 if erreurs == 0 else 1)
