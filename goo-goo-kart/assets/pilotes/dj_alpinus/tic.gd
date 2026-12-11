extends Node3D

@onready var tete: Node3D = $Head
var phase := 0.0

func _process(delta: float) -> void:
	phase = fmod(phase + delta, 4.7)
	if phase < .19:
		tete.position.x = .015 * sin(phase * TAU / .095) * (1.0 - phase / .19)
	else:
		tete.position.x = 0
