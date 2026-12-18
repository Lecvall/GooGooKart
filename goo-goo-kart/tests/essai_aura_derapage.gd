extends SceneTree
## Dérapage max : vrai kart et Jolt sur le plateau de la piste de test. Seul le
## relâchement au dernier palier (violet) rapporte +3 ; ni un palier inférieur,
## ni un dérapage annulé, ni un kart hors Course, ni Or/Argent/Bronze.
const CC := preload("res://modes/course/cylindree.gd")
var erreurs := 0
var compteur := 0

class Derive extends KartInput:
	var tenir := false
	var appui := false
	var acceleration := 1.0
	var braquage := 1.0
	func lire(_delta: float) -> void:
		gaz = acceleration
		direction = braquage if tenir else 0.0
		derapage = tenir
		derapage_appui = appui
		appui = false

func _initialize() -> void:
	executer.call_deferred()

func verifier(ok: bool, texte: String) -> void:
	compteur += 1
	if not ok:
		erreurs += 1
		printerr("AURA DÉRAPAGE ÉCHEC : " + texte)

func executer() -> void:
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	root.add_child(partie)
	partie.set_physics_process(false)
	partie.charger_course("res://modes/course/piste_test.tscn", CC.DEFAUT, false, false)
	var course = partie.course
	course.set_process(false)
	while not course.aura_circuits.termine:
		await physics_frame
	partie.phase = "en_cours"
	var kart := load("res://karts/kart_reseau.tscn").instantiate() as Kart
	kart.name = "-101"
	kart.en_course = true
	var entree := Derive.new()
	kart.add_child(entree)
	kart.commandes = entree
	partie.get_node("Karts").add_child(kart)
	kart.set_physics_process(false)
	var depart: Transform3D = course.piste.grille[0].global_transform
	var dernier: int = kart.stats.paliers_charge.size()

	for cc in [CC.DEFAUT, 500, 1000]:
		kart.stats = CC.reglages(cc)
		var gain := await deriver(kart, entree, depart, dernier)
		verifier(gain == 3.0, "%dcc : palier violet relâché +3 (%s)" % [cc, gain])
		verifier(kart.aura.message.begins_with("DÉRAPAGE MAX"), "%dcc : message" % cc)
		gain = await deriver(kart, entree, depart, dernier - 1)
		verifier(gain == 0.0, "%dcc : palier orange sans aura (%s)" % [cc, gain])

	kart.stats = CC.reglages(CC.DEFAUT)
	# Dérapage violet interrompu par un choc : pas de turbo, pas d'aura.
	var annule := await deriver(kart, entree, depart, dernier, func(): kart.rebondir(Vector3.RIGHT, 2.0))
	verifier(annule == 0.0, "dérapage violet annulé sans aura (%s)" % annule)
	# Plafond.
	var plafond := await deriver(kart, entree, depart, dernier, Callable(), 99.0)
	verifier(kart.aura.points == 100.0 and plafond == 1.0, "plafond 100 (%s)" % kart.aura.points)
	# Les trois références historiques gardent leurs temps sans ce bonus.
	for medaille in ["or", "argent", "bronze", "diamant"]:
		kart.set_meta("bot_medaille", medaille)
		var reference := await deriver(kart, entree, depart, dernier)
		verifier(reference == (3.0 if medaille == "diamant" else 0.0), "Bot %s : aura de dérapage %s" % [medaille, reference])
	kart.set_meta("bot_medaille", "")
	# Hors Course (Bataille) : le dérapage garde son turbo, sans aura.
	kart.en_course = false
	kart.stats = preload("res://karts/stats/standard.tres")
	var bataille := await deriver(kart, entree, depart, dernier)
	verifier(bataille == 0.0 and kart.turbo_restant > 1.8, "Bataille : turbo violet standard sans aura (%s)" % bataille)
	await tester_atterrissage(kart, entree)

	print("AURA DÉRAPAGE : %d vérifications, %d erreur(s)" % [compteur, erreurs])
	kart.free()
	partie.queue_free()
	await process_frame
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(0.3).timeout
	quit(int(erreurs > 0))

