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
	# Le vrai combat et les bots consultent ces deux gestionnaires.
	var venerarbre := preload("res://partie/venerarbre.gd").new()
	venerarbre.name = "Venerarbre"
	partie.add_child(venerarbre)
	venerarbre.set_physics_process(false)
	var admin := preload("res://partie/admin.gd").new()
	admin.name = "Admin"
	partie.add_child(admin)
	admin.set_process(false)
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
	if "--essai-popups" in OS.get_cmdline_user_args():
		print("Pop-ups : ", "OK" if valide else "échec")
		partie.free()
		quit(0 if valide else 1)
		return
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
	exiger(pouvoirs.vitesse_popups(1) == 1.0, "En solo, la salve garde sa vitesse de base.")
	pouvoirs.objet(1, "Salve de pop-ups")
	exiger(pouvoirs.actif(2, "popups"), "La première salve doit atteindre la victime.")
	var numero := 0
	for n: int in pouvoirs.effets:
		if pouvoirs.effets[n].type == "popups" and pouvoirs.effets[n].cible == 2:
			numero = n
	pouvoirs._physics_process(.2)
	exiger(not pouvoirs.objet(1, "Salve de pop-ups"), "Un même lanceur doit attendre six secondes.")
	autre.position = Vector3(0, .1, 1)
	pouvoirs.objet(3, "Salve de pop-ups")
	var e: Dictionary = pouvoirs.effets[numero]
	var apres_deux: float = e.restant
	exiger(is_equal_approx(e.vitesse_popups, 2.0), "Le deuxième impact doit accélérer les animations.")
	pouvoirs._physics_process(.2)
	pouvoirs.ajouter("popups", 4, 2, victime.position)
	exiger(is_equal_approx(e.vitesse_popups, 3.2) and e.restant < apres_deux - .2, "Le troisième impact doit encore raccourcir la salve.")
	var nombre := 0
	for effet: Dictionary in pouvoirs.effets.values():
		if effet.type == "popups" and effet.cible == 2:
			nombre += 1
	exiger(nombre == 1 and pouvoirs.effets.has(numero), "Trois impacts doivent garder une seule salve, sans remplacement.")
	# À trois joueurs, le premier impact est déjà joué à ×1,25.
	pouvoirs._physics_process(.78)
	exiger(not pouvoirs.actif(2, "popups"), "Trois salves rapides doivent finir en moins de 1,18 s au lieu de 2,5 s.")
	pouvoirs.ajouter("bouclier", 2, 2, victime.position)
	pouvoirs.objet(1, "Salve de pop-ups")
	exiger(not pouvoirs.actif(2, "popups") and pouvoirs.actif(2, "bouclier"), "Les quatre secondes libres doivent aussi préserver le bouclier.")
	pouvoirs.ajouter("popups", 3, 2, victime.position)
	exiger(not pouvoirs.actif(2, "popups"), "Le point central d'ajout doit refuser tout empilement pendant l'immunité.")
	# La recharge du lanceur reste active même après la fin des fenêtres.
	exiger(not pouvoirs.objet(1, "Salve de pop-ups"), "La recharge ne doit pas finir avec la salve.")
	pouvoirs._physics_process(3.9)
	exiger(not pouvoirs.accepte_popups(2), "L'immunité doit durer quatre secondes complètes.")
	pouvoirs._physics_process(.11)
	exiger(pouvoirs.accepte_popups(2), "La cible doit redevenir éligible après quatre secondes.")
	pouvoirs._physics_process(.93)
	exiger(pouvoirs.objet(1, "Salve de pop-ups"), "Le lanceur doit pouvoir relancer après six secondes.")
	vider()
	pouvoirs.ajouter("popups", 1, 2, victime.position)
	exiger(pouvoirs.actif(2, "popups"), "Une nouvelle salve doit redevenir possible.")
	pouvoirs.vider()
	exiger(pouvoirs.immunites_popups.is_empty(), "Une nouvelle manche doit oublier les immunités.")
	exiger(pouvoirs.recharges_popups.is_empty(), "La nouvelle manche doit oublier les recharges.")
	verifier_fenetres_popups()
	# Même un déluge ne dépasse pas ×4 et ne recule jamais la fin.
	pouvoirs.ajouter("popups", 1, 2, victime.position, Vector3.ZERO, 99.0)
	var fin: float = 2.5
	for i in 20:
		pouvoirs.ajouter("popups", i + 3, 2, victime.position)
		var effet: Dictionary = pouvoirs.effets[pouvoirs.numero]
		exiger(effet.restant <= fin and effet.vitesse_popups <= 4, "Le déluge doit seulement réduire la durée, à vitesse bornée.")
		fin = effet.restant
	exiger(is_equal_approx(fin, .625), "Vingt impacts doivent atteindre le plafond ×4 : 0,625 s au total.")
	pouvoirs.vider()
	autre.position = Vector3(12, .1, 0)

