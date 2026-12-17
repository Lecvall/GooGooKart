## Livrées de carrosserie uniquement. Aucun matériau du pilote, des pneus ou
## des détails mécaniques n'est remplacé ; aucune ressource importée n'est modifiée.
extends RefCounted

const LIVREES := {
	"argent": preload("res://karts/livrees/argent.tres"),
	"bronze": preload("res://karts/livrees/bronze.tres"),
	"diamant": preload("res://karts/livrees/diamant.tres"),
}


static func appliquer(modele: Node3D, medaille: String) -> void:
	var corps := modele.get_node_or_null("Body") as Node3D
	if corps == null:
		return
	var pilote := corps.get_node_or_null("Driver")
	for piece: MeshInstance3D in corps.find_children("*", "MeshInstance3D", true, false):
		if piece.mesh == null or (pilote != null and pilote.is_ancestor_of(piece)):
			continue
		# Coordonnées de carrosserie, indépendantes des UV de la palette importée.
		var repere := Transform3D.IDENTITY
		var noeud: Node3D = piece
		while noeud != corps:
			repere = noeud.transform * repere
			noeud = noeud.get_parent() as Node3D
		for surface in piece.mesh.get_surface_count():
			# Le nom de la surface originale reste fiable lors d'une réapplication.
			var origine := piece.mesh.surface_get_material(surface)
			if origine == null:
				continue
			var nom := KartSkin._nom_propre(origine.resource_name)
			if nom not in ["Paint", "Accent"]:
				continue
			var mat := LIVREES[medaille].duplicate() as ShaderMaterial
			# mat4 attend Projection : un Transform3D serait perdu à duplicate().
			mat.set_shader_parameter("repere_carrosserie", Projection(repere))
			mat.set_shader_parameter("accent", nom == "Accent")
			piece.set_surface_override_material(surface, mat)
