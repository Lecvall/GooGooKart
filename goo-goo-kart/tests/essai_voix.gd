extends SceneTree
## nice -n 10 godot --headless --audio-driver Dummy --fixed-fps 60 -s tests/essai_voix.gd

var erreurs := 0
var partie: Node
var pouvoirs: Node
var voix: Node
var vus := {}
var journal := {}
var debut := 0
var evenement := ""


func _initialize() -> void:
	essayer.call_deferred()


func verifier(ok: bool, texte: String) -> void:
	if not ok:
		erreurs += 1
		push_error(texte)


func preparer(arene: String) -> void:
	partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.choisir_arene_initiale(arene)
	root.add_child(partie)
	partie.set_physics_process(false)
	partie.get_node("Arene").set_physics_process(false)
	pouvoirs = partie.get_node("Pouvoirs")
	pouvoirs.set_physics_process(false)
	voix = load("res://partie/voix.gd").new()
	partie.add_child(voix)
	partie.phase = "en_cours"


func commencer(action: String) -> void:
	for lecteur in voix.lecteurs:
		if is_instance_valid(lecteur):
			lecteur.stop()
	evenement = action
	debut = Time.get_ticks_usec()


func actifs() -> Array:
	return voix.lecteurs.filter(func(l): return is_instance_valid(l) and l.playing)


func attendre_son(choix: Array, parent: Node, db: float) -> void:
	var fin := Time.get_ticks_usec()
	var nombre := 0
	for l: AudioStreamPlayer3D in actifs():
		var chemin := l.stream.resource_path.trim_prefix("res://sons/voix/").trim_suffix(".ogg")
		if chemin not in choix:
			continue
		nombre += 1
		verifier(l.get_parent() == parent and l.bus == &"Voix" and l.area_mask == 0, "Source " + chemin)
		var globale: bool = chemin in voix.JETONS or chemin in [voix.MARTEAU, voix.ARBRE]
		verifier(l.attenuation_model == AudioStreamPlayer3D.ATTENUATION_DISABLED
			and is_equal_approx(l.max_distance, 0.0 if globale else voix.PORTEE), "Portée " + chemin)
		verifier(is_equal_approx(l.volume_db, db), "Volume " + chemin)
		if evenement + chemin not in journal:
			journal[evenement + chemin] = true
			print("%9d µs  %s → %9d µs  %s  (%+.2f ms, %.0f dB)" % [
				debut, evenement, fin, chemin, (fin-debut)/1000.0, l.volume_db])
			vus[chemin] = true
	verifier(nombre == 1, evenement + " : attendu une fois " + str(choix))


func variantes(effet: String, choix: Array, action: Callable, parent: Node, db: float) -> void:
	for i in 100:
		commencer(effet)
		action.call()
		attendre_son(choix, parent, db)
		if choix.all(func(nom): return vus.has(nom)):
			return
	verifier(false, "Variantes manquantes " + effet)


