extends SceneTree
## godot --headless --path goo-goo-kart -s res://tests/essai_etiquettes_fantomes.gd
var erreurs := 0
var controles := 0


func _initialize() -> void:
	executer.call_deferred()


func verifier(condition: bool, message: String) -> void:
	controles += 1
	if not condition:
		erreurs += 1
		printerr("ÉCHEC : ", message)


func executer() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0, 1.8, 5)
	camera.current = true
	for fantome in [false, true]:
		var kart: Kart = load("res://karts/kart_reseau.tscn").instantiate()
		kart.en_course = true
		kart.fantome = fantome
		kart.get_node("Pseudo").text = "Bot argent" if fantome else "Joueur"
		kart.get_node("Pseudo/Nom").modulate = Color("c0d0e2")
		root.add_child(kart)
		kart.set_physics_process(false)
		var etiquette := kart.get_node("Pseudo") as Node3D
		var nom := etiquette.get_node("Nom") as Label3D
		etiquette._mesurer()
		verifier(nom.modulate.a == 1.0 and etiquette.scale.is_equal_approx(Vector3.ONE), "départ commun : étiquette entièrement lisible")
		kart.position.z = 2.4
		etiquette._mesurer()
		if fantome:
			verifier(nom.modulate.a <= 0.4 and nom.modulate.a > 0.0, "étiquette proche atténuée sans disparaître")
			verifier(etiquette.scale.x < 0.7, "étiquette proche réduite")
		else:
			verifier(nom.modulate.a == 1.0 and etiquette.scale.is_equal_approx(Vector3.ONE), "étiquette normale inchangée près de la caméra")
		verifier(nom.modulate.r == Color("c0d0e2").r and nom.modulate.b == Color("c0d0e2").b, "couleur du nom conservée")
		kart.position.z = -6.0
		etiquette._mesurer()
		verifier(nom.modulate.a == 1.0 and etiquette.scale.is_equal_approx(Vector3.ONE), "éloignement : taille et opacité rétablies")
		kart.position.z = -40.0
		etiquette._mesurer()
		verifier(nom.modulate.a == 0.0 and not nom.visible, "fondu lointain historique conservé")
		kart.free()
	camera.free()
	await process_frame
	print("ÉTIQUETTES : %d contrôles, %d échecs." % [controles, erreurs])
	quit(int(erreurs > 0))
