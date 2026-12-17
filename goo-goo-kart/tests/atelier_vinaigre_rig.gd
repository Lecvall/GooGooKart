## Même studio que Margeniol avec la carrosserie à chenilles de Vinaigre.
extends "res://tests/atelier_margeniol_rig.gd"


func _nom() -> String:
	return "Vinaigre Balzamik"


func _montrer_kart(oui: bool) -> void:
	super(oui)
	$Kart/Chenilles.visible = oui
