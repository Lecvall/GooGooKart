## Preuve du parcours autonome : conduite vers l'arbre, contact, marche et tir.
extends SceneTree

var tirs := 0

func _initialize() -> void:
	executer.call_deferred()

func executer() -> void:
	seed(511)
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	root.add_child(partie)
	await physics_frame
	await physics_frame
	partie.set_physics_process(false)
	partie.phase = "en_cours"
	partie.fin_ms = Time.get_ticks_msec() + 180000
	partie.get_node("Cubes").set_physics_process(false)
	partie._inscrire_kart(-101, "Chercheur", 0)
	partie._inscrire_kart(-102, "Cible", 1)
	var arbre = partie.get_node("Venerarbre")
	var combat = partie.get_node("Combat")
	var spot: Marker3D = partie.get_node("Arene/Bosquet2")
	arbre.position_arbre = spot.position
	arbre.arbre_visible = true
	arbre.publier()
	var chercheur: Kart = partie.get_node("Karts/-101")
	var cible: Kart = partie.get_node("Karts/-102")
	combat.teleporter(-101, Transform3D(Basis.IDENTITY, spot.position + Vector3(0, 0, 7)))
	combat.teleporter(-102, Transform3D(Basis.IDENTITY, spot.position + Vector3(0, 0, -20)))
	cible.course_bloquee = true
	combat.etats[-102].protection = 0
	partie.get_node("Pouvoirs").recharge[-101] = Time.get_ticks_msec() + 60000
	arbre.tir_effectue.connect(func(id: int):
		if id == -101: tirs += 1)
	var depart := chercheur.position
	var limite := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < limite and combat.etats[-102].pv == 100:
		await physics_frame
	var bon: bool = arbre.est_actif(-101) and chercheur.position.distance_to(depart) > 2 and tirs > 0 and combat.etats[-102].pv < 100
	print("Bot Vénérarbre : actif=%s, parcours=%.2f m, tirs=%d, PV cible=%d" % [arbre.est_actif(-101), chercheur.position.distance_to(depart), tirs, combat.etats[-102].pv])
	partie.queue_free()
	await process_frame
	quit(0 if bon else 1)
