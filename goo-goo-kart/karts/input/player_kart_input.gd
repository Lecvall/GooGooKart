## Commandes d'un joueur humain, lues dans l'InputMap pour le joueur local (p1).
## Les actions sont créées par l'autoload Commandes (core/commandes.gd).
class_name PlayerKartInput
extends KartInput

var en_reseau := false

func lire(_delta: float) -> void:
	gaz = Input.get_action_strength("p1_accelerer")
	frein = Input.get_action_strength("p1_freiner")
	direction = Input.get_axis("p1_gauche", "p1_droite")
	derapage = Input.is_action_pressed("p1_deraper")
	derapage_appui = Input.is_action_just_pressed("p1_deraper")
	objet_appui = Input.is_action_just_pressed("p1_objet")
	retour_appui = Input.is_action_just_pressed("p1_retour")
	if en_reseau and retour_appui:
		# En ligne, Back/Select est réservé au tableau des scores.
		for appareil in Input.get_connected_joypads():
			if Input.is_joy_button_pressed(appareil, JOY_BUTTON_BACK):
				retour_appui = false
				break
