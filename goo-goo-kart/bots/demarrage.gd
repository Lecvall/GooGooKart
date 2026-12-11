extends Node

## La partie solo passe aussi par le menu : écran de chargement et préchauffage communs.
func _ready() -> void:
	preload("res://core/banc.gd").marquer("moteur")
	get_tree().change_scene_to_file.call_deferred("res://ui/menu.tscn")
