## Regroupe les pièces statiques d'une arène en un seul maillage par matériau.
##
## Dans l'éditeur, chaque pièce reste un GLB séparé qu'on peut déplacer,
## dupliquer ou supprimer avec ses collisions. En jeu, leurs surfaces sont
## fusionnées au chargement : l'arène coûte alors autant d'appels de dessin
## qu'elle a de matériaux, quel que soit le nombre de pièces. Les collisions ne
## sont pas touchées. Mettre la métadonnée « fusion_exclue » sur un nœud qui
## bouge (flèche de grue, wagonnet) pour le laisser, lui et ses enfants, à part.
extends RefCounted


static func fusionner(arene: Node3D, sources: Array, ombres := true) -> MeshInstance3D:
	# Le serveur et l'audit gardent les pièces séparées : rien n'y est dessiné.
	if DisplayServer.get_name() == "headless":
		return null
	var outils := {} # Material -> SurfaceTool
	var fusionnes: Array[MeshInstance3D] = []
	var repere := arene.global_transform.affine_inverse()
	for source: Node in sources:
		var candidats: Array[Node] = []
		if source is MeshInstance3D:
			candidats.append(source)
		candidats.append_array(source.find_children("*", "MeshInstance3D", true, false))
		for maillage: MeshInstance3D in candidats:
			if maillage.mesh == null or not maillage.is_visible_in_tree() or _exclu(maillage, source):
				continue
			var pose := repere * maillage.global_transform
			for surface in maillage.mesh.get_surface_count():
				var materiau := maillage.get_active_material(surface)
				if not outils.has(materiau):
					outils[materiau] = SurfaceTool.new()
				outils[materiau].append_from(maillage.mesh, surface, pose)
			fusionnes.append(maillage)
	if fusionnes.is_empty():
		return null
	var resultat := ArrayMesh.new()
	for materiau in outils:
		outils[materiau].commit(resultat)
		resultat.surface_set_material(resultat.get_surface_count() - 1, materiau)
	var decor := MeshInstance3D.new()
	decor.name = "DecorFusionne"
	decor.mesh = resultat
	if not ombres:
		decor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arene.add_child(decor)
	for maillage in fusionnes:
		maillage.queue_free()
	return decor


static func _exclu(noeud: Node, source: Node) -> bool:
	while noeud != null:
		if noeud.has_meta("fusion_exclue"):
			return true
		if noeud == source:
			return false
		noeud = noeud.get_parent()
	return false
