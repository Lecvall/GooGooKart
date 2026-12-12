extends "res://tests/essai_mecaniques.gd"
## Essai ciblé du rework : serveur, limites spatiales et confidentialité des visuels.

class CubesEssai extends Node3D:
	var cubes := {}

var sons_vomi := 0

func verifier() -> void:
	partie = PartieEssai.new()
	karts = Node3D.new()
	karts.name = "Karts"
	partie.add_child(karts)
	combat = COMBAT.new()
	combat.name = "Combat"
	partie.add_child(combat)
	pouvoirs = POUVOIRS.new()
	pouvoirs.name = "Pouvoirs"
	partie.add_child(pouvoirs)
	root.add_child(partie)
	combat.set_physics_process(false)
	pouvoirs.set_physics_process(false)
	sol(Vector3(0, -.5, 0), Vector3(40, 1, 50))
	var lanceur := pilote(1, Vector3(0, .1, 0))
	var victime := pilote(2, Vector3(0, .1, -5))
	var autre := pilote(3, Vector3(12, .1, 0))
	await physics_frame
	await physics_frame
	verifier_popups(victime, autre)
	verifier_vomi(lanceur, victime)
	var mur := sol(Vector3(0, 1.5, -4), Vector3(30, 3, .5))
	await physics_frame
	await physics_frame
	exiger(pouvoirs.projeter_vomi(1, Vector3.FORWARD), "Le jet doit conserver une flaque avant le mur.")
	exiger(pouvoirs.effets.size() == 1, "Aucune flaque ne doit traverser le mur.")
	vider()
	mur.free()
	lanceur.position.y = 8
	exiger(not pouvoirs.projeter_vomi(1, Vector3.FORWARD), "Le vomi ne doit pas viser un étage sous un kart en vol.")
	lanceur.position.y = .1
	exiger(pouvoirs.projeter_vomi(1, Vector3.BACK), "Le jet doit aussi se lancer vers l'arrière.")
	for e: Dictionary in pouvoirs.effets.values():
		exiger(e.position.z > 0, "Le frein doit inverser le sens du jet.")
	vider()
	verifier_marqueurs()
	await verifier_bots()
	print("Gameplay : ", "OK" if valide else "échec")
	partie.free()
	quit(0 if valide else 1)

func verifier_popups(victime: Kart, autre: Kart) -> void:
	pouvoirs.objet(1, "Salve de pop-ups")
	exiger(pouvoirs.actif(2, "popups"), "La première salve doit atteindre la victime.")
	var numero: int = pouvoirs.numero
	pouvoirs.objet(3, "Salve de pop-ups")
	exiger(pouvoirs.numero == numero + 1, "Une seconde salve ne doit pas remplacer les pop-ups actifs.")
	pouvoirs._physics_process(2.5)
	exiger(not pouvoirs.actif(2, "popups"), "La salve doit finir au bout de 2,5 s.")
	pouvoirs.ajouter("bouclier", 2, 2, victime.position)
	pouvoirs.objet(1, "Salve de pop-ups")
	exiger(not pouvoirs.actif(2, "popups") and pouvoirs.actif(2, "bouclier"), "Les quatre secondes libres doivent aussi préserver le bouclier.")
	pouvoirs.ajouter("popups", 3, 2, victime.position)
	exiger(not pouvoirs.actif(2, "popups"), "Le point central d'ajout doit refuser tout empilement pendant l'immunité.")
	pouvoirs._physics_process(3.9)
	exiger(not pouvoirs.accepte_popups(2), "L'immunité doit durer quatre secondes complètes.")
	pouvoirs._physics_process(.11)
	exiger(pouvoirs.accepte_popups(2), "La cible doit redevenir éligible après quatre secondes.")
	vider()
	pouvoirs.ajouter("popups", 1, 2, victime.position)
	exiger(pouvoirs.actif(2, "popups"), "Une nouvelle salve doit redevenir possible.")
	pouvoirs.vider()
	exiger(pouvoirs.immunites_popups.is_empty(), "Une nouvelle manche doit oublier les immunités.")
	autre.position = Vector3(12, .1, 0)

func verifier_vomi(lanceur: Kart, victime: Kart) -> void:
	pouvoirs.effet_declenche.connect(func(type: String, _id: int):
		if type == "flaque": sons_vomi += 1)
	pouvoirs.pilotes[1] = "googoo"
	pouvoirs.prochain[1] = "googoo"
	pouvoirs.recharge[1] = 0
	pouvoirs.activer_pour(1, false)
	exiger(pouvoirs.effets.size() == 3, "GooGoo doit déposer trois flaques au lieu d'une.")
	exiger(sons_vomi == 1, "Un jet de trois flaques doit jouer un seul son de vomi.")
	exiger(pouvoirs.secondes_recharge(1) == 24, "La recharge de 24 s doit rester identique.")
	for e: Dictionary in pouvoirs.effets.values():
		exiger(e.position.z < 0 and is_equal_approx(e.pose_sol.rayon, 3), "Les trois flaques doivent avoir un rayon de 3 m et partir devant.")
		pouvoirs.simuler(0, e)
	exiger(combat.etats[2].pv == 82, "Le chevauchement doit infliger seulement 18 dégâts.")
	exiger(combat.etats[1].pv == 100, "Le lanceur doit être immunisé à son propre vomi.")
	exiger(pouvoirs.actif(2, "commandes_folles"), "Le vomi doit conserver les commandes inversées.")
	pouvoirs._physics_process(.01)
	exiger(victime.inverse and is_equal_approx(victime.facteur_glisse, .7), "La victime doit subir inversion et ralentissement de 30 %.")
	exiger(not lanceur.inverse, "Le lanceur doit garder ses commandes.")
	vider()
	for k: Kart in karts.get_children():
		combat.etats[int(str(k.name))].pv = 100

func verifier_marqueurs() -> void:
	# Instanciation directe aussi en headless pour tester les noeuds visuels réels.
	for proprietaire in [false, true]:
		var boule := preload("res://effets/caca_boule.tscn").instantiate()
		boule.configurer({"cible_visible": proprietaire})
		partie.add_child(boule)
		exiger(is_instance_valid(boule.marqueur_caca) == proprietaire, "Seul le lanceur doit créer un marqueur de chute.")
		boule.free()

func verifier_bots() -> void:
	var cubes := CubesEssai.new()
	cubes.name = "Cubes"
	partie.add_child(cubes)
	cubes.set_physics_process(false)
	var arene := Node3D.new()
	arene.name = "Arene"
	partie.add_child(arene)
	var bot := pilote(-1, Vector3(15, .1, 0))
	karts.get_node("3").position = Vector3(-15, .1, 0)
	var cible := karts.get_node("2") as Kart
	cible.position = Vector3(15, .1, -6)
	var conduite := preload("res://bots/conduite.gd").new()
	bot.commandes = conduite
	bot.add_child(conduite)
	pouvoirs.pilotes[-1] = "googoo"
	pouvoirs.prochain[-1] = "googoo"
	pouvoirs.recharge[-1] = 0
	await physics_frame
	conduite.decider()
	exiger(pouvoirs.effets.size() == 3 and pouvoirs.secondes_recharge(-1) > 0, "Un bot doit utiliser le jet sur un adversaire aligné à six mètres.")
	vider()
	pouvoirs.recharge[-1] = 0
	cible.position = Vector3(15, .1, -16)
	karts.get_node("3").position = Vector3(-15, .1, 0)
	conduite.decider()
	exiger(pouvoirs.effets.is_empty(), "Un bot doit attendre une cible à portée.")
