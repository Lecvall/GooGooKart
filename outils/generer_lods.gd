## Ajoute des niveaux de détail (LOD) aux ArrayMesh .res donnés,
## comme l'import Godot le fait pour les .glb. Le moteur ne choisit un niveau allégé
## que si l'écart à l'écran reste sous le seuil de mesh_lod_threshold (1 pixel).
## godot --headless --path goo-goo-kart --script ../outils/generer_lods.gd -- res://a.res ...
extends SceneTree


func _initialize() -> void:
	for chemin in OS.get_cmdline_user_args():
		var source := load(chemin) as ArrayMesh
		var uid := ResourceLoader.get_resource_uid(chemin)
		var brut := ImporterMesh.new()
		brut.resource_name = source.resource_name
		for s in source.get_surface_count():
			var format := source.surface_get_format(s)
			brut.add_surface(source.surface_get_primitive_type(s), source.surface_get_arrays(s),
				source.surface_get_blend_shape_arrays(s), {}, source.surface_get_material(s),
				source.surface_get_name(s), format & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		brut.generate_lods(60.0, 0.0, [])
		var mesh := brut.get_mesh()
		mesh.resource_name = source.resource_name
		mesh.custom_aabb = source.custom_aabb
		var lods := []
		for surface in mesh.get("_surfaces"):
			lods.append(surface.get("lods", []).size() / 2)
		var erreur := ResourceSaver.save(mesh, chemin, ResourceSaver.FLAG_COMPRESS)
		print("%s : %d surfaces, LOD %s, uid %s -> %s, erreur %d" % [chemin, mesh.get_surface_count(),
			lods, ResourceUID.id_to_text(uid), ResourceUID.id_to_text(ResourceLoader.get_resource_uid(chemin)), erreur])
	quit()
