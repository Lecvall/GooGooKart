## Contrat KartRig, matériaux et anciens nœuds indépendants du mode à pied.
extends SceneTree

const PILOTES := preload("res://karts/pilotes.gd")
const FACE := Basis(Vector3.UP, PI)

var echecs := 0


func _initialize() -> void:
	executer.call_deferred()


func verifier(ok: bool, texte: String) -> void:
	if not ok:
		echecs += 1
		push_error(texte)


func executer() -> void:
	for i in PILOTES.FICHES.size():
		if PILOTES.id(i) in [&"remy", &"dj_alpinus"]:
			controler(i)
	print("Rémy et DJ Alpinus • %d échec(s)" % echecs)
	quit(int(echecs > 0))


func controler(indice: int) -> void:
	var id := PILOTES.id(indice)
	var dj := id == &"dj_alpinus"
	var rigide := load("res://karts/visual/modele_%s_rigide.tscn" % id).instantiate() as Node3D
	var ancien := rigide.get_node("Body/Driver")
	verifier(ancien.has_node("Head/Lunettes" if dj else "Head/Tete"), "Tête rigide " + id)
	if dj:
		verifier(ancien.has_node("Bijou"), "Bijou indépendant")
	rigide.free()
	var kart := preload("res://karts/kart.tscn").instantiate() as Kart
	kart.skin = PILOTES.skin(indice)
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
	var attendus := ["peau", "pelage", "verres", "or"] if dj else ["couleurs"]
	for surface in dessin.mesh.get_surface_count():
		var mat := dessin.get_active_material(surface) as StandardMaterial3D
		verifier(mat.vertex_color_use_as_albedo, "Couleurs des sommets")
		if mat.resource_path.ends_with("/pelage.tres"):
			verifier(mat.uv1_triplanar and mat.albedo_texture == preload("res://assets/pilotes/dj_alpinus/pelage.png"),
					"Texture triplanaire historique de DJ")
			var couleurs: PackedColorArray = dessin.mesh.surface_get_arrays(surface)[Mesh.ARRAY_COLOR]
			var bruns := 0
			for teinte in couleurs:
				if teinte.r > teinte.g and teinte.g > teinte.b:
					bruns += 1
			verifier(bruns > couleurs.size() * .95, "Pelage brun de DJ")
		attendus.erase(mat.resource_path.get_file().get_basename())
	verifier(attendus.is_empty(), "Matériaux de " + id)
	if dj:
		var centre := rig.tete.position
		rig.pilote._process(.02375)
		verifier(absf(rig.tete.position.x - centre.x - .013125) < .00001, "Amplitude du tic")
		rig.pilote._process(.20)
		verifier(rig.tete.position.is_equal_approx(centre), "Retour du tic")
	else:
		verifier(rig.modele.has_node("Body/Medaillon"), "Médaillon")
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
			var appui := Vector3(signe*.32, .47, -.291) if dj else Vector3(signe*.296, .452, -.299)
			verifier(pied.distance_to(appui) < .001, "Appui " + cote)
			var main := (rig.pilote.transform * modele.transform * os.get_bone_global_pose(
					os.find_bone("Main"+cote))).origin
			var centre := Vector3(0, .61, -.15)
			var prise := Vector3(.164,.056,.070) if dj else Vector3(.145,.044,.031)
			verifier(absf(main.distance_to(centre) - prise.length()) < .002, "Volant " + cote)
		for ajout in [Vector3.ZERO, Vector3(.045,-.12,.06)]:
			rig.tete.rotation += ajout
			rig.pilote._process(1./60.)
			var pivot := modele.transform * os.get_bone_global_pose(os.find_bone("Tete"))
			var cible := rig.tete.transform * Transform3D(FACE, Vector3.ZERO)
			verifier(pivot.is_equal_approx(cible), "Décalage de tête " + id)
		print(id, " • ", lecteur.assigned_animation, " • ", rig.tete.position)
	kart.free()
