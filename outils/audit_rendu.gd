## Inventaire statique du coût de rendu et de collision des pilotes et des arènes.
## godot --headless --path goo-goo-kart --script ../outils/audit_rendu.gd
## Affiche une ligne AUDIT_RENDU {json} par pilote et par arène.
extends SceneTree

const PILOTES := preload("res://karts/pilotes.gd")
const ARENES := preload("res://arenes/catalogue.gd")


func _initialize() -> void:
	for indice in PILOTES.FICHES.size():
		var skin := PILOTES.skin(indice)
		var racine := skin.instancier()
		root.add_child(racine)
		_publier("pilote", str(PILOTES.FICHES[indice].id), racine)
		racine.free()
	var kart := (load("res://karts/kart_reseau.tscn") as PackedScene).instantiate()
	root.add_child(kart)
	_publier("kart_sans_modele", "kart_reseau", kart)
	kart.free()
	for id: String in ARENES.ARENES:
		if not ARENES.disponible(id):
			continue
		var arene := (load(ARENES.scene(id)) as PackedScene).instantiate()
		root.add_child(arene)
		_publier("arene", id, arene)
		arene.free()
	quit()


func _publier(genre: String, id: String, racine: Node) -> void:
	var bilan := {"genre": genre, "id": id, "instances": 0, "surfaces": 0, "triangles": 0,
		"surfaces_ombre": 0, "triangles_ombre": 0, "transparentes": 0, "materiaux": 0,
		"multimesh": 0, "instances_multimesh": 0, "triangles_multimesh": 0,
		"lumieres": [], "particules": 0, "label3d": 0, "sprite3d": 0, "csg": 0,
		"visibility_range": 0, "formes": {}, "faces_trimesh": 0, "shaders": 0}
	var materiaux := {}
	for noeud in racine.find_children("*", "", true, false):
		if noeud is MeshInstance3D and noeud.mesh and noeud.is_visible_in_tree():
			var mi := noeud as MeshInstance3D
			bilan.instances += 1
			if mi.visibility_range_end > 0:
				bilan.visibility_range += 1
			for s in mi.mesh.get_surface_count():
				var tri := _triangles(mi.mesh, s)
				var mat := mi.get_active_material(s)
				bilan.surfaces += 1
				bilan.triangles += tri
				if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					bilan.surfaces_ombre += 1
					bilan.triangles_ombre += tri
				if mat:
					materiaux[mat.get_rid()] = true
					if mat is ShaderMaterial:
						bilan.shaders += 1
					elif mat is BaseMaterial3D and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
						bilan.transparentes += 1
		elif noeud is MultiMeshInstance3D and noeud.multimesh and noeud.multimesh.mesh:
			var mm := (noeud as MultiMeshInstance3D).multimesh
			bilan.multimesh += 1
			bilan.instances_multimesh += mm.instance_count
			for s in mm.mesh.get_surface_count():
				bilan.triangles_multimesh += _triangles(mm.mesh, s) * mm.instance_count
		elif noeud is Light3D:
			bilan.lumieres.append("%s:%s%s" % [noeud.name, noeud.get_class(),
				"+ombre" if noeud.shadow_enabled else ""])
		elif noeud is GPUParticles3D or noeud is CPUParticles3D:
			bilan.particules += 1
		elif noeud is Label3D:
			bilan.label3d += 1
		elif noeud is Sprite3D:
			bilan.sprite3d += 1
		elif noeud is CSGShape3D:
			bilan.csg += 1
		elif noeud is CollisionShape3D and noeud.shape:
			var nom: String = noeud.shape.get_class()
			bilan.formes[nom] = bilan.formes.get(nom, 0) + 1
			if noeud.shape is ConcavePolygonShape3D:
				bilan.faces_trimesh += noeud.shape.get_faces().size() / 3
	bilan.materiaux = materiaux.size()
	print("AUDIT_RENDU ", JSON.stringify(bilan))


func _triangles(mesh: Mesh, surface: int) -> int:
	var tableaux := mesh.surface_get_arrays(surface)
	var indices: PackedInt32Array = tableaux[Mesh.ARRAY_INDEX] if tableaux[Mesh.ARRAY_INDEX] else PackedInt32Array()
	if indices.size() > 0:
		return indices.size() / 3
	var sommets: PackedVector3Array = tableaux[Mesh.ARRAY_VERTEX]
	return sommets.size() / 3
