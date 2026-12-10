extends Node3D

func _ready() -> void:
    if DisplayServer.get_name() == "headless":
        return
    var toit := $Ville/Terrasses as MeshInstance3D
    var revetement := ShaderMaterial.new()
    revetement.shader = preload("res://arenes/toits/revetement.gdshader")
    for i in toit.mesh.get_surface_count():
        if toit.mesh.surface_get_material(i).resource_name == "chaussée":
            toit.set_surface_override_material(i, revetement)
    # La vue partage le monde et dessine tous les matériaux avant le départ.
    var vue := SubViewport.new()
    vue.size = Vector2i(32, 32)
    vue.world_3d = get_world_3d()
    vue.render_target_update_mode = SubViewport.UPDATE_ONCE
    add_child(vue)
    var camera := Camera3D.new()
    vue.add_child(camera)
    camera.position = Vector3(0, 37, 65)
    camera.look_at(Vector3.ZERO)
    await RenderingServer.frame_post_draw
    vue.queue_free()
