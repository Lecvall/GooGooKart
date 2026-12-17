extends SceneTree
## godot --headless --path goo-goo-kart -s res://tests/essai_livrees_medailles.gd
## Vérifie le contrat avant ready, les huit pilotes et le modèle par défaut.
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


func signatures(racine: Node) -> Dictionary:
	var resultat := {}
	var index := 0
	for mi: MeshInstance3D in racine.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i)
			var signature: Array = [mat.get_class(), mat.resource_name]
			if mat is BaseMaterial3D:
				signature.append_array([mat.albedo_color, mat.albedo_texture, mat.metallic,
					mat.roughness, mat.emission, mat.emission_enabled])
			elif mat is ShaderMaterial:
				signature.append(mat.shader)
			resultat["%d/%d" % [index, i]] = signature
		index += 1
	return resultat


func executer() -> void:
	var originaux: Array[Node3D] = []
	var signatures_originales: Array[Dictionary] = []
	for indice in range(-1, PILOTES.FICHES.size()):
		var skin: KartSkin = PILOTES.skin(indice) if indice >= 0 else null
		var original: Node3D = skin.instancier() if skin else preload("res://karts/visual/modele_googoo.tscn").instantiate()
		originaux.append(original)
		signatures_originales.append(signatures(original))
		for finition in ["normal", "or", "argent", "bronze", "diamant"]:
			var kart := KART.instantiate() as Kart
			kart.skin = skin
			kart.couleur = Color("d92e62")
			var rig := kart.get_node("KartRig") as KartRig
			# dore vrai vérifie explicitement la priorité des nouvelles médailles.
			rig.dore = finition != "normal"
			rig.medaille = finition if finition in ["argent", "bronze", "diamant"] else ""
			var stats := kart.stats
			var calques := Vector2i(kart.collision_layer, kart.collision_mask)
			root.add_child(kart)
			kart.set_physics_process(false)
			var pilote := rig.modele.get_node("Body/Driver")
			var origine_pilote := original.get_node("Body/Driver")
			if finition != "or":
				verifier(signatures(pilote) == signatures(origine_pilote), "%d %s : pilote inchangé" % [indice, finition])
			var paint := rig.modele.get_node("Body/Carrosserie") as MeshInstance3D
			if finition in ["argent", "bronze", "diamant"]:
				verifier(paint.get_active_material(0) is ShaderMaterial, "%d %s : shader de livrée" % [indice, finition])
				var mat := paint.get_active_material(0) as ShaderMaterial
				if finition == "diamant":
					verifier(mat.shader == preload("res://karts/livrees/diamant.gdshader") and mat.get_shader_parameter("cristal").is_equal_approx(Color("#52efff")), "Diamant : shader et cyan cristal")
				else:
					verifier(mat.get_shader_parameter("bronze") == (finition == "bronze"), "%s : bonne palette" % finition)
				verifier(not mat.get_shader_parameter("accent"), "peinture distincte des accents")
				verifier(paint.get_active_material(1).get_shader_parameter("accent"), "armature contrastée")
				verifier(paint.get_active_material(2) == original.get_node("Body/Carrosserie").get_active_material(2), "détails mécaniques conservés")
				for mi: MeshInstance3D in rig.modele.find_children("*", "MeshInstance3D", true, false):
					mi.transparency = 0.22
				# Le changement de couleur réseau doit conserver la livrée.
				kart.couleur = Color.LIME_GREEN
				verifier(paint.get_active_material(0).shader == mat.shader, "livrée conservée après recoloration")
				verifier(is_equal_approx(paint.transparency, 0.22), "transparence du fantôme conservée")
				# Le chargement d'un skin recrée la livrée sur le nouveau modèle.
				rig.charger_skin(skin)
				verifier(rig.modele.get_node("Body/Carrosserie").get_active_material(0) is ShaderMaterial, "livrée conservée après chargement du skin")
			elif finition == "or":
				for mi: MeshInstance3D in rig.modele.get_node("Body").find_children("*", "MeshInstance3D", true, false):
					for surface in mi.mesh.get_surface_count():
						verifier(mi.get_active_material(surface) == OR, "or historique inchangé, pilote compris")
			else:
				var couleur_attendue: Color = kart.couleur if paint.get_active_material(0).resource_name == "Paint" else original.get_node("Body/Carrosserie").get_active_material(0).albedo_color
				verifier(paint.get_active_material(0) is BaseMaterial3D and paint.get_active_material(0).albedo_color.is_equal_approx(couleur_attendue), "%d couleur du joueur normal conservée" % indice)
			for roue in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
				verifier(signatures(rig.modele.get_node(roue)) == signatures(original.get_node(roue)), "pneus inchangés")
			verifier(kart.stats == stats and Vector2i(kart.collision_layer, kart.collision_mask) == calques, "physique inchangée")
			kart.free()
	# Vérification globale après toutes les variantes : ressources partagées intactes.
	for i in originaux.size():
		verifier(signatures(originaux[i]) == signatures_originales[i], "aucune mutation des matériaux partagés")
		originaux[i].free()
	await process_frame
	print("LIVRÉES : %d vérifications, %d échecs ; 8 pilotes + modèle par défaut, normal/or/argent/bronze/diamant." % [verifications, erreurs])
	quit(int(erreurs > 0))
