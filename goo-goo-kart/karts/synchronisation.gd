extends MultiplayerSynchronizer

var cible := Transform3D.IDENTITY:
	get:
		if kart and is_inside_tree() and is_multiplayer_authority():
			return kart.transform
		return cible
@onready var kart := get_parent() as Kart
var reception := 0

func _ready() -> void:
	cible = kart.transform
	set_physics_process(not is_multiplayer_authority())
	if not is_multiplayer_authority() and not multiplayer.is_server():
		synchronized.connect(func(): reception = Time.get_ticks_usec())

func _physics_process(delta: float) -> void:
	var pose := cible
	if reception > 0 and kart.position.distance_squared_to(cible.origin) < 9.0:
		# Prolonger au plus un envoi normal, même si WebSocket se bloque.
		var age := minf((Time.get_ticks_usec() - reception) / 1000000.0, replication_interval)
		pose.origin += kart.velocity * age
	kart.transform = kart.transform.interpolate_with(pose, 1.0 - exp(-50.0 * delta))
