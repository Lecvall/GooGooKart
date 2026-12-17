extends Node
## Garder le petit saut de dérapage en descente, même si le kart perd de l'altitude.
func _ready() -> void:
	var karts := get_node_or_null("../../Karts")
	if karts:
		karts.child_entered_tree.connect(_brancher)
		for kart in karts.get_children():
			_brancher(kart)

func _brancher(kart: Node) -> void:
	if kart is Kart:
		kart.saut.connect(_decoller.bind(kart))

func _decoller(kart: Kart) -> void:
	if kart.aura.en_vol or not kart.commandes or not kart.commandes.derapage_appui:
		return
	if kart.velocity.y < 0.0:
		# Le signal précède move_and_slide(). Sans cette suspension d'un seul pas,
		# Godot annule l'impulsion dès que la vitesse verticale reste négative.
		kart.set_deferred("floor_snap_length", kart.floor_snap_length)
		kart.floor_snap_length = 0.0

	var rig := kart.get_node_or_null("KartRig") as KartRig
	var pente := smoothstep(0.10, 0.55, kart.normale_sol.slide(Vector3.UP).length())
	if not rig or pente <= 0.0:
		return
	# Le modèle se redresse en l'air. Compenser le mouvement des roues côté
	# amont, sans changer l'impulsion du kart ni l'instant du dérapage.
	var gravite := kart.stats.gravite_chute if kart.velocity.y < -kart.stats.saut else kart.stats.gravite
	var duree := 2.0 * kart.stats.saut / gravite
	var animation := rig.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	animation.tween_method(_lever.bind(rig, pente), 0.0, 1.0, duree)

func _lever(t: float, rig: KartRig, pente: float) -> void:
	# La suspension de KartRig recalcule sa position avant chaque pas d'animation.
	if not rig.kart.au_sol and not rig.kart.aura.en_vol:
		rig.position.y += 0.18 * pente * 4.0 * t * (1.0 - t)
