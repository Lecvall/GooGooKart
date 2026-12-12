## godot --headless --path goo-goo-kart --script res://tests/essai_visuels_venerarbre.gd
extends SceneTree

const PILOTES := preload("res://karts/pilotes.gd")
const PILOTE := preload("res://effets/pilote_a_pied.gd")
const ARME := preload("res://effets/fusil_venerarbre.gd")
const APPARITION := preload("res://effets/apparition_venerarbre.gd")

var _erreurs := 0


func _initialize() -> void:
	_essayer.call_deferred()


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		_erreurs += 1
		printerr("Échec : ", message)


func _budget(noeud: Node3D) -> Vector2i:
	var total := Vector2i.ZERO
	for piece: MeshInstance3D in noeud.find_children("*", "MeshInstance3D", true, false):
		if not piece.is_visible_in_tree():
			continue
		var mesh := piece.mesh
		total.x += mesh.get_surface_count()
		if mesh is ArrayMesh:
			for i in mesh.get_surface_count():
				total.y += maxi(mesh.surface_get_array_index_len(i), mesh.surface_get_array_len(i)) / 3
		else:
			total.y += mesh.get_faces().size() / 3
	return total


func _essayer() -> void:
	var pilote := PILOTE.new()
	pilote.configurer(3, Color.WHITE)
	root.add_child(pilote)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(3, 2, -3)
	var tete := pilote.find_child("Tete", true, false) as Node3D
	var hanche := pilote.find_child("CuisseG", true, false) as Node3D
	for i in PILOTES.FICHES.size():
		pilote.configurer(i, Color(PILOTES.FICHES[i].combinaison))
		pilote.configurer(i, Color(PILOTES.FICHES[i].combinaison))
		_verifier(tete.get_child_count() == 1, "une tête par pilote")
		pilote.animer(0, false, 1)
		var semelle := pilote.find_child("BotteG", true, false) as MeshInstance3D
		var boite := semelle.global_transform * semelle.get_aabb()
		_verifier(absf(boite.position.y) < 0.003, "semelles au sol")
		var sommet := 0.0
		for morceau: VisualInstance3D in tete.find_children("*", "VisualInstance3D", true, false):
			var limites := morceau.global_transform * morceau.get_aabb()
			sommet = maxf(sommet, limites.end.y)
		_verifier(absf(sommet - 1.8) < 0.02, "hauteur de %s : %.3f m" % [PILOTES.FICHES[i].nom, sommet])
		var repos := hanche.transform
		for pas in 9:
			pilote.animer(4.5, true, 1.0 / 60.0)
		_verifier(not repos.is_equal_approx(hanche.transform), "articulation de la marche")
		var cout := _budget(pilote)
		print("%s : %d surfaces, %d triangles%s." % [PILOTES.FICHES[i].nom, cout.x, cout.y,
			" + 1 sprite de 2 triangles" if i == 1 else ""])
		var bras := pilote.find_child("Manches", true, false) as Node3D
		var pose := bras.rotation.x
		pilote.tirer()
		_verifier(bras.rotation.x > pose + 0.1, "réaction des bras au tir")
		var eclair := pilote.find_child("Eclair", true, false) as Node3D
		_verifier(eclair.is_visible_in_tree(), "éclair de tir à la troisième personne")
		pilote.hide()
		_verifier(not tete.is_visible_in_tree() and not eclair.is_visible_in_tree(), "masquage FPS")
		pilote.show()
		pilote.find_child("Fusil", true, false)._process(0.2)
	var arme := ARME.new()
	root.add_child(arme)
	var cout_arme := _budget(arme)
	print("Fusil seul : %d surface(s), %d triangles." % [cout_arme.x, cout_arme.y])
	arme.configurer(true)
	var cout_fps := _budget(arme)
	print("Fusil et gants FPS : %d surfaces, %d triangles." % [cout_fps.x, cout_fps.y])
	var pivot := arme.transform
	arme.viser(true)
	arme._process(0.2)
	var alignee := arme.get_node("Arme").transform as Transform3D
	arme.tirer()
	_verifier(not alignee.is_equal_approx(arme.get_node("Arme").transform), "recul FPS")
	arme._process(0.2)
	_verifier(alignee.is_equal_approx(arme.get_node("Arme").transform), "rappel après le tir")
	_verifier(arme.transform == pivot and not arme.get_node("Arme/Eclair").visible, "pivot de main stable")
	var balise := APPARITION.new()
	balise.afficher(true)
	root.add_child(balise)
	balise._process(1.0)
	var cout_balise := _budget(balise)
	var instances := (balise.get_node("Etincelles") as MultiMeshInstance3D).multimesh
	print("Apparition : %d surfaces, %d triangles et 1 lot de %d étincelles (%d triangles)." % [
		cout_balise.x, cout_balise.y, instances.instance_count,
		instances.instance_count * instances.mesh.get_faces().size() / 3])
	balise.afficher(false)
	balise._process(0.1)
	_verifier(balise.visible, "transition de disparition")
	balise.afficher(true)
	balise._process(0.5)
	balise.afficher(false)
	balise._process(0.5)
	_verifier(not balise.visible and not balise.is_processing(), "balise masquée et au repos")
	balise.afficher(true)
	balise._process(0.5)
	_verifier(balise.is_visible_in_tree(), "réapparition sur le même nœud")
	for objet in [pilote, camera, arme, balise]:
		objet.free()
	print("Essai visuel Vénérarbre : %d échec(s)." % _erreurs)
	quit(1 if _erreurs else 0)
