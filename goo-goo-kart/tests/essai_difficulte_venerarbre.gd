## Banc déterministe : cible mobile à 20 m, vrai chemin de tir et dégâts serveur.
extends SceneTree

const Bot := preload("res://bots/venerarbre.gd")
var tirs := 0
var echecs := 0

func verifier(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		echecs += 1

func _initialize() -> void:
	executer.call_deferred()

func executer() -> void:
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	root.add_child(partie)
	await physics_frame
	await physics_frame
	partie.set_physics_process(false)
	partie.phase = "en_cours"
	partie.fin_ms = Time.get_ticks_msec() + 180000
	partie._inscrire_kart(-101, "Tireur", 0)
	partie._inscrire_kart(-102, "Mobile", 1)
	var arbre = partie.get_node("Venerarbre")
	arbre.set_physics_process(false)
	var combat = partie.get_node("Combat")
	var tireur = partie.get_node("Karts/-101")
	var mobile = partie.get_node("Karts/-102")
	tireur.set_physics_process(false)
	mobile.set_physics_process(false)
	var origine := Vector3(0, 40, 0) # au-dessus du décor, sans occultation
	arbre.charges[-101] = true
	arbre.activer(-101)
	verifier(arbre.est_actif(-101), "Activation de la fixture")
	if not arbre.est_actif(-101):
		quit(1)
		return
	arbre.personnages[-101].position = origine
	arbre.tir_effectue.connect(func(id: int):
		if id == -101: tirs += 1)
	var taux: Array[float] = []
	for niveau in 3:
		seed(20261212)
		tireur.commandes.niveau = niveau
		var cerveau := Bot.new()
		var e: Dictionary = arbre.actifs[-101]
		e.lacet = 0.0
		e.tangage = 0.0
		e.prochain_tir = 0.0
		tirs = 0
		var touches := 0
		for pas in 36000:
			var temps := pas / 60.0
			# Va-et-vient à 6 m/s, distance constante de 20 m.
			var angle := sin(temps * 0.75) * 0.4
			mobile.position = origine + Vector3(sin(angle) * 20, 0, -cos(angle) * 20)
			combat.etats[-102].pv = 100
			combat.etats[-102].protection = 0
			var trajet: Vector3 = mobile.position + Vector3.UP * 0.42 - origine - Vector3.UP * 1.55
			cerveau.avancer(e, trajet, -102, true, niveau, 1.0 / 60)
			arbre.horloge = temps
			if e.tir:
				arbre.tirer(-101)
			if combat.etats[-102].pv < 100:
				touches += 1
		var ratio := float(touches) / maxi(1, tirs)
		taux.append(ratio)
		print("%s : %d/%d = %.2f %%" % [["facile", "normal", "difficile"][niveau], touches, tirs, ratio * 100])
	verifier(taux[0] < 0.15, "Facile doit rater beaucoup")
	verifier(taux[1] >= 0.25 and taux[1] <= 0.35, "Normal hors cible 25–35 %")
	verifier(taux[2] >= 0.55 and taux[2] <= 0.65, "Difficile hors cible 55–65 %")
	# La décision de conduite doit préserver le but du facile et détourner le difficile.
	arbre.arbre_visible = true
	arbre.position_arbre = origine + Vector3(30, 0, 0)
	var conduite = tireur.commandes
	var buts: Array[Vector3] = []
	for niveau in 3:
		conduite.niveau = niveau
		conduite.decider()
		buts.append(conduite.but)
	arbre.arbre_visible = false
	conduite.niveau = 0
	conduite.decider()
	verifier(buts[0] == conduite.but, "Facile dévie de son but ordinaire")
	arbre.arbre_visible = true
	verifier(buts[0] != arbre.position_arbre, "Facile dévie vers l'arbre")
	# Tester aussi la limite de proximité du niveau normal.
	verifier(not Bot.chercher(0, 1) and not Bot.chercher(1, 30) and Bot.chercher(1, 10) and Bot.chercher(2, 100), "Politique de ramassage")
	verifier(buts[2] == arbre.position_arbre, "Difficile ne cherche pas l'arbre")
	# Réaction, rotation bornée, perte derrière un mur et lors d'une traversée rapide.
	for niveau in 3:
		var cerveau := Bot.new()
		var e := {"lacet": 0.0, "tangage": 0.0, "tir": false, "marche": Vector2.ZERO}
		cerveau.avancer(e, Vector3(10, 0, -20), -102, true, niveau, 1.0 / 60)
		verifier(not e.tir and absf(e.lacet) <= deg_to_rad(Bot.ROTATION[niveau]) / 60 + 0.00001, "Réaction ou rotation instantanée")
		cerveau.avancer(e, Vector3(-10, 0, -20), -102, true, niveau, 1.0 / 60)
		verifier(cerveau.cible_id == 0 and not e.tir, "Traversée rapide sans perte")
		cerveau.avancer(e, Vector3(0, 0, -20), -102, false, niveau, 1.0 / 60)
		verifier(cerveau.cible_id == 0 and not e.tir, "Tir à travers un mur")
	# Le vrai sélecteur serveur perd immédiatement un admin devenu invisible.
	var admin = partie.get_node("Admin")
	tireur.commandes.niveau = 1
	mobile.position = origine + Vector3(0, 0, -20)
	arbre.personnages[-101].position = origine
	var etat: Dictionary = arbre.actifs[-101]
	etat.lacet = 0.0
	etat.tangage = 0.0
	var cerveau := Bot.new()
	cerveau.cible_id = -102
	arbre.cerveaux[-101] = cerveau
	etat.tir = true
	admin.invisibles[-102] = true
	arbre._physics_process(1.0 / 60)
	verifier(cerveau.cible_id == 0 and not etat.tir, "Un bot Vénérarbre ne doit ni cibler ni tirer sur un admin invisible")
	admin.invisibles.erase(-102)
	# Une première observation peut être classée comme une traversée rapide.
	arbre._physics_process(1.0 / 60)
	arbre._physics_process(1.0 / 60)
	verifier(cerveau.cible_id == -102 and not etat.tir, "La cible redevenue visible doit être réacquise avec le délai de réaction")
	# Le facile collecte au contact et conserve la charge pendant quatre secondes.
	arbre.terminer(-101)
	tireur.set_physics_process(false)
	conduite.niveau = 0
	arbre.position_arbre = tireur.position
	arbre.arbre_visible = true
	arbre._physics_process(0.1)
	verifier(arbre.possede(-101) and not arbre.est_actif(-101), "Ramassage fortuit ou activation trop rapide")
	verifier(arbre.attente_activation.get(-101, 0) > 3.8, "Délai facile absent")
	print("Ramassage et contraintes de suivi : %s" % ("OK" if echecs == 0 else "ÉCHEC"))
	partie.queue_free()
	await process_frame
	quit(0 if echecs == 0 else 1)