func essayer() -> void:
	seed(812)
	# Activer pour cet essai seulement, sans écrire les préférences.
	root.get_node("Commandes").voix_enregistrees = true
	preparer("palais")
	await physics_frame
	await physics_frame
	partie._inscrire_kart(-1, "Source", 0)
	partie._inscrire_kart(-2, "Cible", 2)
	var a: Kart = pouvoirs.kart(-1)
	var b: Kart = pouvoirs.kart(-2)
	a.set_physics_process(false)
	b.set_physics_process(false)
	voix.moi = -1
	pouvoirs.hasard_ordres.seed = 1234
	pouvoirs.prochain_fahhh = 99999999
	variantes("jet", voix.VOMI, func():
		pouvoirs.ajouter("flaque", -1, -1, a.position)
		pouvoirs.ajouter("flaque", -1, -1, a.position, Vector3.ZERO, -1, {"debut_jet": false}), a, 3)
	variantes("onde", voix.DJ, func(): pouvoirs.ajouter("onde", -1, 0, a.position), a, 3)
	variantes("salve", voix.LANCEUR, func():
		pouvoirs.activer_bataille("vinaigre", -1, a, Vector3.FORWARD), a, 3)
	commencer("rebond mural")
	pouvoirs.son_impact_sbire(a.position)
	verifier(actifs().is_empty(), "Réplique au mur")
	# Deux tortues distinctes atteignent la même cible au même instant.
	commencer("contact rival")
	for i in 2:
		var e: Dictionary = pouvoirs.effets[pouvoirs.numero - i]
		e.position = pouvoirs.position_cible(-2) + Vector3.UP * pouvoirs.HAUTEUR_SBIRE
		pouvoirs.deplacer_sbire(pouvoirs.numero - i, e, .016)
	attendre_son(voix.REPLIQUES, a, 3)
	verifier(pouvoirs.prochaine_replique > Time.get_ticks_msec() + 4800, "Anti-spam de Vinaigre")
	variantes("contact rival", voix.REPLIQUES, func(): pouvoirs.son_impact_sbire(b.position, -1), a, 3)
	pouvoirs.vider()
	commencer("missile")
	pouvoirs.ajouter("missile", -1, -2, a.position)
	attendre_son([voix.MISSILE], a, 3)
	commencer("accroche")
	pouvoirs.ajouter("ordres_remy", -1, -2, b.position)
	attendre_son([voix.ACCROCHE], b, -6)
	attendre_son([voix.ORDRES[pouvoirs.effets[pouvoirs.numero].ordre]], b, 0)
	for ordre in voix.ORDRES:
		commencer(pouvoirs.ORDRES[ordre])
		pouvoirs.ordonner(pouvoirs.numero, ordre)
		attendre_son([voix.ORDRES[ordre]], b, 0)
	commencer("arrivée tardive")
	pouvoirs.ordonner(pouvoirs.numero, Kart.OrdreRemy.DROITE, false)
	pouvoirs.creer(999, "onde", -1, 0, a.position, .2, Vector3.ZERO)
	verifier(actifs().is_empty(), "Relecture de la synchronisation initiale")
	pouvoirs._physics_process(.016)
	b._physics_process(.016)
	verifier(b.ordre == Kart.OrdreRemy.DROITE and b.commandes.direction == 1, "Conduite à droite")
	commencer("Lève le pied")
	pouvoirs.ajouter("leve_pied", -1, -2, b.position, Vector3.ZERO, 1, {"ulti_course": true})
	attendre_son(["remy/remi-recule"], b, 0)
	pouvoirs.hasard_voix.seed = 123
	for i in 100:
		commencer("GooGoo Time")
		pouvoirs.prochain_fahhh = 0
		pouvoirs.ajouter("bras", -1, -1, a.position)
		if pouvoirs.prochain_fahhh > 0:
			attendre_son(voix.FAHHH, a, 0)
			commencer("anti-spam")
			pouvoirs.ajouter("bras", -1, -1, a.position)
			verifier(actifs().is_empty(), "Double fahhh")
		if voix.FAHHH.all(func(nom): return vus.has(nom)):
			break
	for duree in [4.0, 2.0]:
		commencer("glisse %.0f s" % duree)
		pouvoirs.ajouter("carbo", -1, -1, a.position, Vector3.ZERO, duree, {"ulti_course": duree == 2})
		attendre_son([voix.CARBO], a, 3)
		attendre_son([voix.GLISSE], a, -1)
		var glisse: AudioStreamPlayer3D = voix.glisses[pouvoirs.numero].lecteur
		for i in int(duree * 60):
			pouvoirs.effets[pouvoirs.numero].restant = duree - (i + 1) / 60.0
			voix._physics_process(1.0 / 60)
			if i == int(duree * 60) - 5:
				verifier(glisse.playing and glisse.volume_db < -5, "Fondu")
		verifier(not glisse.playing, "Fin de glisse")
		print("Fondu terminé à %.0f ms simulées" % (duree * 1000))
	var arbre := partie.get_node("Venerarbre")
	arbre.arbre_visible = true
	arbre.position_arbre = Vector3(3, 0, -2)
	commencer("charge")
	verifier(arbre.collecter(-1), "Collecte")
	attendre_son([voix.ARBRE], partie, 0)
	commencer("charge distante")
	arbre.recevoir({}, {}, arbre.position_arbre, true, 100)
	arbre.recevoir({-2: true}, {}, arbre.position_arbre, false, 101)
	arbre.recevoir({-2: true}, {}, arbre.position_arbre, false, 101)
	attendre_son([voix.ARBRE], partie, 0)
	var palais := partie.get_node("Arene")
	commencer("élan à −350 ms")
	palais._avancer(160.37)
	verifier(actifs().is_empty(), "Marteau en avance")
	palais._avancer(160.35)
	palais._avancer(160.32)
	attendre_son([voix.MARTEAU], palais.get_node("Pivot/Marteau"), 0)
	commencer("portée")
	var camera := Camera3D.new()
	partie.add_child(camera)
	camera.global_position = a.global_position + Vector3.UP * 150
	camera.make_current()
	verifier(voix._kart(-1, voix.CARBO) == null, "Kart au-delà de la portée")
	voix.marteau(palais, Vector3.ZERO)
	attendre_son([voix.MARTEAU], palais, 0)
	camera.free()
	commencer("saturation")
	for i in 12:
		pouvoirs.son_impact_sbire(a.position, -2)
	verifier(actifs().size() == voix.MAX_VOIX - 2, "Réserve locale")
	for i in 4:
		pouvoirs.son_impact_sbire(b.position, -1)
	verifier(actifs().size() == voix.MAX_VOIX, "Plafond de lecteurs")
	partie.free()
	preparer("casino")
	var main := partie.get_node("Arene/MainCroupier")
	main.set_physics_process(false)
	await physics_frame
	await physics_frame
	main._tirage.seed = 12
	main._physics_process(main.PREMIERE_ATTENTE)
	main._physics_process(main._duree)
	verifier(actifs().is_empty(), "Jetons en avance")
	commencer("levage")
	main._physics_process(main._duree)
	attendre_son(voix.JETONS, main._ancrage_son, 0)
	variantes("levage distant", voix.JETONS, func():
		main._recevoir_etat(main._emplacements, main.Etape.LEVAGE, main._pile, main._case,
			main._origine, 0.0, .72), main._ancrage_son, 0)
	main._physics_process(.72)
	main._physics_process(.87)
	main._actualiser_visuel(0)
	verifier(main._ancrage_son.position.distance_to(main._origine) > 5, "Suivi de la main")
	verifier(vus.size() == 32, "Couverture des 32 enregistrements")
	print("%d prises, %d erreur(s)" % [vus.size(), erreurs])
	partie.free()
	quit(int(erreurs > 0))
