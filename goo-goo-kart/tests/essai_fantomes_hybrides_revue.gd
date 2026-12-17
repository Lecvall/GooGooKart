extends SceneTree
## Partie de revue native et HUD réel, avec arrivées mesurées pendant la lecture.
const Fantomes := preload("res://partie/fantomes.gd")

class SondeRendu extends Node:
	var rig: Node3D
	var masque := false
	func _process(_delta: float) -> void:
		masque = not rig.is_visible_in_tree()

func _initialize() -> void:
	create_timer(70, true, false, true).timeout.connect(func():
		printerr("HYBRIDE REVUE : délai dépassé")
		quit(2))
	essayer.call_deferred()

func ouvrir(piste: String, medaille: String) -> Node:
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.solo = true
	partie.revue = piste
	partie.revue_medaille = medaille
	root.add_child(partie)
	while partie.phase != "depart":
		await physics_frame
	return partie

func fermer(partie: Node) -> void:
	for lecteur in partie.find_children("*", "AudioStreamPlayer", true, false) + partie.find_children("*", "AudioStreamPlayer3D", true, false):
		lecteur.stop()
		lecteur.stream = null
	partie.queue_free()
	await process_frame
	await process_frame

func essayer() -> void:
	RenderingServer.render_loop_enabled = false
	seed(441)
	var options := OS.get_cmdline_user_args()
	var piste := options[0]
	var physique := piste == "googoo"
	var revue: Script = load("res://ui/hud/revue.gd")
	revue.indice_vitesse = 2
	var partie := await ouvrir(piste, "diamant")
	await process_frame
	await process_frame
	var local: Kart = partie.get_node("Karts/1")
	var course: Node = partie.course
	var sonde := SondeRendu.new()
	sonde.rig = local.get_node("KartRig")
	sonde.process_priority = 100
	partie.add_child(sonde)
	var bandeau: Control
	for noeud in partie.hud.find_children("*", "Control", true, false):
		if noeud.get_script() and noeud.get_script().resource_path == "res://ui/hud/revue.gd":
			bandeau = noeud
	assert(bandeau, "Le HUD de revue existe")
	assert(not local.rejoue, "Aucun record humain dans la revue des bots")
	assert(partie.revue == piste and course.cylindree == 1000 and course.speedrun and course.defi_or == 0)
	assert(bandeau.ordre == Fantomes.MEDAILLES and bandeau.suivi == "diamant")
	partie.fin_ms = 0
	while course.pas < 40:
		await physics_frame
	assert(sonde.masque, "Le spectateur est masqué après le traitement d’affichage")
	for i in Fantomes.MEDAILLES.size():
		var medaille: String = bandeau.suivi
		var kart: Kart = partie.get_node("Karts/" + str(partie.ids_bots_medailles[medaille]))
		assert(root.get_camera_3d().cible == kart and bandeau.commandes.kart == kart)
		assert(kart.trajectoire_active() != physique)
		bandeau.changer(1)
	var origine: int = course.pas
	bandeau.accelerer(1)
	bandeau.accelerer(1)
	assert(Engine.time_scale == 4.0 and Engine.physics_ticks_per_second == 240)
	var pas_arrivees := {}
	while not bandeau.termine:
		await physics_frame
		for medaille: String in Fantomes.MEDAILLES:
			var id: int = partie.ids_bots_medailles[medaille]
			var kart: Kart = partie.get_node("Karts/" + str(id))
			assert(kart.trajectoire_active() != physique)
			if not pas_arrivees.has(medaille) and course.pilotes[id].temps > 0:
				pas_arrivees[medaille] = course.pas - 1
				if not physique:
					assert(pas_arrivees[medaille] == kart.trajectoire.nombre_pas() - 1)
	assert(course.pas > origine and partie.phase == "en_cours" and course.limite == 0)
	assert(pas_arrivees.size() == 4 and bandeau.lignes_bilan.get_child_count() == 4)
	for medaille: String in pas_arrivees:
		var temps_revue: int = bandeau._total(medaille)
		assert(absi(temps_revue - roundi(pas_arrivees[medaille] * 1000.0 / 60)) <= 17)
	var relance := [false]
	partie.revoir.connect(func(): relance[0] = true)
	bandeau.bouton_revoir.pressed.emit()
	assert(relance[0])
	var suivie: String = bandeau.suivi
	await fermer(partie)
	assert(Engine.time_scale == 1.0 and Engine.physics_ticks_per_second == 60)
	partie = await ouvrir(piste, suivie)
	partie.fin_ms = 0
	while partie.course.pas < 40:
		await physics_frame
	assert(partie.revue_medaille == suivie and partie.course.defi_or == 0)
	for medaille: String in partie.ids_bots_medailles:
		var kart: Kart = partie.get_node("Karts/" + str(partie.ids_bots_medailles[medaille]))
		assert(kart.trajectoire_active() != physique)
	multiplayer_poll = false
	await fermer(partie)
	assert(Engine.time_scale == 1.0 and Engine.physics_ticks_per_second == 60)
	root.multiplayer.multiplayer_peer.close()
	root.multiplayer.auth_callback = Callable()
	for lecteur in root.get_node("Sons").get_children():
		lecteur.stop()
		lecteur.stream = null
		lecteur.queue_free()
	await create_timer(2.5).timeout
	OS.delay_msec(100)
	await process_frame
	print("HYBRIDE REVUE OK ", JSON.stringify({"piste": piste, "arrivees_pas": pas_arrivees, "vitesses": [1, 4], "physique": physique}))
	quit()
