extends MultiplayerSynchronizer

const Tampon := preload("res://karts/tampon_positions.gd")
var tampon := Tampon.new()
var cible := Transform3D.IDENTITY:
	get:
		if kart and is_inside_tree() and is_multiplayer_authority():
			return kart.transform
		return cible
var horodatage := 0:
	get:
		# La pose appartient à un pas de simulation. Une horloge murale varie
		# entre deux pas rattrapés dans la même image et crée une fausse vitesse.
		return Engine.get_physics_frames() if is_inside_tree() and is_multiplayer_authority() else horodatage
var generation := 0
var generation_attendue := 0
@onready var kart := get_parent() as Kart
var reception := 0

func _ready() -> void:
	cible = kart.transform
	synchronized.connect(_recevoir)

func reinitialiser(point: Transform3D) -> void:
	generation_attendue += 1
	if is_multiplayer_authority():
		generation = generation_attendue
	# Le kart magnétique a déjà recalé son châssis sur la normale du checkpoint.
	cible = kart.transform if kart.piste_gravite else point
	tampon.vider()
	reception = 0

func _recevoir() -> void:
	if kart.get_meta("venerarbre_actif", false):
		return
	if multiplayer.is_server() and kart.frappe_immobile:
		cible = kart.transform
		return
	if generation < generation_attendue:
		return # État en transit avant une téléportation décidée par le serveur.
	if generation > generation_attendue:
		generation_attendue = generation
		tampon.vider()
	reception = Time.get_ticks_usec()
	tampon.ajouter(horodatage / float(Engine.physics_ticks_per_second), cible, kart.velocity, reception / 1000000.0)
	if multiplayer.is_server():
		# Les collisions et dégâts ne subissent pas le retard de présentation.
		kart.transform = cible

func _physics_process(delta: float) -> void:
	if kart.get_meta("venerarbre_actif", false):
		return
	if is_multiplayer_authority():
		# Un pas physique à 60 Hz limite les fréquences effectives à ses diviseurs.
		# Réserver un état par pas aux boosts, compenser par 20 Hz à faible vitesse.
		var vitesse := kart.velocity.length()
		replication_interval = (1.0 / (60.0 if vitesse > 32.0 else (30.0 if vitesse > 12.0 else 20.0))) - 0.001
	elif not multiplayer.is_server() and not tampon.etats.is_empty():
		kart.transform = tampon.avancer(delta, Time.get_ticks_usec() / 1000000.0)
