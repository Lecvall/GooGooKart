## Le brin supérieur avance vers le nez quand le kart roule en marche avant.
extends Node3D

@onready var chenilles: MeshInstance3D = $Chenilles/chenilles
@onready var avance := chenilles.find_blend_shape_by_name("Avance")
@onready var pas := float(chenilles.get_meta("extras")["pas"])
var kart: Kart
var distance := 0.0


func _ready() -> void:
	if get_parent() is KartRig:
		kart = get_parent().get_parent() as Kart
	set_physics_process(kart != null)


func _physics_process(delta: float) -> void:
	distance = fposmod(distance - kart.vitesse_avant * delta, pas)
	chenilles.set_blend_shape_value(avance, distance / pas)
