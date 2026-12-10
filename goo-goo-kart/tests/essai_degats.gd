extends SceneTree

const Combat := preload("res://partie/combat.gd")

func _initialize() -> void:
	var attendus := {0: 100, 1: 100, 3: 67, 6: 0, 7: 0}
	for distance: int in attendus:
		var obtenu := Combat.degats(distance)
		print("%d m : %d dégâts" % [distance, obtenu])
		if obtenu != attendus[distance]:
			quit(1)
			return
	quit()