func tester_atterrissage(kart: Kart, entree: Derive) -> void:
	var sauts := [0]
	kart.saut.connect(func(): sauts[0] += 1)
	entree.acceleration = 0.0
	var depart := Transform3D(Basis.IDENTITY, Vector3(0, 3, 10))
	var vitesse := kart.stats.derapage_vitesse_min + 4.0
	kart.set_physics_process(true)
	for cas in [
		{"relache": true, "braquage": -1.0, "vitesse": vitesse, "sens": 0},
		{"relache": false, "braquage": kart.stats.derapage_seuil_direction * 0.5, "vitesse": vitesse, "sens": 0},
		{"relache": false, "braquage": -1.0, "vitesse": kart.stats.derapage_vitesse_min * 0.5, "sens": 0},
		{"relache": false, "braquage": -1.0, "vitesse": vitesse, "sens": -1},
	]:
		entree.tenir = false
		kart.reapparaitre(depart)
		kart.propulser(Vector3.FORWARD * float(cas.vitesse))
		await physics_frame
		verifier(not kart.au_sol, "appui préparé en l'air")
		entree.braquage = cas.braquage
		entree.tenir = true
		entree.appui = true
		await physics_frame
		if cas.relache:
			entree.tenir = false
		await attendre_contact(kart)
		verifier(kart.sens_derapage == cas.sens, "réception : relâché %s, volant %s, vitesse %s, sens %s (attendu %s)"
				% [cas.relache, cas.braquage, cas.vitesse, kart.sens_derapage, cas.sens])
		verifier(sauts[0] == 0, "la chute tient lieu de saut de dérapage")

	kart.rebondir(Vector3.RIGHT, 2.0)
	verifier(not kart.derape, "dérapage interrompu par rebond")
	kart.propulser(Vector3.FORWARD * vitesse + Vector3.UP * 5.0)
	await physics_frame
	await attendre_contact(kart)
	verifier(not kart.derape and sauts[0] == 0, "réception suivante après choc, touche toujours tenue")
	entree.tenir = false
	await physics_frame
	entree.tenir = true
	entree.appui = true
	for i in 65:
		await physics_frame
	verifier(kart.au_sol and sauts[0] == 1, "nouvel appui au sol : un seul saut sur un maintien prolongé")
	kart.set_physics_process(false)

func attendre_contact(kart: Kart) -> void:
	for i in 60:
		await physics_frame
		if kart.au_sol:
			return
	verifier(false, "contact avec le plateau")

## Prend de l'élan, dérape à droite jusqu'au palier voulu puis relâche (ou
## applique « interrompre »). Renvoie les points d'aura gagnés.
func deriver(kart: Kart, entree: Derive, depart: Transform3D, palier: int, interrompre := Callable(), points := 0.0) -> float:
	kart.aura.reinitialiser()
	entree.tenir = false
	kart.reapparaitre(depart)
	kart.bloque = true
	kart.set_physics_process(true)
	for i in 6:
		await physics_frame
	kart.bloque = false
	kart.aura.points = points
	for i in 60:
		await physics_frame
	entree.tenir = true
	entree.appui = true
	for i in 600:
		await physics_frame
		# Si une tentative échoue sur le plateau, simuler un nouvel appui.
		if not kart.derape and i % 20 == 19:
			entree.appui = true
		if kart.derape and kart.palier >= palier:
			break
	verifier(kart.derape and kart.palier == palier, "palier %d atteint (%s, %d) sol %s v %.1f pos %s" % [palier, kart.derape, kart.palier, kart.au_sol, kart.vitesse_avant, kart.global_position])
	if interrompre.is_valid():
		interrompre.call()
	entree.tenir = false
	for i in 3:
		await physics_frame
	kart.set_physics_process(false)
	verifier(not kart.derape, "dérapage terminé")
	return kart.aura.points - points
