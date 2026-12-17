## Contrôle ciblé des trois squelettes et des pouvoirs de Hmigo et Carbo-man.
extends SceneTree

const PILOTES := preload("res://karts/pilotes.gd")
var echecs := 0


func _initialize() -> void:
	executer.call_deferred()


func verifier(ok: bool, texte: String) -> void:
	if not ok:
		echecs += 1
		push_error(texte)


func executer() -> void:
	for id in [&"hmigo", &"carbo", &"aleatoire"]:
		verifier_pilote(id)
	var bras := preload("res://effets/hmigo_bras.tscn").instantiate()
	root.add_child(bras)
	for longueur in [1.0, 7.0, 2.0]:
		bras.actualiser({"longueur": longueur})
		for cote in ["D","G"]:
			var signe := 1 if cote == "D" else -1
			var gant := bras.get_node("Gant"+cote) as Node3D
			var manche := bras.get_node("Manche"+cote) as Node3D
			verifier(is_equal_approx(manche.scale.x, longueur - .16), "Extension "+cote)
			verifier(is_equal_approx(gant.position.x, signe * (longueur - .16)), "Gant "+cote)
			verifier(gant.scale.is_equal_approx(Vector3.ONE), "Volume du gant")
	bras.free()
	var glisse := preload("res://effets/carbo_glissade.tscn").instantiate()
	root.add_child(glisse)
	for i in 5:
		glisse._process(.08)
		glisse.position.z -= .2
		glisse.actualiser({"restant": 2.0})
	verifier(glisse.has_node("Modele/Tete"), "Tête de la glissade")
	verifier(glisse.traines.multimesh.visible_instance_count == 5, "Sauce")
	verifier(glisse.gouttes.multimesh.visible_instance_count == 10, "Lardons")
	glisse.free()
	print("Trois pilotes et deux effets • %d échec(s)" % echecs)
	quit(int(echecs > 0))


func verifier_pilote(id: StringName) -> void:
	var kart := preload("res://karts/kart.tscn").instantiate() as Kart
	kart.skin = PILOTES.skin(PILOTES.FICHES.find(PILOTES.fiche_par_id(id)))
	kart.skin.echelle_casque = Vector3.ONE * 1.04
	root.add_child(kart)
	kart.set_physics_process(false)
	var rig := kart.get_node("KartRig") as KartRig
	rig.set_physics_process(false)
	var modele := rig.pilote.get_node("Personnage") as Node3D
	var os := modele.find_child("Skeleton3D", true, false) as Skeleton3D
	var lecteur := modele.get_node("AnimationPlayer") as AnimationPlayer
	for dessin: MeshInstance3D in os.find_children("*", "MeshInstance3D", true, false):
		verifier(dessin.skin.get_bind_count() == os.get_bone_count(), "Liaisons du skin")
	verifier(os.get_bone_count() == 22, "Nombre d’os")
	verifier(lecteur.get_animation("Marche").loop_mode == Animation.LOOP_LINEAR, "Boucle")
	for direction: float in [0., -.5, -1., 1., .5, 0.]:
		kart.volant = direction
		for i in 100:
			rig._physics_process(1./60.)
			rig.pilote._process(1./60.)
		var attendu := "Conduite" if direction == 0 else ("Gauche" if direction < 0 else "Droite")
		verifier(lecteur.assigned_animation == attendu, "Braquage " + attendu)
		for cote in [".L", ".R"]:
			var signe := -1 if cote == ".L" else 1
			var local := rig.pilote.transform * modele.transform
			var pied := (local * os.get_bone_global_pose(os.find_bone("Pied"+cote))).origin
			verifier(pied.distance_to(Vector3(signe*.314, .457, -.396)) < .001, "Appui " + cote)
			var main := (local * os.get_bone_global_pose(os.find_bone("Main"+cote))).origin
			var centre := Vector3(0, .61, -.15)
			verifier(absf(main.distance_to(centre) - .157) < .002, "Prise du volant " + cote)
		for ajout in [Vector3.ZERO, Vector3(.045,-.12,.06)]:
			rig.tete.rotation += ajout
			rig.pilote._process(1./60.)
			var pivot := modele.transform * os.get_bone_global_pose(os.find_bone("Tete"))
			var tete := pivot * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
			verifier(tete.is_equal_approx(rig.tete.transform), "Orientation du visage")
	if id == &"aleatoire":
		var dessin := rig.pilote.get_node("Pilote")
		verifier(dessin.faces.size() == 8 and not dessin.relief.visible, "Huit dessins")
		dessin._process(.1)
		var attendu := rig.tete.global_transform * (Vector3.UP * .217)
		verifier(dessin.global_position.distance_to(attendu) < .001, "Pivot de la planche")
	print(id, " • ", os.get_bone_count(), " os • ", lecteur.get_animation_list())
	kart.free()
