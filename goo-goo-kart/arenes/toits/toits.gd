extends Node3D

const Fusion := preload("res://arenes/fusion.gd")

func _ready() -> void:
    if DisplayServer.get_name() == "headless":
        return
    # Chaque pièce reste un GLB séparé dans l'éditeur ; le jeu les dessine d'un
    # bloc, une surface par matériau (peinture, néons, revêtement).
    Fusion.fusionner(self, [$Pieces])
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
