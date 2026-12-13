extends Node3D

const DEMI_TRAJET := 52.0
const VITESSE_WAGON := 8.0
const Fusion := preload("res://arenes/fusion.gd")

var dernier_choc := {}
@onready var partie := get_parent()
@onready var wagonnets := [$WagonnetA, $WagonnetB]

func _ready() -> void:
	# Chaque pièce reste un GLB séparé dans l'éditeur ; le jeu les dessine d'un bloc.
	Fusion.fusionner(self, [$Cuvette, $Pieces])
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
		var position_cible: Vector3 = combat.pouvoirs.position_cible(id)
		if position_cible.y < -1.05:
			combat.blesser(id, 0, 100, "", Vector3.ZERO, true)
		elif maintenant >= dernier_choc.get(id, 0) and absf(position_cible.z) < 2.0 and position_cible.y < 3.1:
			for wagon: Node3D in wagonnets:
				if absf(wagon.position.x - position_cible.x) < 3.0:
					dernier_choc[id] = maintenant + 1600
					var sens := 1 if fposmod(restant * VITESSE_WAGON, 4 * DEMI_TRAJET) > 2 * DEMI_TRAJET else -1
					combat.blesser(id, 0, 30, "", Vector3(sens * 9, 3, 0), true)
					break
