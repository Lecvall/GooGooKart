extends "res://ui/menu.gd"
## Le vrai raccordement de session, sans reconstruire le menu graphique du banc.
var erreur_test := ""
var revele_test := false

func _ready() -> void:
	pass

func _echec(message: String) -> void:
	erreur_test = message

func _reveler_partie() -> void:
	revele_test = true
