## Parcours clavier de la galerie et changement de skin sur un même KartRig.
extends SceneTree

const PILOTES := preload("res://karts/pilotes.gd")
const FACE := Basis(Vector3.UP, PI)

var erreurs := 0


func _initialize() -> void:
	executer.call_deferred()


func verifier(ok: bool, detail: String) -> void:
	if not ok:
		erreurs += 1
		push_error(detail)


func touche(code: Key) -> void:
	for presse in [true, false]:
		var evenement := InputEventKey.new()
		evenement.keycode = code
		evenement.pressed = presse
		root.push_input(evenement, true)


func galerie() -> void:
	var accueil := preload("res://tests/atelier_pilotes.tscn").instantiate()
	root.add_child(accueil)
	await process_frame
	verifier(accueil.grille.get_child_count() == PILOTES.FICHES.size(), "Nombre de cartes")
	for i in PILOTES.FICHES.size():
		var carte := accueil.grille.get_child(i) as Button
		var id := PILOTES.id(i)
		carte.grab_focus()
		touche(KEY_ENTER)
		await process_frame
		var atelier = accueil.atelier
		verifier(atelier != null, "Ouverture de " + id)
		if atelier == null:
			continue
		var fichier := "atelier_googoo.tscn" if id == &"googoo" else "atelier_%s_rig.tscn" % id
		verifier(atelier.scene_file_path.get_file() == fichier, "Scène de " + id)
		verifier(atelier.mode == 0 and atelier.get_node("Pilote").visible, "T-pose de " + id)
		touche(KEY_S)
		verifier(atelier.squelette.button_pressed, "Squelette de " + id)
		for mode in range(1, 5):
			touche(KEY_1 + mode)
			await process_frame
			verifier(atelier.mode == mode, "Mode %d de %s" % [mode, id])
			if mode == 1:
				verifier(atelier.lecteur.current_animation == "Marche", "Marche de " + id)
			else:
				verifier(atelier.get_node("Kart").visible, "Kart de " + id)
				var clip: String = ["Conduite", "Gauche", "Droite"][mode - 2]
				verifier(atelier.conducteur.lecteur.assigned_animation == clip, clip + " de " + id)
		touche(KEY_K)
		verifier(not atelier.get_node("Kart/Body/Carrosserie").visible, "Masquage de " + id)
		if i % 2:
			accueil.get_node("Retour").pressed.emit()
		else:
			touche(KEY_ESCAPE)
		await process_frame
		verifier(accueil.atelier == null and carte.has_focus(), "Retour de " + id)
	accueil.free()


func changements() -> void:
	var kart := preload("res://karts/kart.tscn").instantiate() as Kart
	root.add_child(kart)
	kart.set_physics_process(false)
	var rig := kart.get_node("KartRig") as KartRig
	rig.set_physics_process(false)
	for i in PILOTES.FICHES.size():
		var id := PILOTES.id(i)
		var skin := PILOTES.skin(i)
		skin.echelle_casque = Vector3.ONE * 1.04
		rig.charger_skin(skin)
		await process_frame
		var source := rig.pilote.get_node("Personnage") as Node3D
		var os := source.find_child("Skeleton3D", true, false) as Skeleton3D
		var lecteur := source.get_node("AnimationPlayer") as AnimationPlayer
		var lie := false
		for morceau: MeshInstance3D in os.find_children("*", "MeshInstance3D", true, false):
			if morceau.visible and morceau.skin and morceau.skin.get_bind_count() == os.get_bone_count():
				lie = true
		verifier(lie and os.find_bone("Tete") >= 0, "Peau et os de " + id)
		for nom in ["Marche", "Conduite", "Gauche", "Droite"]:
			verifier(lecteur.has_animation(nom), nom + " de " + id)
		verifier(lecteur.get_animation("Marche").loop_mode == Animation.LOOP_LINEAR, "Boucle de " + id)
		rig.tete.rotation = Vector3(.045, -.21, .06)
		rig.pilote._process(.02)
		var pivot := source.transform * os.get_bone_global_pose(os.find_bone("Tete"))
		verifier(pivot.is_equal_approx(rig.tete.transform * Transform3D(FACE, Vector3.ZERO)), "Regard de " + id)
		verifier(pivot.basis.get_scale().is_equal_approx(skin.echelle_casque), "Casque de " + id)
		print(id, " • ", os.get_bone_count(), " os • ", lecteur.get_animation_list())
	kart.free()


func executer() -> void:
	await galerie()
	await changements()
	print("Ateliers et changements de pilote • %d erreur(s)" % erreurs)
	quit(int(erreurs > 0))
