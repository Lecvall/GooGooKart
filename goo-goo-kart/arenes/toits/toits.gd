extends Node3D

func _ready() -> void:
    if DisplayServer.get_name() == "headless":
        return
    var peinture := StandardMaterial3D.new()
    peinture.vertex_color_use_as_albedo = true
    peinture.roughness = 0.8
    var neon := ShaderMaterial.new()
    neon.shader = preload("res://arenes/toits/neons.gdshader")
    var revetement := ShaderMaterial.new()
    revetement.shader = preload("res://arenes/toits/revetement.gdshader")
    for lot: MeshInstance3D in $Ville.get_children():
        for i in lot.mesh.get_surface_count():
            match lot.mesh.surface_get_material(i).resource_name:
                "Peinture": lot.set_surface_override_material(i, peinture)
                "chaussée": lot.set_surface_override_material(i, revetement)
                "Neons": lot.set_surface_override_material(i, neon)
        if has_meta(lot.name):
            var positions: PackedVector3Array = get_meta(lot.name)
            var exemplaires := MultiMesh.new()
            exemplaires.transform_format = MultiMesh.TRANSFORM_3D
            exemplaires.mesh = lot.mesh.duplicate()
            for surface in lot.mesh.get_surface_count():
                exemplaires.mesh.surface_set_material(surface, lot.get_active_material(surface))
            exemplaires.instance_count = positions.size()
            for i in positions.size():
                exemplaires.set_instance_transform(i, Transform3D(Basis.IDENTITY, positions[i]))
            var instances := MultiMeshInstance3D.new()
            instances.multimesh = exemplaires
            add_child(instances)
            lot.hide()
    # La vue partage le monde et dessine tous les matériaux avant le départ.
    var vue := SubViewport.new()
    vue.size = Vector2i(64, 64)
    vue.world_3d = get_world_3d()
    vue.render_target_update_mode = SubViewport.UPDATE_ONCE
    add_child(vue)
    var camera := Camera3D.new()
    vue.add_child(camera)
    camera.position = Vector3(0, 56, 101)
    camera.look_at(Vector3.ZERO)
    await RenderingServer.frame_post_draw
    vue.queue_free()

## Les bots ne sautent pas d'un toit à l'autre. Pour quitter une terrasse nord,
## ils visent sa passerelle au lieu de foncer tout droit dans le vide.
func contourner(depart: Vector3, arrivee: Vector3) -> Vector3:
    var cote := signf(depart.x)
    if depart.y < 3.5 or depart.z > -14. or (arrivee.z < -14. and arrivee.x * cote > 6.):
        return arrivee
    var entree := absf(depart.x * cote - 27.) < 4.
    return Vector3(cote * 27., 4., -10. if entree else -18.)
