extends SceneTree
## godot --headless --path goo-goo-kart -s res://tests/essai_qualite.gd

class Partie extends Node3D:
	var course
	var phase := "attente"
	var journal := false

var erreurs := 0

func _initialize() -> void:
	essayer.call_deferred()

func verifier(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		erreurs += 1

func essayer() -> void:
	var commandes := root.get_node("Commandes")
	var initial: int = commandes.qualite
	var echelle := root.scaling_3d_scale
	var partie := Partie.new()
	root.add_child(partie)
	var arene := Node3D.new()
	arene.name = "Arene"
	var lumiere := DirectionalLight3D.new()
	lumiere.shadow_enabled = true
	arene.add_child(lumiere)
	partie.add_child(arene)
	commandes.qualite = 2
	var qualite = load("res://core/qualite_adaptative.gd").new()
	partie.add_child(qualite)
	verifier(not lumiere.shadow_enabled, "Basse en Bataille")
	arene.free()
	# Comme sur un client réseau, la piste arrive après le nœud Qualite.
	partie.course = load("res://modes/course/course.gd").new()
	partie.add_child(partie.course)
	for id in ["blocus_2", "googoo"]:
		if partie.course.piste:
			partie.course.piste.free()
		var piste = load("res://modes/course/%s/%s.tscn" % [id, id]).instantiate()
		partie.course.piste = piste
		partie.add_child(piste)
		var soleil := piste.find_children("*", "DirectionalLight3D", true, false)[0] as DirectionalLight3D
		var mode := soleil.directional_shadow_mode
		await process_frame
		verifier(not soleil.shadow_enabled, "Basse sur " + id)
		for niveau in [4, 3, 1, 0, -1, 2]:
			commandes.qualite = niveau
			commandes.graphismes_changes.emit()
			verifier(soleil.shadow_enabled == (niveau < 2), "Ombres sur " + id)
			var distance := 80.0 if id == "blocus_2" else 145.0
			verifier(soleil.directional_shadow_max_distance == (60.0 if niveau >= 1 else distance), "Portée sur " + id)
			verifier(root.scaling_3d_scale == (0.5 if niveau == 4 else 0.75 if niveau == 3 else echelle), "Échelle")
			verifier(qualite.automatique == (niveau == -1), "Mode automatique")
			if niveau < 1:
				verifier(soleil.directional_shadow_mode == mode, "Cascades restaurées")
			if niveau == -1:
				# Deux fenêtres lentes par palier, sans attendre en temps réel.
				partie.phase = "en_cours"
				for i in 4:
					qualite._debut_fenetre = Time.get_ticks_usec() - 2100000
					qualite._precedent = Time.get_ticks_usec() - 100000
					qualite._process(0.1)
					verifier(qualite.niveau == [0, 1, 1, 2][i], "Progression automatique")
				verifier(not soleil.shadow_enabled, "Baisse automatique sur " + id)
				qualite._images = 1
				qualite._cumul_ms = 80.0
				partie.phase = "attente"
		verifier(qualite._images == 0 and qualite._cumul_ms == 0.0, "Fenêtre réinitialisée")
	commandes.qualite = 4
	commandes.graphismes_changes.emit()
	partie.free()
	verifier(root.scaling_3d_scale == echelle, "Retour au menu")
	commandes.qualite = initial
	print("Qualité : ", erreurs, " erreur(s)")
	quit(int(erreurs > 0))
