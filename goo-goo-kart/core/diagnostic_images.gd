## Facultatif : ?diag_images=1 sur le web ou -- --diag-images en natif.
extends Node

@onready var kart := get_parent() as Kart
var precedent := 0
var prochain_bilan := 0
var evenements := PackedStringArray()

func _ready() -> void:
	kart.saut.connect(func(): evenements.append("saut"))
	kart.atterrissage.connect(func(_force): evenements.append("atterrissage"))
	kart.derapage_debut.connect(func(_sens): evenements.append("dérapage"))
	kart.derapage_palier.connect(func(_palier): evenements.append("étincelles"))
	kart.turbo_debut.connect(func(_duree): evenements.append("turbo"))

func _process(_delta: float) -> void:
	var maintenant := Time.get_ticks_usec()
	var intervalle := (maintenant - precedent) / 1000.0
	if precedent and (intervalle > 50.0 or maintenant >= prochain_bilan or not evenements.is_empty()):
		print("DIAG ", JSON.stringify({
			"heure": Time.get_unix_time_from_system(), "ms": intervalle,
			"process_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000,
			"physique_ms": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000,
			"objets": Performance.get_monitor(Performance.OBJECT_COUNT),
			"noeuds": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			"memoire": Performance.get_monitor(Performance.MEMORY_STATIC),
			"appels_dessin": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			"evenements": evenements, "derapage": kart.derape, "turbo": kart.turbo_actif(),
			"position": str(kart.position)}))
		evenements.clear()
		if maintenant >= prochain_bilan:
			prochain_bilan = maintenant + 5000000
	precedent = maintenant
