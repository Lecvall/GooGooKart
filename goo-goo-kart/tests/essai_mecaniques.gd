extends SceneTree

const COMBAT := preload("res://partie/combat.gd")
const POUVOIRS := preload("res://partie/pouvoirs.gd")
var valide := true
var partie: Node3D
var combat: Node3D
var pouvoirs: Node3D
var karts: Node3D

class PartieEssai extends Node3D:
	var phase := "en_cours"
	var course = null
	var journal := false
	var scenario := ""

class CommandesBot extends KartInput:
	var but := Vector3.ZERO

func _initialize() -> void:
	verifier.call_deferred()

func exiger(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		valide = false

func sol(position_sol: Vector3, taille: Vector3, angle := 0.0) -> StaticBody3D:
	var corps := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = taille
	collision.shape = boite
	corps.add_child(collision)
	partie.add_child(corps)
	corps.position = position_sol
	corps.rotation.z = angle
	if DisplayServer.get_name() != "headless":
		var visuel := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = taille
		visuel.mesh = cube
		corps.add_child(visuel)
	return corps

func pilote(id: int, pos: Vector3) -> Kart:
	var k := preload("res://karts/kart_reseau.tscn").instantiate() as Kart
	k.name = str(id)
	karts.add_child(k)
	k.position = pos
	k.get_node("Pseudo").text = "Essai" + str(id)
	k.set_physics_process(false)
	combat.etats[id] = combat._etat_initial()
	return k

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
	sol(Vector3(0, -.5, 0), Vector3(30, 1, 50), .3)
	var k := pilote(1, Vector3(0, .1, 0))
	await physics_frame
	await physics_frame
	pouvoirs.objet(1, "Mine glitch")
	var e: Dictionary = pouvoirs.effets.values()[0]
	var v: Node3D = e.visuel
	pouvoirs.formes.placer(e, k, k, 0, 8)
	exiger(v.basis.y.dot(Vector3.UP.rotated(Vector3.FORWARD, -.3)) > .999,
		"La mine doit suivre la normale de la pente.")
	vider()
	k.position.y = 8
	combat.etats[1].arme = "Mine glitch"
	combat._tirer(1, Vector3.FORWARD)
	exiger(pouvoirs.effets.is_empty(), "Une mine ne doit pas être posée 8 m sous un kart en l'air.")
	exiger(combat.etats[1].arme == "Mine glitch", "Une pose impossible doit conserver la mine.")
	sol(Vector3(40, -.5, 0), Vector3(6, 1, 25))
	sol(Vector3(60, -.5, -10), Vector3(20, 1, 55))
	sol(Vector3(60, 1, 2.5), Vector3(8, 3, .5))
	sol(Vector3(120, -.5, 0), Vector3(20, 1, 25))
	var rampe := sol(Vector3(90, -.5, 0), Vector3(12, 1, 18))
	rampe.rotation.x = -.5
	await physics_frame
	await physics_frame
	k.position = Vector3(120, .1, 0)
	exiger(pouvoirs.deposer("flaque", 1), "La flaque doit se poser sur un sol large.")
	e = pouvoirs.effets.values()[0]
	exiger(is_equal_approx(e.pose_sol.rayon, 3.0), "Le rayon nominal de la flaque doit rester de 3 m.")
	vider()
	k.position = Vector3(42, .1, 0)
	exiger(pouvoirs.deposer("flaque", 1), "La flaque doit pouvoir rétrécir au bord.")
	e = pouvoirs.effets.values()[0]
	exiger(is_equal_approx(e.pose_sol.rayon, .75), "La réduction depuis 3 m doit permettre une pose à 0,75 m.")
	exiger(e.pose_sol.rayon < pouvoirs.RAYON_FLAQUE, "La flaque ne doit pas dépasser dans le vide.")
	var cible := pilote(2, e.position + Vector3.RIGHT * 1.2)
	exiger(not pouvoirs.touche(e, cible), "Le rayon serveur doit correspondre à la flaque réduite.")
	vider()
	var cercle := preload("res://effets/zone_sol.gd").new()
	partie.add_child(cercle)
	cercle.actualiser(Vector3(42, .1, 0), 2)
	exiger(cercle.mesh.get_surface_count() == 1, "Le cercle doit conserver ses morceaux soutenus par le sol.")
	var sommets: PackedVector3Array = cercle.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for sommet: Vector3 in sommets:
		exiger(sommet.x <= 43.06 and absf(sommet.y - .055) < .02, "Le cercle doit être collé au sol et coupé au bord.")
	cercle.queue_free()
	k.position = Vector3(90, .17, 0)
	exiger(pouvoirs.deposer("mine", 1), "La mine doit aussi se poser en montée derrière le kart.")
	e = pouvoirs.effets.values()[0]
	exiger(e.position.y > .7 and e.pose_sol.normale.dot(Vector3.UP.rotated(Vector3.RIGHT, -.5)) > .999,
		"La pose en montée doit suivre la hauteur et la normale de la rampe.")
	vider()
	k.position = Vector3(60, .1, 0)
	exiger(pouvoirs.deposer("mine", 1), "La mine doit se rapprocher si un mur gêne sa pose.")
	e = pouvoirs.effets.values()[0]
	exiger(e.position.z <= 1.55 and e.position.z > 1, "La mine doit rester derrière le kart, avant le mur.")
	var pose_mine: Vector3 = e.position
	k.rotation.y = 1.8
	pouvoirs.formes.placer(e, k, k, 0, 8)
	exiger(e.visuel.basis.is_equal_approx(Basis.IDENTITY) and e.visuel.position == pose_mine,
		"La mine posée ne doit plus tourner avec son propriétaire.")
	vider()
	var carbo := preload("res://effets/carbo_glissade.tscn").instantiate()
	partie.add_child(carbo)
	exiger(carbo.gouttes.multimesh.instance_count == 40, "La garniture Carbo doit conserver ses 40 lardons après export.")
	carbo.free()
	verifier_knackis(k, cible)
	verifier_dj(k, cible)
	await verifier_mortier(k)
	print("Mécaniques objets : ", "OK" if valide else "échec")
	quit(0 if valide else 1)

func vider() -> void:
	for n: int in pouvoirs.effets.keys():
		pouvoirs.retirer(n)
	combat.vider_roquettes()
	for k: Kart in karts.get_children():
		k.set_physics_process(false)
		k.velocity = Vector3.ZERO

func verifier_knackis(k: Kart, cible: Kart) -> void:
	k.position = Vector3(60, .1, -8)
	k.rotation = Vector3.ZERO
	cible.position = Vector3(60, .1, -12)
	combat.etats[1].arme = "Knacki froide"
	combat._tirer(1, Vector3.FORWARD)
	exiger(combat.roquettes.size() == 3, "Un tir doit créer trois Knackis.")
	var projectiles: Array = combat.roquettes.values()
	exiger(is_equal_approx(projectiles[0].visuel.position.distance_to(projectiles[2].visuel.position), 1.7), "La salve doit couvrir 1,7 m de large.")
	var touches: Dictionary = projectiles[0].touches
	var centre := cible.position + Vector3.UP * .42 + Vector3.FORWARD * 3
	combat.exploser(centre, 1, touches)
	combat.exploser(centre, 1, projectiles[1].touches)
	combat.exploser(centre, 1, projectiles[2].touches)
	exiger(combat.etats[2].pv == 33, "Une cible ne doit subir que 67 dégâts pour toute la salve.")
	vider()
	combat.etats[2].pv = 100
	pouvoirs.ajouter("bouclier", 2, 2, cible.position)
	touches = {}
	for i in 3:
		combat.exploser(centre, 1, touches)
	exiger(combat.etats[2].pv == 100 and not pouvoirs.actif(2, "bouclier"), "Un bouclier doit absorber toute la salve.")
	vider()
	print("Knacki : trois tirs, un impact par cible, bouclier partagé OK")

func verifier_dj(k: Kart, cible: Kart) -> void:
	k.position = Vector3(60, .1, -8)
	cible.position = k.position + Vector3.RIGHT * 17
	combat.etats[2].pv = 100
	var onde := {"source":1, "position":k.position, "age":pouvoirs.DUREES.onde, "touches":{}}
	pouvoirs.propager_onde(onde)
	pouvoirs.propager_onde(onde)
	exiger(combat.etats[2].pv == 80, "L'onde doit infliger 20 dégâts une seule fois à 17 m.")
	exiger(pouvoirs.actif(2, "brouille") and cible.velocity.x > 0, "L'onde doit faire danser et pousser sa victime.")
	var brouillage: Dictionary = pouvoirs.effets.values()[0]
	exiger(brouillage.restant == 7, "Le brouillage doit durer 7 s.")
	combat.etats[2].arme = "Knacki froide"
	combat._tirer(2, Vector3.FORWARD)
	exiger(combat.etats[2].arme == "Knacki froide", "Le tir manuel doit être refusé pendant la danse.")
	brouillage.age = 2.1
	pouvoirs.simuler(pouvoirs.effets.keys()[0], brouillage)
	exiger(combat.etats[2].arme.is_empty() and combat.roquettes.size() == 3, "DJ doit déclencher l'objet au hasard sur le serveur.")
	vider()
	combat.etats[2].pv = 100
	cible.position = k.position + Vector3.RIGHT * 19
	onde.touches = {}
	pouvoirs.propager_onde(onde)
	exiger(combat.etats[2].pv == 100 and pouvoirs.effets.is_empty(), "L'onde doit rester plafonnée à 18 m.")
	print("DJ : portée, impact unique, poussée, danse et objet imposé OK")

func evenement_objet(mode: int, presse: bool) -> void:
	var ev: InputEvent
	if mode == 0:
		var touche := InputEventKey.new()
		touche.physical_keycode = KEY_E
		touche.pressed = presse
		ev = touche
	else:
		var bouton := InputEventJoypadButton.new()
		bouton.button_index = JOY_BUTTON_LEFT_SHOULDER
		bouton.device = 0
		bouton.pressed = presse
		ev = bouton
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func verifier_mortier(k: Kart) -> void:
	k.position = Vector3(60, .1, -8)
	k.rotation = Vector3.ZERO
	# La vitesse du kart ne doit plus envoyer les boules à 60 m.
	k.velocity = Vector3.FORWARD * 35
	for charge in [0.0, .5, 1.0, 100.0]:
		var destinations: Array[Vector3] = pouvoirs.cibles_mortier(k, Vector3.FORWARD, charge)
		for chute: Vector3 in destinations:
			var distance := Vector2(chute.x - k.position.x, chute.z - k.position.z).length()
			exiger(distance >= 3.99 and distance <= 18.01, "Le mortier doit respecter les bornes, même à grande vitesse.")
		var attendu := lerpf(4, 18, clampf(charge, 0, 1))
		exiger(is_equal_approx(Vector2(destinations[1].x - k.position.x, destinations[1].z - k.position.z).length(), attendu), "Le maintien doit contrôler la portée centrale.")
	for mode in 2:
		combat.etats[1].arme = "Caca boudin"
		evenement_objet(mode, true)
		exiger(Input.is_action_pressed("p1_objet"), "Le clavier et la manette doivent maintenir l'action Objet.")
		combat.demander_tir(k)
		combat.actualiser_visee()
		exiger(pouvoirs.effets.is_empty() and combat.etats[1].arme == "Caca boudin", "Maintenir ne doit pas tirer.")
		combat.charges[1] = Time.get_ticks_msec() - 600
		if mode == 0 and DisplayServer.get_name() != "headless":
			exiger(is_instance_valid(combat.apercu), "Le tireur doit voir son arc local.")
			var camera := Camera3D.new()
			partie.add_child(camera)
			camera.position = k.position + Vector3(12, 14, 14)
			camera.look_at(k.position + Vector3.FORWARD * 5)
			camera.current = true
			var soleil := DirectionalLight3D.new()
			soleil.rotation_degrees = Vector3(-55, -30, 0)
			partie.add_child(soleil)
			combat.debut_visee = Time.get_ticks_msec() - 600
			combat.apercu.prochaine_image = 0
			combat.actualiser_visee()
			# Laisser finir les effets brefs des contrôles précédents avant la capture.
			await create_timer(.8).timeout
			combat.apercu.prochaine_image = 0
			combat.actualiser_visee()
			await RenderingServer.frame_post_draw
			var args := OS.get_cmdline_user_args()
			var option := args.find("--capture")
			if option >= 0 and option + 1 < args.size():
				root.get_texture().get_image().save_png(args[option + 1])
		evenement_objet(mode, false)
		combat.actualiser_visee()
		exiger(pouvoirs.effets.values().filter(func(e): return e.type == "caca").size() == 3 and combat.etats[1].arme.is_empty(), "Relâcher doit tirer trois boules.")
		vider()
	var touches := preload("res://ui/hud/commandes_tactiles.gd").new()
	root.add_child(touches)
	touches.size = Vector2(844, 390)
	await process_frame
	combat.etats[1].arme = "Caca boudin"
	for presse in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 9
		ev.position = touches.zones["p1_objet"].get_center() * touches.echelle
		ev.pressed = presse
		root.push_input(ev, true)
		if presse:
			combat.demander_tir(k)
		combat.actualiser_visee()
		if presse:
			exiger(pouvoirs.effets.is_empty(), "Le bouton tactile doit maintenir la charge.")
	exiger(combat.etats[1].arme.is_empty(), "Le relâchement tactile doit tirer.")
	touches.queue_free()
	vider()
	var bot := pilote(-1, k.position)
	bot.commandes = CommandesBot.new()
	bot.commandes.but = bot.position + Vector3.FORWARD * 13
	bot.add_child(bot.commandes)
	combat.etats[-1].arme = "Caca boudin"
	combat.demander_tir(bot)
	var boules: Array = pouvoirs.effets.values().filter(func(e): return e.type == "caca")
	var trajet: Vector3 = boules[1].direction
	exiger(is_equal_approx(Vector2(trajet.x, trajet.z).length(), 13), "Le bot doit choisir la portée de sa cible.")
	vider()
	print("Mortier : bornes 4 à 18 m, clavier, manette, tactile et cible du bot OK")
