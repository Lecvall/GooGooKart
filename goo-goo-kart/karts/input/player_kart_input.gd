## Commandes d'un joueur humain, lues dans l'InputMap pour le joueur local (p1).
## Les actions sont créées par l'autoload Commandes (core/commandes.gd).
class_name PlayerKartInput
extends KartInput

var menu_ouvert := false

func lire(_delta: float) -> void:
	gaz = Input.get_action_strength("p1_accelerer")
	frein = Input.get_action_strength("p1_freiner")
	direction = Input.get_axis("p1_gauche", "p1_droite")
	derapage = Input.is_action_pressed("p1_deraper")
	derapage_appui = Input.is_action_just_pressed("p1_deraper")
	objet_appui = Input.is_action_just_pressed("p1_objet")
	retour_appui = not menu_ouvert and Input.is_action_just_pressed("p1_retour")


func vue_arriere() -> bool:
	return not menu_ouvert and Input.is_action_pressed("p1_vue_arriere")
