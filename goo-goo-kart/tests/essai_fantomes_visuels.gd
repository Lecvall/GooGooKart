extends SceneTree
## godot --headless --path goo-goo-kart -s res://tests/essai_fantomes_visuels.gd
const PILOTES := preload("res://karts/pilotes.gd")
const KART := preload("res://karts/kart.tscn")
const OR := preload("res://karts/or.tres")
var erreurs := 0
var verifications := 0


func _initialize() -> void:
	executer.call_deferred()


func verifier(condition: bool, message: String) -> void:
	verifications += 1
	if not condition:
		erreurs += 1
		printerr("ÉCHEC : ", message)


func opacite(kart: Kart) -> float:
	var mat: Material = kart.get_node("KartRig").modele.get_node("Body/Carrosserie").get_active_material(0)
	return mat.albedo_color.a if mat is BaseMaterial3D else mat.get_shader_parameter("opacite_fantome")


func actualiser(kart: Kart) -> void:
	kart.get_node("KartRig")._process(1.0)


func executer() -> void:
	var joueur := KART.instantiate() as Kart
	joueur.skin = PILOTES.skin(6)
	root.add_child(joueur)
	joueur.set_physics_process(false)
	var camera := KartCamera.new()
	camera.cible = joueur
	root.add_child(camera)
	camera.set_process(false)
	camera.position = Vector3(0, 1.8, 5)
	camera.look_at(Vector3(0, 0.7, 0))
	camera.current = true
	var joueur_mat: Material = joueur.get_node("KartRig").modele.get_node("Body/Carrosserie").get_active_material(0)
	var or_initial := OR.albedo_color
	for indice in PILOTES.FICHES.size():
		for finition in ["or", "argent", "bronze", "diamant"]:
			var kart := KART.instantiate() as Kart
			kart.skin = PILOTES.skin(indice)
			kart.fantome = true
			kart.position = Vector3(5, 0, -8)
			var rig := kart.get_node("KartRig") as KartRig
			rig.dore = finition == "or"
			rig.medaille = finition if finition != "or" else ""
			var calques := Vector2i(kart.collision_layer, kart.collision_mask)
			root.add_child(kart)
			kart.set_physics_process(false)
			actualiser(kart)
			verifier(is_equal_approx(opacite(kart), 0.78), "%d %s : alpha réel au loin" % [indice, finition])
			var mat: Material = rig.modele.get_node("Body/Carrosserie").get_active_material(0)
			if finition == "or":
				verifier(mat != OR and mat.albedo_color.r == OR.albedo_color.r and mat.metallic == OR.metallic and mat.emission == OR.emission, "or dupliqué, couleur/métal/émission conservés")
			else:
				var peinture := rig.modele.get_node("Body/Carrosserie") as MeshInstance3D
				verifier(mat.get_shader_parameter("repere_carrosserie") == Projection(peinture.transform), "repère du motif préservé dans la copie alpha")
				if finition == "diamant":
					verifier(mat.shader == preload("res://karts/livrees/diamant.gdshader") and mat.get_shader_parameter("cristal").is_equal_approx(Color("#52efff")), "cristal cyan préservé dans la copie alpha")
				else:
					verifier(mat.get_shader_parameter("bronze") == (finition == "bronze"), "palette préservée dans la copie alpha")
			verifier(joueur.get_node("KartRig").modele.get_node("Body/Carrosserie").get_active_material(0) == joueur_mat, "matériau du joueur intact")
			kart.position = Vector3.ZERO
			actualiser(kart)
			verifier(opacite(kart) <= 0.05 and kart.visible and rig.visible, "superposition atténuée sans masquer le fantôme")
			for mi: MeshInstance3D in rig.modele.find_children("*", "MeshInstance3D", true, false):
				for surface in mi.mesh.get_surface_count():
					var m := mi.get_active_material(surface)
					verifier((m is BaseMaterial3D and m.albedo_color.a <= 0.05) or (m is ShaderMaterial and m.get_shader_parameter("opacite_fantome") <= 0.05), "toutes les surfaces, pilote et roues inclus, s'atténuent")
			for sprite: Sprite3D in rig.modele.find_children("*", "Sprite3D", true, false):
				verifier(sprite.modulate.a <= 0.05, "pilote sprite atténué")
			kart.position = Vector3(0, 0, 2.4)
			actualiser(kart)
			verifier(opacite(kart) <= 0.05, "fantôme dans l'axe caméra atténué")
			kart.position = Vector3(5, 0, -8)
			actualiser(kart)
			verifier(is_equal_approx(opacite(kart), 0.78), "réapparition au loin sans masquage durable")
			for i in 5:
				rig.appliquer_couleur()
			verifier(is_equal_approx(opacite(kart), 0.78), "alpha non cumulatif après recolorations")
			rig.charger_skin(kart.skin)
			verifier(is_equal_approx(opacite(kart), 0.78), "alpha conservé après changement de modèle")
			verifier(Vector2i(kart.collision_layer, kart.collision_mask) == calques and kart.position == Vector3(5, 0, -8), "aucun déplacement ni changement de collisions")
			kart.free()
	verifier(OR.albedo_color == or_initial and OR.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED, "ressource Or partagée inchangée")
	verifier(joueur_mat.albedo_color.a == 1.0 and joueur_mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED, "joueur toujours opaque")
	camera.free()
	joueur.free()
	await process_frame
	print("FANTÔMES VISUELS : %d vérifications, %d échecs ; alpha Compatibility, proximité, caméra, retour, isolation." % [verifications, erreurs])
	quit(int(erreurs > 0))
