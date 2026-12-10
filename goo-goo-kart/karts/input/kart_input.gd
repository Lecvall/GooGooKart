## Source de commandes d'un kart. Le kart lit ces valeurs à chaque frame physique ;
## un joueur, une IA ou un replay n'ont qu'à les remplir dans `lire()`.
class_name KartInput
extends Node

## Gaz de 0 à 1.
var gaz := 0.0
## Frein / marche arrière de 0 à 1.
var frein := 0.0
## Direction de -1 (gauche) à 1 (droite).
var direction := 0.0
## Bouton de saut/dérapage maintenu, et appuyé à cette frame.
var derapage := false
var derapage_appui := false
## Bouton d'objet appuyé à cette frame.
var objet_appui := false
## Demande de replacement sur la piste.
var retour_appui := false


## Met à jour les commandes. À surcharger.
func lire(_delta: float) -> void:
	pass


func remettre_a_zero() -> void:
	gaz = 0.0
	frein = 0.0
	direction = 0.0
	derapage = false
	derapage_appui = false
	objet_appui = false
	retour_appui = false
