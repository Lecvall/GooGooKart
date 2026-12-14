extends SceneTree
## godot --headless -s tests/essai_carbo.gd

var erreurs := 0

func _initialize() -> void:
	verifier.call_deferred()

func exiger(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		push_error(message)

func verifier() -> void:
	var partie := (load("res://partie/partie.tscn") as PackedScene).instantiate()
	root.add_child(partie)
	partie.set_physics_process(false)
	partie._inscrire_kart(-1, "Glissade", 1)
	partie._inscrire_kart(-2, "Cible", 0)
	var a := partie.get_node("Karts/-1") as Kart
	var b := partie.get_node("Karts/-2") as Kart
	var pouvoirs := partie.get_node("Pouvoirs")
	var combat := partie.get_node("Combat")
	# Un plancher mince entre les deux karts, loin du décor de l'arène.
	var sol := StaticBody3D.new()
	var forme := CollisionShape3D.new()
	forme.shape = BoxShape3D.new()
	forme.shape.size = Vector3(6, .2, 6)
	sol.add_child(forme)
	partie.add_child(sol)
	var origine := Vector3(0, 40, 0)
	sol.position = origine + Vector3.UP
	await physics_frame
	await physics_frame
	partie.phase = "en_cours"
	combat.etats[-2].protection = 0
	a.position = origine
	b.position = origine + Vector3.UP * 1.6
	pouvoirs.ajouter("carbo", -1, -1, a.position)
	var e: Dictionary = pouvoirs.effets.values()[0]
	pouvoirs.simuler(0, e)
	exiger(not e.touches.has(-2), "Pas d'impact entre étages")

	# En 1/30 s à 30 et 18 m/s, deux relevés à 2,154 m cachent un passage à 2 m.
	origine += Vector3.RIGHT * 10
	for ecart in [2.11, 2.0]:
		a.position = origine + Vector3.LEFT * .5
		b.position = origine + Vector3(.3, 0, ecart)
		pouvoirs.vider()
		pouvoirs.recharge[-1] = 0
		pouvoirs.prochain[-1] = "carbo"
		pouvoirs.activer_pour(-1, false)
		e = pouvoirs.effets.values()[0]
		pouvoirs.simuler(0, e)
		exiger(not e.touches.has(-2), "Pas de contact au premier relevé")
		a.position.x += 1
		b.position.x -= .6
		e.position = a.position
		pouvoirs.simuler(0, e)
		if ecart > 2.1:
			exiger(not e.touches.has(-2), "Passage à 2,11 m hors de portée")
	exiger(combat.etats[-2].pv == 55 and pouvoirs.actif(-2, "paralyse"), "Aléatoire doit toucher de biais")
	b.position = a.position
	pouvoirs.simuler(0, e)
	exiger(combat.etats[-2].pv == 55, "Un seul coup par glissade")
	pouvoirs.vider()

	a.position = origine + Vector3.LEFT * 3
	b.position = origine
	pouvoirs.ajouter("carbo", -1, -1, a.position)
	e = pouvoirs.effets.values()[0]
	pouvoirs.simuler(0, e)
	a.reapparaitre(Transform3D(Basis.IDENTITY, origine + Vector3.RIGHT * 3))
	e.position = a.position
	pouvoirs.simuler(0, e)
	exiger(not e.touches.has(-2), "Replacement court du lanceur")
	combat.teleporter(-2, Transform3D(Basis.IDENTITY, origine + Vector3.RIGHT * 6))
	pouvoirs.simuler(0, e)
	exiger(not e.touches.has(-2), "Replacement court de la cible")
	b.position.x -= 10
	pouvoirs.simuler(0, e)
	exiger(not e.touches.has(-2), "Saut de position de plus de huit mètres")
	combat.etats[-2].protection = Time.get_ticks_msec() + 1000
	b.position = a.position
	pouvoirs.simuler(0, e)
	combat.etats[-2].protection = 0
	pouvoirs.simuler(0, e)
	exiger(e.touches.has(-2) and combat.etats[-2].pv == 55 and not pouvoirs.actif(-2, "paralyse"), "La protection absorbe la glissade")

	pouvoirs.vider()
	pouvoirs.ajouter("carbo", -1, -1, a.position)
	e = pouvoirs.effets.values()[0]
	pouvoirs.ajouter("bouclier", -2, -2, b.position)
	pouvoirs.simuler(0, e)
	pouvoirs.simuler(0, e)
	exiger(not pouvoirs.actif(-2, "bouclier") and combat.etats[-2].pv == 55, "Le bouclier absorbe un seul contact")

	# Le client voit encore une cible qui s'éloigne. Seul un lanceur distant
	# bénéficie du recul de vue calculé avec l'historique du serveur.
	pouvoirs.vider()
	b.position = a.position + Vector3.RIGHT * 3
	var maintenant := Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
	var centre := b.position + Vector3.UP * .42
	combat.historiques[b.name] = [[maintenant - .10, centre - Vector3.RIGHT * 1.8], [maintenant, centre]]
	pouvoirs.ajouter("carbo", -1, -1, a.position)
	e = pouvoirs.effets.values()[0]
	pouvoirs.simuler(0, e)
	e.age = .1
	pouvoirs.simuler(0, e)
	exiger(not e.touches.has(-2), "Pas de recul de vue pour le bot")
	a.set_multiplayer_authority(2, false)
	a.velocity = Vector3.ZERO
	a.position.x += 6
	e.position = a.position
	pouvoirs.simuler(0, e)
	exiger(not e.touches.has(-2), "Retour manuel distant à vitesse nulle")
	a.position.x -= 6
	e.position = a.position
	pouvoirs.simuler(0, e)
	exiger(not e.touches.has(-2), "Aucun recul avant le dernier replacement")
	e.age += .1
	pouvoirs.simuler(0, e)
	exiger(e.touches.has(-2) and combat.etats[-2].pv == 10, "Recul de vue du lanceur distant")
	partie.free()
	print("Glissade Carbo : %d erreur(s)" % erreurs)
	quit(int(erreurs > 0))
