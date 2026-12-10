extends MultiplayerSynchronizer

var cible := Transform3D.IDENTITY:
	get:
		if kart and is_inside_tree() and is_multiplayer_authority():
			return kart.transform
		return cible
@onready var kart := get_parent() as Kart

func _ready() -> void:
	cible = kart.transform
	set_physics_process(not is_multiplayer_authority())

func _physics_process(delta: float) -> void:
	kart.transform = kart.transform.interpolate_with(cible, 1.0 - exp(-50.0 * delta))
