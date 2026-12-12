extends SceneTree

func _initialize() -> void:
	var banc = load("res://tests/venerarbre_pair.gd").new()
	banc.name = "Banc"
	root.add_child.call_deferred(banc)
