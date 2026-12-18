extends SceneTree
## Vraies collisions Jolt et vrai kart sur chaque tremplin de chaque circuit.
const CIRCUITS := ["voie_lardon", "blocus_2", "googoo", "hmigo", "alpinus"]
const CC := preload("res://modes/course/cylindree.gd")
var erreurs := 0
var compteur := 0

class Pedale extends KartInput:
	var impulsion := false
	func lire(_delta: float) -> void:
		gaz = 1.0
		derapage_appui = impulsion
		derapage = impulsion
		impulsion = false

func _initialize() -> void:
	executer.call_deferred()

func verifier(ok: bool, texte: String) -> void:
	compteur += 1
	if not ok:
		erreurs += 1
		printerr("AURA ÉCHEC : " + texte)

func executer() -> void:
	await gameplay()
	print("AURA : %d vérifications, %d erreur(s)" % [compteur, erreurs])
	quit(int(erreurs > 0))

func gameplay() -> void:
	for circuit in CIRCUITS:
		var partie = load("res://partie/partie.tscn").instantiate()
		partie.serveur = true
		root.add_child(partie)
		partie.set_physics_process(false)
		var scene: String = "res://modes/course/piste_test.tscn" if circuit == "piste_test" else "res://modes/course/%s/%s.tscn" % [circuit, circuit]
		partie.charger_course(scene, CC.DEFAUT, true, false)
		var course = partie.course
		course.set_process(false)
		while not course.aura_circuits.termine:
			await physics_frame
		partie.phase = "en_cours"
		var rampes: Array = course.aura_circuits.rampes
		verifier(not rampes.is_empty(), circuit + " possède un tremplin jouable")
		var distances := []
		for rampe in rampes:
			distances.append(snappedf(rampe.distance, 0.1))
		print("AURA PLACEMENT %s : %s" % [circuit, distances])
		var kart := load("res://karts/kart_reseau.tscn").instantiate() as Kart
		kart.name = "-101"
		kart.en_course = true
		var entree := Pedale.new()
		kart.add_child(entree)
		kart.commandes = entree
		partie.get_node("Karts").add_child(kart)
		kart.set_physics_process(false)
		verifier(kart.aura.points == 0.0, "départ à zéro")
		for rampe in rampes:
			for cc in [CC.DEFAUT, 500, 1000]:
				kart.stats = CC.reglages(cc)
				await rouler(kart, rampe, entree, true, circuit, cc)
				await rouler(kart, rampe, entree, true, circuit, cc, 100.0)
			await rouler(kart, rampe, entree, false, circuit, CC.DEFAUT)
		if not rampes.is_empty():
			kart.stats = CC.reglages(CC.DEFAUT)
			await rouler(kart, rampes[0], entree, true, circuit, CC.DEFAUT, 20.0, -0.24)
			await rouler(kart, rampes[0], entree, true, circuit, CC.DEFAUT, 20.0, 0.18)
			await rouler(kart, rampes[0], entree, false, circuit, CC.DEFAUT, 20.0, 0.32)
			kart.aura.points = 90
			kart.aura.en_vol = true
			kart.aura.terminer(kart, true)
			verifier(kart.aura.points == 100 and is_equal_approx(kart.bonus_vitesse_aura(), 0.30), "plafond 100 / +30 % en 300 cc")
			kart.en_course = false
			verifier(kart.bonus_vitesse_aura() == 0.0, "autres modes sans bonus")
			kart.en_course = true
			kart.aura.en_vol = true
			kart.replacer()
			verifier(kart.aura.points == 85 and not kart.aura.en_vol, "replacement pénalise et annule une seule fois")
			kart.replacer()
			verifier(kart.aura.points == 85, "pas de seconde pénalité au replacement")
			course.commencer()
			verifier(kart.aura.points == 0 and not kart.aura.figure, "nouvelle course à zéro")
		kart.free()
		partie.queue_free()
		await process_frame
		await physics_frame

func rouler(kart: Kart, rampe: Node3D, entree: Pedale, reussite: bool, circuit: String, cc: int, points := 20.0, moment := 0.0) -> void:
	kart.stats = CC.reglages(cc)
	rampe._delais.clear()
	rampe._precedents.clear()
	entree.impulsion = false
	kart.aura.reinitialiser()
	kart.reapparaitre(rampe.global_transform.translated_local(Vector3(0, 0.10, 9.0)))
	# Reprendre le contact Jolt au départ avant d'imposer la vitesse d'approche.
	kart.bloque = true
	kart.set_physics_process(true)
	for i in 6:
		await physics_frame
	kart.bloque = false
	kart.aura.points = points
	var vitesse := kart.stats.vitesse_max * 0.9
	if points == 100:
		vitesse = kart.stats.vitesse_max * kart.multiplicateur_vitesse(true)
		kart.turbo_restant = 1.0
	kart.velocity = -rampe.global_basis.z * vitesse
	var lance := false
	var figure := false
	var turbo := false
	var atteint := false
	var hauteur := 0.0
	var envoye := false
	kart.set_physics_process(true)
	for i in 200:
		await physics_frame
		var pos := rampe.to_local(kart.global_position)
		hauteur = maxf(hauteur, pos.y)
		if not envoye and (reussite or moment > 0.0):
			var avant := moment < 0 and not kart.aura.en_vol and pos.z > 0 and pos.z / maxf(kart.vitesse_avant, 5) <= -moment
			var apres := moment >= 0 and kart.aura.en_vol and kart.aura.age >= moment
			if avant or apres:
				entree.impulsion = true
				envoye = true
		lance = lance or kart.aura.en_vol
		figure = figure or kart.aura.figure
		turbo = turbo or kart.turbo_actif()
		if lance and not kart.aura.en_vol:
			atteint = true
			break
	kart.set_physics_process(false)
	verifier(lance and atteint, "%s %.0f : envol et réception %s" % [circuit, rampe.distance, cc])
	verifier(kart.aura.points == clampf(points + (20 if reussite else -15), 0, 100), "%s %.0f %dcc : points %s / figure %s / anneau %s / h %.2f / pos %s" % [circuit, rampe.distance, cc, kart.aura.points, figure, kart.aura.anneau, hauteur, rampe.to_local(kart.global_position)])
	if reussite:
		verifier(figure and turbo, "figure visible et turbo à la réception")
	print("AURA SAUT %s %.0f %dcc %s : points %.0f, hauteur %.2f" % [circuit, rampe.distance, cc, reussite, kart.aura.points, hauteur])
