extends "res://modes/course/zone.gd"

# La zone hors piste gère le ralentissement et le cumul des effets.
func _physics_process(delta: float) -> void:
	for corps in get_overlapping_bodies():
		if corps is Kart and corps.is_multiplayer_authority() and not corps.trajectoire_active():
			corps.rotate_y(1.6 * delta)
