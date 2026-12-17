## Contrat Godot du pilote. Simule KartRig puis les corrections de la vitrine.
extends SceneTree

var echecs := 0


func _initialize() -> void:
	executer.call_deferred()


func verifier(ok: bool, texte: String) -> void:
	if not ok:
		echecs += 1
		push_error(texte)


func executer() -> void:
	var kart := preload("res://karts/kart.tscn").instantiate() as Kart
	kart.skin = preload("res://karts/pilotes.gd").skin(0)
	kart.skin.echelle_casque = Vector3.ONE * 1.04
	root.add_child(kart)
	kart.set_physics_process(false)
	var rig := kart.get_node("KartRig") as KartRig
	rig.set_physics_process(false)
	var modele := rig.pilote.get_node("Personnage") as Node3D
	var os := modele.get_node("GooGoo/Skeleton3D") as Skeleton3D
	var lecteur := modele.get_node("AnimationPlayer") as AnimationPlayer
	var dessin := os.get_node("Pilote") as MeshInstance3D
	verifier(dessin.skin.get_bind_count() == os.get_bone_count(), "Liaisons du skin")
	verifier(lecteur.get_animation("Marche").loop_mode == Animation.LOOP_LINEAR, "Boucle de marche")
	for direction: float in [0., -1., 1., 0.]:
		kart.volant = direction
		for i in 100:
			rig._physics_process(1./60.)
			rig.pilote._process(1./60.)
		var attendu := "Conduite" if direction == 0 else ("Gauche" if direction < 0 else "Droite")
		verifier(lecteur.assigned_animation == attendu, "Braquage " + attendu)
		for cote in [".L", ".R"]:
			var signe := -1 if cote == ".L" else 1
			var pied := (rig.pilote.transform * modele.transform * os.get_bone_global_pose(
					os.find_bone("Pied"+cote))).origin
			verifier(pied.distance_to(Vector3(signe*.314, .457, -.396)) < .001, "Appui " + cote)
			var main := (rig.pilote.transform * modele.transform * os.get_bone_global_pose(
					os.find_bone("Main"+cote))).origin
			var centre := Vector3(0, .61, -.15)
			verifier(absf(main.distance_to(centre) - .157) < .002, "Prise du volant " + cote)
		# La tête et le jet doivent suivre exactement le marqueur, y compris en virage.
		for ajout in [Vector3.ZERO, Vector3(.045,-.12,.06)]:
			rig.tete.rotation += ajout
			rig.pilote._process(1./60.)
			var pivot := modele.transform * os.get_bone_global_pose(os.find_bone("Tete"))
			var jet := Vector3(-.22,.05,-.42)
			var ecart := (pivot * (Basis(Vector3.UP, PI) * jet)).distance_to(rig.tete.transform * jet)
			verifier(ecart < .0001, "Décalage du jet %f" % ecart)
		print(attendu, " • ", lecteur.assigned_animation, " • ", rig.tete.position)
	kart.free()
	print("Pilote GooGoo • %d échec(s)" % echecs)
	quit(int(echecs > 0))
