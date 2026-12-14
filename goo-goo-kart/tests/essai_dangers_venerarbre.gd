## Les dangers visent le pilote à pied et ignorent le kart garé.
extends SceneTree

var erreurs := 0

func _initialize() -> void:
	executer.call_deferred()

func verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		printerr("ÉCHEC : " + message)

func preparer(id: String) -> Node3D:
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.choisir_arene_initiale(id)
	root.add_child(partie)
	await physics_frame
	await physics_frame
	partie.phase = "en_cours"
	partie.fin_ms = Time.get_ticks_msec() + 180000
	partie.set_physics_process(false)
	partie.get_node("Venerarbre").set_physics_process(false)
	partie.get_node("Combat").set_physics_process(false)
	partie.get_node("Pouvoirs").set_physics_process(false)
	partie.get_node("Arene").set_physics_process(false)
	partie._inscrire_kart(-101, "Piéton", 0)
	partie._inscrire_kart(-102, "Lanceur", 4)
	for kart in partie.get_node("Karts").get_children():
		kart.set_physics_process(false)
	partie.get_node("Combat").etats[-101].protection = 0
	var arbre = partie.get_node("Venerarbre")
	arbre.charges[-101] = true
	arbre.activer(-101)
	return partie

func executer() -> void:
	var partie := await preparer("palais")
	await physics_frame
	await physics_frame
	var arbre = partie.get_node("Venerarbre")
	var combat = partie.get_node("Combat")
	var arene = partie.get_node("Arene")
	partie.get_node("Karts/-101").position = arene.DISQUE
	arbre.personnages[-101].position = Vector3(30, 0, 25)
	arene._frapper()
	verifier(combat.etats[-101].pv == 100, "Marteau ignore le kart garé")
	partie.get_node("Karts/-101").position = Vector3(30, 0, 25)
	arbre.personnages[-101].position = arene.DISQUE
	arene._frapper()
	verifier(combat.etats[-101].pv == 0 and not arbre.est_actif(-101), "Marteau tue le piéton sur son disque")
	partie.free()

	partie = await preparer("mine")
	await physics_frame
	await physics_frame
	arbre = partie.get_node("Venerarbre")
	combat = partie.get_node("Combat")
	arene = partie.get_node("Arene")
	partie.get_node("Karts/-101").position = Vector3(0, -2, 0)
	arbre.personnages[-101].position = Vector3(30, .1, 25)
	arene._physics_process(.016)
	verifier(combat.etats[-101].pv == 100, "Mine ignore le kart garé sous le sol")
	arbre.personnages[-101].position = Vector3(0, -2, 0)
	arene._physics_process(.016)
	verifier(combat.etats[-101].pv == 0, "Mine tue le piéton tombé")
	partie.free()

	partie = await preparer("lac")
	await physics_frame
	await physics_frame
	arbre = partie.get_node("Venerarbre")
	combat = partie.get_node("Combat")
	partie.get_node("Karts/-101").position = Vector3(0, -1.4, 0)
	partie.get_node("Arene")._tomber_a_l_eau(partie.get_node("Karts/-101"))
	verifier(combat.etats[-101].pv == 100, "Eau ignore le kart garé")
	arbre.personnages[-101].position = Vector3(0, -1.4, 0)
	partie.get_node("Arene")._tomber_a_l_eau(arbre.personnages[-101])
	verifier(combat.etats[-101].pv == 0 and not arbre.est_actif(-101), "Noyade du piéton")
	partie.free()

	partie = await preparer("palais")
	await physics_frame
	await physics_frame
	arbre = partie.get_node("Venerarbre")
	combat = partie.get_node("Combat")
	var pouvoirs = partie.get_node("Pouvoirs")
	partie.get_node("Karts/-101").position = Vector3(0, .1, 12)
	arbre.personnages[-101].position = Vector3(20, .1, 12)
	pouvoirs.ajouter("bouteille", -102, 0, Vector3(0, .1, 12), Vector3.ZERO)
	pouvoirs.frappe.exploser(pouvoirs.numero, pouvoirs.effets[pouvoirs.numero])
	verifier(combat.etats[-101].pv == 100, "Frappe aérienne ignore le kart garé")
	pouvoirs.ajouter("bouteille", -102, 0, Vector3(20, .1, 12), Vector3.ZERO)
	pouvoirs.frappe.exploser(pouvoirs.numero, pouvoirs.effets[pouvoirs.numero])
	verifier(combat.etats[-101].pv == 100 - pouvoirs.frappe.DEGATS, "Frappe aérienne à pleine puissance sur le piéton")
	partie.free()
	print("Dangers Vénérarbre : %d erreur(s)" % erreurs)
	quit(int(erreurs > 0))
