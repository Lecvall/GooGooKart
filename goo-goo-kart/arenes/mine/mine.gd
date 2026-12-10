extends Node3D

const DEMI_TRAJET := 79.0
const VITESSE_WAGON := 8.0

var dernier_choc := {}
@onready var partie := get_parent()
@onready var wagonnets := [$WagonnetA, $WagonnetB]

func _ready() -> void:
	for modele in [$Cuvette, $WagonnetA, $WagonnetB]:
		for surface: MeshInstance3D in modele.find_children("*", "MeshInstance3D", true, false):
			surface.material_override = preload("res://arenes/mine/pigments.tres")
	set_physics_process(partie.has_node("Combat"))
	if DisplayServer.get_name() != "headless":
		_prechauffer()

func _prechauffer() -> void:
	# La benne et le plateau utilisent le même type de matériau à couleurs de sommets.
	var vue := SubViewport.new()
	vue.size = Vector2i(16, 16)
	vue.world_3d = get_world_3d()
	add_child(vue)
	var camera := Camera3D.new()
	vue.add_child(camera)
	camera.position = Vector3(0, 30, 60)
	camera.look_at(Vector3.ZERO)
	vue.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	vue.queue_free()

func _physics_process(_delta: float) -> void:
	if partie.phase != "en_cours":
		dernier_choc.clear()
		return
	var maintenant := Time.get_ticks_msec()
	# La fin de manche est synchronisée à l'inscription puis chaque seconde.
	var restant := maxf(0, (partie.fin_ms - maintenant) * .001)
	var progression := pingpong(restant * VITESSE_WAGON, 2 * DEMI_TRAJET)
	for i in wagonnets.size():
		wagonnets[i].position.x = progression - DEMI_TRAJET + (i * 18 - 9)
	if not partie.serveur:
		return
	var combat = partie.get_node("Combat")
	for kart: Kart in partie.get_node("Karts").get_children():
		var id := int(str(kart.name))
		var etat: Dictionary = combat.etats.get(id, {})
		if etat.get("pv", 0) <= 0 or maintenant < etat.protection:
			continue
		if kart.position.y < -1.05:
			combat.blesser(id, 0, 100, "")
		elif maintenant >= dernier_choc.get(id, 0) and absf(kart.position.z) < 2.0 and kart.position.y < 3.1:
			for wagon: Node3D in wagonnets:
				if absf(wagon.position.x - kart.position.x) < 3.0:
					dernier_choc[id] = maintenant + 1600
					var sens := 1 if fposmod(restant * VITESSE_WAGON, 4 * DEMI_TRAJET) > 2 * DEMI_TRAJET else -1
					combat.blesser(id, 0, 30, "", Vector3(sens * 9, 3, 0))
					break
