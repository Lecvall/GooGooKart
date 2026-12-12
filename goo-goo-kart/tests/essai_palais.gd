extends SceneTree
## Marteau du Palais, avec les états de combat et les boucliers de la partie.
var erreurs := 0

class Pedale extends KartInput:
	func lire(_delta: float) -> void:
		gaz = 1.0

func verifier(ok: bool, message: String) -> void:
	if not ok:
		erreurs += 1
		printerr(message)

func _initialize() -> void:
	executer.call_deferred()

func executer() -> void:
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.choisir_arene_initiale("palais")
	root.add_child(partie)
	await process_frame
	partie.set_physics_process(false)
	partie.remplir_bots(4)
	partie.phase = "en_cours"
	var arene = partie.get_node("Arene")
	arene.set_physics_process(false)
	var combat = partie.get_node("Combat")
	var pouvoirs = partie.get_node("Pouvoirs")
	var ids: Array = partie.places.keys()
	var distances := [0.0,4.75,2.0,1.0]
	for i in ids.size():
		var kart := partie.get_node("Karts/"+str(ids[i])) as Kart
		kart.position = arene.DISQUE+Vector3.RIGHT*distances[i]
		combat.etats[ids[i]].protection = 0
	combat.etats[ids[3]].protection = Time.get_ticks_msec()+10000
	pouvoirs.ajouter("bouclier",ids[2],ids[2],arene.DISQUE)
	var coups := [0]
	var annonces := []
	combat.explosion.connect(func(_p): coups[0] += 1)
	combat.elimination.connect(func(a,b,v): annonces.append([a,b,v]))
	arene._avancer(180)
	arene._avancer(163.01)
	verifier(not arene.alerte, "Alerte prématurée")
	arene._avancer(163)
	verifier(arene.alerte, "Alerte absente trois secondes avant le coup")
	var fuite: Vector3 = arene.contourner(arene.DISQUE,arene.DISQUE)
	verifier(fuite.distance_to(arene.DISQUE)>7, "Le bot reste sur le disque")
	arene._avancer(160)
	verifier(annonces==[[ids[0],ids[0],"condamné"]], "Attribution du coup incorrecte")
	verifier(combat.etats[ids[0]].pv==0 and combat.etats[ids[1]].pv==50, "Dégâts du centre ou du bord incorrects")
	verifier(combat.etats[ids[2]].pv==100 and not pouvoirs.actif(ids[2],"bouclier"), "Bouclier non respecté")
	verifier(combat.etats[ids[3]].pv==100 and arene.degats(6)==0, "Protection ou portée incorrecte")
	arene._avancer(160.02)
	arene._avancer(159.99)
	verifier(coups[0]==1, "Double frappe après une correction de l'horloge")
	for id in ids:
		partie.get_node("Karts/"+str(id)).position = Vector3(15,0,0)
	for seconde in range(159,-1,-1):
		arene._avancer(float(seconde))
	verifier(coups[0]==8, "Nombre de frappes incorrect pour une manche de trois minutes")
	print("Marteau : %d coups, %d erreur(s)" % [coups[0],erreurs])
	# Sortie de l'estrade dans son axe, avec un kart lancé à sa vitesse de course.
	partie.remplir_bots(0)
	var kart := load("res://karts/kart.tscn").instantiate() as Kart
	kart.commandes = Pedale.new()
	kart.add_child(kart.commandes)
	root.add_child(kart)
	kart.reapparaitre(Transform3D(Basis(Vector3.UP,PI),Vector3(0,3.06,-34)))
	kart.velocity = Vector3.BACK*14.0
	var en_vol := false
	var reception := Vector3.ZERO
	for i in 130:
		await physics_frame
		if kart.position.z > -27 and kart.position.y > .7 and not kart.is_on_floor():
			en_vol = true
		if en_vol and kart.position.y < .15 and kart.is_on_floor():
			reception = kart.position
			break
	verifier(reception.z > -26 and reception.z < -6, "Réception du saut hors de la zone dégagée")
	print("Réception du saut au sol : ", reception)
	# Franchir les sept accès avec la collision et la conduite réelles.
	for trajet in [
		[Vector3(-42,.06,-33), Vector3.RIGHT, 3.0],
		[Vector3(42,.06,-33), Vector3.LEFT, 3.0],
		[Vector3(-14,.06,-13), Vector3.FORWARD, 3.0],
		[Vector3(14,.06,-13), Vector3.FORWARD, 3.0],
		[Vector3(44,.06,-25), Vector3.BACK, 2.0],
		[Vector3(44,.06,31), Vector3.FORWARD, 2.0],
		[Vector3(26,.06,3), Vector3.RIGHT, 2.0],
	]:
		var depart: Vector3 = trajet[0]
		var direction: Vector3 = trajet[1]
		kart.reapparaitre(Transform3D(Basis.looking_at(direction), depart))
		var atteint := false
		for i in 200:
			await physics_frame
			if kart.position.y >= trajet[2]-.03 and kart.is_on_floor():
				atteint = true
				break
		verifier(atteint, "Accès impraticable depuis %s" % depart)
	kart.queue_free()
	partie.queue_free()
	await process_frame
	quit(int(erreurs>0))