func verifier_fenetres_popups() -> void:
	var hud = load("res://ui/hud.gd").new()
	root.add_child(hud.zone_popups)
	hud.zone_popups.size = Vector2(1280, 720)
	for i in hud.NB_POPUPS:
		var rect: Control = hud.POPUP.instantiate()
		hud.zone_popups.add_child(rect)
		rect.hide()
		hud.rectangles.append(rect)
	var etats_initiaux: Dictionary = combat.etats
	const INTERVALLES_MS := {2:45.0, 3:36.0, 4:30.0, 5:28.928571, 6:28.125, 7:27.5, 8:27.0}
	for joueurs: int in INTERVALLES_MS:
		combat.etats = {}
		for id in range(1, joueurs + 1):
			combat.etats[id] = combat._etat_initial()
		pouvoirs.ajouter("popups", 1, 2, Vector3.ZERO)
		verifier_cadence_fenetres(hud, joueurs, INTERVALLES_MS[joueurs])
		pouvoirs.vider()
		if joueurs == 8:
			pouvoirs.ajouter("popups", 1, 2, Vector3.ZERO)
			pouvoirs.ajouter("popups", 3, 2, Vector3.ZERO)
			verifier_cadence_fenetres(hud, joueurs, 27.0 / 1.6)
			pouvoirs.vider()
	combat.etats = etats_initiaux
	hud.zone_popups.free()
	hud.etiquette_arbre.free()
	hud.panneau_arbre.free()
	hud.jauge_arbre.free()
	hud.free()

func verifier_cadence_fenetres(hud: Node, joueurs: int, intervalle_ms: float) -> void:
	const PAS := 1.0 / 60.0
	var ouvertes := {}
	var en_fermeture := {}
	var pic := 0
	var temps := 0.0
	var e: Dictionary = pouvoirs.effets[pouvoirs.numero]
	var duree := 2.5 * intervalle_ms / 45.0
	exiger(is_equal_approx(1000.0 * hud.INTERVALLE_ENTREE_POPUP / e.vitesse_popups, intervalle_ms),
		"À %d pilotes, les fenêtres doivent apparaître toutes les %.3f ms." % [joueurs, intervalle_ms])
	exiger(is_equal_approx(e.restant, duree), "La durée de la salve doit correspondre à la cadence des pilotes et des impacts.")
	hud.afficher_popups(pouvoirs, 2)
	exiger(hud.rectangles[0].visible and not hud.rectangles.back().visible, "Les entrées doivent être échelonnées.")
	while pouvoirs.actif(2, "popups") and temps < 3.0:
		pouvoirs._physics_process(PAS)
		temps += PAS
		hud.afficher_popups(pouvoirs, 2)
		var visibles := 0
		for rect: Control in hud.rectangles:
			if not rect.visible:
				continue
			visibles += 1
			if is_equal_approx(rect.scale.x, 1.0):
				ouvertes[rect] = true
			elif ouvertes.has(rect) and not en_fermeture.has(rect):
				exiger(ouvertes.size() == 25, "Les sorties doivent attendre que les 25 fenêtres soient ouvertes.")
				en_fermeture[rect] = true
		if visibles == 25 and pic < 25:
			var ecran := Rect2(Vector2.ZERO, hud.zone_popups.size)
			var zones: Array[Rect2] = []
			for rect: Control in hud.rectangles:
				var zone := Rect2(rect.position, rect.size)
				exiger(ecran.encloses(zone) and rect.size.x >= 90 and rect.size.y >= 80,
					"Les mèmes doivent rester reconnaissables et les fenêtres doivent tenir dans le HUD.")
				zones.append(zone)
			var superposees := 0
			for i in zones.size():
				for j in range(i + 1, zones.size()):
					var surface := minf(zones[i].get_area(), zones[j].get_area())
					if zones[i].intersection(zones[j]).get_area() > .12 * surface:
						superposees += 1
			exiger(superposees >= 12, "La salve doit former un empilement de fenêtres sur tout l'écran.")
		pic = maxi(pic, visibles)
	exiger(ouvertes.size() == 25 and pic == 25 and en_fermeture.size() == 25,
		"À %d pilotes et %.3f s, les 25 fenêtres doivent apparaître ensemble et chacune doit animer sa fermeture." % [joueurs, duree])
	exiger(absf(temps - duree) <= PAS + .00001 and hud.rectangles.all(func(rect: Control): return not rect.visible),
		"La fin de la salve doit libérer le HUD sans animation résiduelle.")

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
