## Contrôle ciblé avec le vrai KartRig, le casque de la vitrine et les chenilles.
extends SceneTree

var echecs := 0


func _initialize() -> void:
	executer.call_deferred()


func verifier(ok: bool, texte: String) -> void:
	if not ok:
		echecs += 1
		push_error(texte)


func executer() -> void:
	for indice in [4, 5]:
		essayer(indice)
	print("Margeniol et Vinaigre • %d échec(s)" % echecs)
	quit(int(echecs > 0))


func essayer(indice: int) -> void:
	var tortue := indice == 5
	var kart := preload("res://karts/kart.tscn").instantiate() as Kart
	kart.skin = preload("res://karts/pilotes.gd").skin(indice)
	kart.skin.echelle_casque = Vector3.ONE * 1.04
	root.add_child(kart)
	kart.set_physics_process(false)
	var rig := kart.get_node("KartRig") as KartRig
	rig.set_physics_process(false)
	var modele := rig.pilote.get_node("Personnage") as Node3D
	var os := modele.find_child("Skeleton3D", true, false) as Skeleton3D
	var lecteur := modele.get_node("AnimationPlayer") as AnimationPlayer
	var dessin := os.get_node("Pilote") as MeshInstance3D
	verifier(dessin.skin.get_bind_count() == os.get_bone_count(), "Liaisons du skin")
	verifier(lecteur.get_animation("Marche").loop_mode == Animation.LOOP_LINEAR, "Boucle de marche")
	verifier(dessin.mesh.get_surface_count() == 2, "Deux surfaces attendues")
	for i in 2:
		var mat := dessin.get_active_material(i) as StandardMaterial3D
		verifier(mat.vertex_color_use_as_albedo, "Couleurs de sommets")
		if i == 1 and tortue:
			verifier(mat.normal_enabled and mat.normal_texture and mat.albedo_texture, "Laine et duvet")
		elif i == 1:
			verifier(mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and
					is_equal_approx(mat.albedo_color.a, .62), "Verre")
	if tortue:
		var chenilles := rig.modele.get_node("Chenilles/chenilles") as MeshInstance3D
		var avance := chenilles.find_blend_shape_by_name("Avance")
		kart.vitesse_avant = 1.0
		rig.modele._physics_process(.02)
		verifier(chenilles.get_blend_shape_value(avance) > .01, "Défilement des chenilles")
		kart.vitesse_avant = 0.0
	for direction: float in [0., -1., -.5, .5, 1., 0.]:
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
			var cible := Vector3(signe*.269, .545, -.300) if tortue else Vector3(signe*.256, .471, -.328)
			verifier(pied.distance_to(cible) < .001, "Appui " + cote + str(pied))
			var main := (rig.pilote.transform * modele.transform * os.get_bone_global_pose(
					os.find_bone("Main"+cote))).origin
			var prise := Vector3(.144,.011,.069) if tortue else Vector3(.15,.027,.014)
			verifier(absf(main.distance_to(Vector3(0,.61,-.15)) - prise.length()) < .002, "Prise " + cote)
		for ajout in [Vector3.ZERO, Vector3(.045,-.12,.06)]:
			rig.tete.rotation += ajout
			rig.pilote._process(1./60.)
			var pivot := modele.transform * os.get_bone_global_pose(os.find_bone("Tete"))
			var cible := Vector3(.10,.30,-.20)
			var ecart := (pivot * (Basis(Vector3.UP, PI) * cible)).distance_to(rig.tete.transform * cible)
			verifier(ecart < .0001, "Décalage de la coiffe %f" % ecart)
		print(os.get_parent().name, " • ", lecteur.assigned_animation, " • ", rig.tete.position)
	kart.free()
