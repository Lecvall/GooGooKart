extends SceneTree
## nice -n 10 godot --headless --fixed-fps 60 -s tests/essai_cylindrees.gd

## Ajouter -- --comparatif pour deux courses séparées de trois tours.
const Cylindree := preload("res://modes/course/cylindree.gd")
var comparatif := "--comparatif" in OS.get_cmdline_user_args()
var erreurs := 0
var replacements := 0

func _initialize() -> void:
	essayer.call_deferred()

func essayer() -> void:
	var premier := Cylindree.reglages(300)
	var second := Cylindree.reglages(1000)
	if (not is_equal_approx(premier.paliers_charge[-1], 2.6 / sqrt(2.0))
			or not is_equal_approx(second.paliers_turbo[-1], 1.35 / sqrt(3.5))):
		push_error("Durées de dérapage partagées entre karts")
		erreurs += 1
	if not comparatif:
		await collisions()
	for piste in ["hmigo", "voie_lardon", "blocus_2", "googoo", "alpinus", "empire"]:
		for cc: int in ([300, 1000] if comparatif else Cylindree.FACTEURS.keys()):
			var reference := await tour(piste, cc)
			if comparatif:
				var or_s := await tour(piste, cc, true)
				if or_s > reference * 0.90:
					push_error("Gain inférieur à 10 % sur %s à %dcc" % [piste, cc])
					erreurs += 1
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

func tour(piste: String, cc: int, dore := false) -> float:
	seed(441)
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.joueurs_min = 1
	root.add_child(partie)
	partie.charger_course("res://modes/course/%s/%s.tscn" % [piste, piste], cc)
	var course: Node = partie.course
	course.balade_s = 0
	await physics_frame
	partie.bot_or = dore
	partie.remplir_bots(1)
	await physics_frame
	partie.fin_ms = 0
	await physics_frame
	var kart: Kart = partie.get_node("Karts/-1")
	if comparatif and not dore:
		kart.commandes.niveau = 2
	var duree := INF
	var tours: int = course.tours if comparatif else 1
	var paliers := [0, 0, 0, 0]
	kart.derapage_fin.connect(func(n): paliers[n] += 1)
	replacements = 0
	kart.replace.connect(func(): replacements += 1)
	var e: Dictionary = course.pilotes[-1]
	var portes := 0
	var pointe := 0.0
	var freinages := 0
	for tick in range(1, 18001):
		await physics_frame
		if kart.commandes.frein > 0:
			freinages += 1
		pointe = maxf(pointe, kart.vitesse_avant)
		if e.porte != portes % course.piste.portes.size():
			portes += 1
			if e.porte != portes % course.piste.portes.size():
				push_error("Porte manquée %d" % portes)
				erreurs += 1
		if e.temps or e.tour > tours:
			duree = tick / 60.0 / tours
			print(("Or " if dore else "Difficile ") + str(paliers) if comparatif else "", " %s %dcc %.2f m/s %.2f m/s² %.2f s/tour · %d portes · pointe %.2f · %d replacements · %d pas de frein" %
				[piste, cc, kart.stats.vitesse_max, kart.stats.acceleration, duree, portes, pointe, replacements, freinages])
			if portes != course.piste.portes.size() * tours or replacements or (dore and not (paliers[1] + paliers[2] + paliers[3])):
				erreurs += 1
			break
		if tick == 18000:
			push_error("%s %dcc bloqué porte %d, position %s" % [piste, cc, e.porte, kart.position])
			erreurs += 1
	partie.queue_free()
	await process_frame
	await process_frame
	return duree
