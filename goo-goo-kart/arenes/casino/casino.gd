extends Node3D

const VITESSE_ROTOR := 0.42

@onready var rotor: Node3D = $Pieces/Roulette/Rotor


func _process(delta: float) -> void:
	rotor.rotation.y = fposmod(rotor.rotation.y + VITESSE_ROTOR * delta, TAU)


func reinitialiser_decor() -> void:
	$MainCroupier.reinitialiser_decor()


func synchroniser_decor(id: int) -> void:
	$MainCroupier.synchroniser_decor(id)
