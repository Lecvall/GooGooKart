## Une pose de maillage fait avancer tous les patins d’un cran.
extends Node3D

const PAS := 0.080667
var kart: Kart
var chenilles: MeshInstance3D
var avance: int
var distance := 0.0

func _ready() -> void:
	kart = get_parent().get_parent() as Kart if get_parent() is KartRig else null
	set_physics_process(false)
	if kart:
		var caisse := $Body/Carrosserie
		var maillages := caisse.find_children("*", "MeshInstance3D", true, false)
		if caisse is MeshInstance3D:
			maillages.append(caisse)
		for maillage in maillages:
			chenilles = maillage
			avance = chenilles.find_blend_shape_by_name("Avance")
			if avance >= 0:
				set_physics_process(true)
				return

func _physics_process(delta: float) -> void:
	# La pose suivante fait reculer le brin supérieur. En marche avant, on la lit à l’envers.
	distance = fposmod(distance - kart.vitesse_avant * delta, PAS)
	chenilles.set_blend_shape_value(avance, distance / PAS)
