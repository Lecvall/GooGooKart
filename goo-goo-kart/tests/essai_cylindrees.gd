extends SceneTree
## nice -n 10 godot --headless --fixed-fps 60 -s tests/essai_cylindrees.gd

const Cylindree := preload("res://modes/course/cylindree.gd")
var erreurs := 0
var replacements := 0

func _initialize() -> void:
	essayer.call_deferred()

func essayer() -> void:
	await collisions()
	for piste in ["hmigo", "voie_lardon", "blocus_2", "googoo"]:
		for cc: int in Cylindree.FACTEURS:
			await tour(piste, cc)
	quit(int(erreurs > 0))

## Le déplacement balayé de CharacterBody3D doit arrêter la capsule même
## quand elle parcourt plus d'un mètre par pas au turbo.
func collisions() -> void:
	var decor := StaticBody3D.new()
	for taille in [Vector3(10, 0.05, 40), Vector3(10, 5, 0.05)]:
		var forme := CollisionShape3D.new()
		var boite := BoxShape3D.new()
		boite.size = taille
		forme.shape = boite
		forme.position = Vector3.DOWN * 0.025 if taille.y < 1 else Vector3.FORWARD * 10
		decor.add_child(forme)
	root.add_child(decor)
	var kart: Kart = load("res://karts/kart.tscn").instantiate()
	kart.stats = Cylindree.reglages(1000)
	kart.en_course = true
	kart.commandes = KartInput.new()
	kart.add_child(kart.commandes)
	kart.position.y = 1.5
	root.add_child(kart)
	var vitesse := kart.stats.vitesse_max * kart.stats.turbo_multiplicateur
	kart.velocity = (Vector3.FORWARD + Vector3.DOWN) * vitesse
	kart.turbo(1)
	var mur := false
	for i in 16:
		await physics_frame
		if kart.position.y < -0.05 or kart.position.z < -10:
			push_error("Sol ou mur traversé à 1000cc")
			erreurs += 1
			break
		mur = mur or kart.is_on_wall()
	if not mur or not kart.is_on_floor():
		push_error("Contact attendu au sol et contre le mur à 1000cc")
		erreurs += 1
	kart.free()
	decor.free()

func tour(piste: String, cc: int) -> void:
	seed(441)
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.joueurs_min = 1
	root.add_child(partie)
	partie.charger_course("res://modes/course/%s/%s.tscn" % [piste, piste], cc)
	var course: Node = partie.course
	course.balade_s = 0
	await physics_frame
	partie.remplir_bots(1)
	await physics_frame
	partie.fin_ms = 0
	await physics_frame
	var kart: Kart = partie.get_node("Karts/-1")
	replacements = 0
	kart.replace.connect(func(): replacements += 1)
	var e: Dictionary = course.pilotes[-1]
	var portes := 0
	var pointe := 0.0
	var freinages := 0
	for tick in range(1, 9001):
		await physics_frame
		if kart.commandes.frein > 0:
			freinages += 1
		pointe = maxf(pointe, kart.vitesse_avant)
		if e.porte != portes:
			portes += 1
			if e.porte != portes % course.piste.portes.size():
				push_error("Porte manquée %d" % portes)
				erreurs += 1
		if e.tour == 2 or e.temps:
			print("%s %dcc %.2f m/s %.2f m/s² %.2f s · %d portes · pointe %.2f · %d replacements · %d pas de frein" %
				[piste, cc, kart.stats.vitesse_max, kart.stats.acceleration, tick / 60.0, portes, pointe, replacements, freinages])
			if portes != course.piste.portes.size() or replacements:
				erreurs += 1
			break
		if tick == 9000:
			push_error("%s %dcc bloqué porte %d, position %s" % [piste, cc, e.porte, kart.position])
			erreurs += 1
	partie.queue_free()
	await process_frame
	await process_frame
