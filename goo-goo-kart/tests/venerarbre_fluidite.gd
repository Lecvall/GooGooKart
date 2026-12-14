## Marche prédite à 60 Hz, images à 120 Hz et poses à 20 Hz retardées avec gigue.
extends Node

const Personnage := preload("res://partie/personnage_venerarbre.gd")
var echecs := 0

class ControleEssai extends "res://ui/venerarbre_controles.gd":
	var coups_presentes := 0
	# Les axes et boutons restent ceux d'Input.
	func manettes_connectees() -> PackedInt32Array: return PackedInt32Array([0])
	func delai_rendu_tir(delta: float) -> float: return delta
	func presenter_tir() -> void:
		super()
		coups_presentes += 1

class GestionnaireEssai extends Node:
	var personnages := {}
	var tirs := 0
	func est_actif(_id: int) -> bool: return true
	func commander_local(_marche: Vector2, _lacet: float, _tangage: float, tir: bool, _vise: bool, _course := false, _saut := false) -> void:
		if tir: tirs += 1

func verifier(condition: bool, texte: String) -> void:
	if not condition:
		echecs += 1
		push_error(texte)

func _ready() -> void:
	essayer.call_deferred()

func souris(presse: bool, bouton := MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = bouton
	ev.pressed = presse
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func manette(axe: int, valeur: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = 0
	ev.axis = axe
	ev.axis_value = valeur
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func essayer() -> void:
	var monde := Node3D.new()
	get_tree().root.add_child(monde)
	var sol := StaticBody3D.new()
	var forme := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = Vector3(200, 1, 200)
	forme.shape = boite
	sol.add_child(forme)
	sol.position.y = -0.5
	monde.add_child(sol)
	var serveur := Personnage.new()
	var client := Personnage.new()
	monde.add_child(serveur)
	monde.add_child(client)
	serveur.position.y = 0.05
	client.position = serveur.position
	var distant := Personnage.new()
	monde.add_child(distant)
	distant.position = serveur.position
	for nom in ["Combat", "Karts"]:
		var noeud := Node3D.new()
		noeud.name = nom
		monde.add_child(noeud)
	var autorite = load("res://partie/venerarbre.gd").new()
	monde.add_child(autorite)
	autorite.set_physics_process(false)
	autorite.actifs[10] = {"numero": 0, "session": 1, "entree": 0.0, "marche": Vector2.ZERO, "lacet": 0.0, "tangage": 0.0, "tir": false, "vise": false}
	var gestionnaire := GestionnaireEssai.new()
	monde.add_child(gestionnaire)
	gestionnaire.personnages[1] = client
	var controle = ControleEssai.new()
	controle.gestionnaire = gestionnaire
	gestionnaire.add_child(controle)
	controle.set_process(false)
	controle._process(0.0)
	var prediction := client.has_method("predire")
	var paquets: Array[Dictionary] = []
	var entrees: Array[Dictionary] = []
	var precedente: Vector3 = controle.camera.global_position
	var maximum := 0.0
	var minimum := INF
	var immobiles := 0
	var distant_precedent := 0.0
	var distant_max := 0.0
	var distant_min := INF
	for tick in 240:
		await get_tree().physics_frame
		if prediction:
			client.predire(Vector2(0, -1), 0.0, 0.0, false, false, 1.0 / 60)
			if tick % 3 == 0:
				entrees.append({"arrivee": tick + [5, 9, 6, 8][(tick / 3 as int) % 4], "lot": client.historique.slice(maxi(0, client.historique.size() - 32)).duplicate(true)})
			while not entrees.is_empty() and entrees[0].arrivee <= tick:
				autorite.recevoir_commandes(10, entrees.pop_front().lot, 1)
			autorite.horloge = tick / 60.0
			var avance: bool = autorite.consommer_commande(10)
			serveur.avancer(autorite.actifs[10].marche if avance else Vector2.ZERO, 1.0 / 60)
		else:
			serveur.avancer(Vector2(0, -1), 1.0 / 60)
		if tick == 120:
			# Petit désaccord réel : le serveur corrige de 40 cm en arrière.
			serveur.position.z += 0.4
		if tick % 3 == 0:
			# 80 à 150 ms aller simple, déterministes, avec arrivées groupées.
			var retard: int = [5, 9, 6, 8, 5, 7][(tick / 3 as int) % 6]
			paquets.append({"arrivee": tick + retard, "position": serveur.position, "vitesse": serveur.velocity, "numero": autorite.actifs[10].numero if prediction else tick + 1, "instant": tick / 60.0, "lacet": 0.0, "tangage": 0.0})
		while not paquets.is_empty() and paquets[0].arrivee <= tick:
			var etat: Dictionary = paquets.pop_front()
			if prediction:
				client.recevoir_pose(etat, true)
				distant.recevoir_pose(etat, false, tick / 60.0)
			else: client.position = etat.position
		if prediction:
			distant.interpoler(1.0 / 60, tick / 60.0)
			if tick > 40:
				distant_max = maxf(distant_max, absf(distant.position.z - distant_precedent))
				# Exclure la correction volontaire du serveur sur le témoin distant.
				if tick < 115 or tick > 155:
					distant_min = minf(distant_min, distant_precedent - distant.position.z)
			distant_precedent = distant.position.z
		for image in 2:
			if controle.has_method("actualiser_camera"):
				controle.actualiser_camera(1.0 / 120, (image + 1) / 2.0)
			var actuelle: Vector3 = controle.camera.global_position
			var pas := precedente.z - actuelle.z
			if tick > 20:
				maximum = maxf(maximum, absf(pas))
				minimum = minf(minimum, pas)
				if absf(pas) < 0.0001: immobiles += 1
			precedente = actuelle
	print("Fluidité 120 images/s : pas min=%.4f m, max=%.4f m, images immobiles=%d" % [minimum, maximum, immobiles])
	verifier(minimum >= -0.001, "Aucun retour en arrière avec latence et gigue")
	verifier(maximum < 0.09, "Aucun saut caméra supérieur à 9 cm à 120 images/s")
	verifier(immobiles == 0, "La caméra avance à chaque image pendant la marche")
	verifier(not prediction or client.acquitte > 200, "Les vrais acquittements serveur réconcilient la prédiction")
	verifier(not prediction or distant_max < 0.25 and distant_min >= -0.001, "Interpolation des autres piétons malgré la gigue")
	# Bornage et déduplication sur le vrai chemin de réception serveur.
	var avant: int = autorite.actifs[10].numero
	var lot := [{"numero": avant + 1, "marche": Vector2(100, 100), "lacet": 100.0, "tangage": 100.0, "tir": true, "vise": false}]
	autorite.commandes_en_attente.clear()
	autorite.recevoir_commandes(10, lot, 0)
	verifier(not autorite.consommer_commande(10), "Refus d'une commande de la transformation précédente")
	autorite.recevoir_commandes(10, lot, 1)
	autorite.recevoir_commandes(10, lot, 1)
	verifier(autorite.consommer_commande(10) and not autorite.consommer_commande(10), "Un numéro de commande ne produit qu'un pas serveur")
	verifier(autorite.actifs[10].marche.length() <= 1.001 and absf(autorite.actifs[10].tangage) <= 1.45, "Vitesse et visée toujours bornées au serveur")
	if prediction:
		# Un grand replacement doit rester immédiat, sans traîner une caméra loin du corps.
		var destination := Vector3(15, 0.05, 0)
		client.recevoir_pose({"numero": client.numero_local, "position": destination, "vitesse": Vector3.ZERO}, true)
		await get_tree().physics_frame
		client.predire(Vector2.ZERO, 0.0, 0.0, false, false, 1.0 / 60)
		verifier(client.position.distance_to(destination) < 0.1 and client.decalage_vue.is_zero_approx(), "Un gros écart téléporte la capsule et sa vue")
	# Le recul ne doit jamais changer la visée, quelle que soit l'entrée.
	var tactile = load("res://ui/hud/commandes_tactiles.gd").new()
	monde.add_child(tactile)
	tactile.set_process(false)
	tactile.size = Vector2(1000, 600)
	tactile.configurer_arbre(true, false)
	for mode in ["souris", "manette", "tactile"]:
		controle.tactile = tactile if mode == "tactile" else null
		controle.tangage = 0.2
		if mode == "souris":
			# Le serveur d'affichage headless ne possède pas de pointeur à verrouiller.
			controle.viser_souris(Vector2(0, -10))
		elif mode == "manette":
			manette(JOY_AXIS_RIGHT_Y, -0.5)
		else:
			tactile.regard = Vector2(0, -10)
		controle._process(1.0 / 120)
		manette(JOY_AXIS_RIGHT_Y, 0)
		var avant_tir: float = controle.tangage
		verifier(avant_tir > 0.2, "Regard vers le haut : " + mode)
		var pitch_min := INF
		var pitch_max := -INF
		var arme_max := 0.0
		var coups_avant: int = controle.coups_presentes
		var tirs_avant := gestionnaire.tirs
		for image in 360:
			if mode == "souris": souris(image < 240)
			elif mode == "manette": manette(JOY_AXIS_TRIGGER_RIGHT, 1.0 if image < 240 else 0.0)
			elif image == 0 or image == 240:
				var toucher := InputEventScreenTouch.new()
				toucher.index = 7
				toucher.position = tactile.zones.tir.get_center() * tactile.echelle
				toucher.pressed = image == 0
				tactile._input(toucher)
			controle._process(1.0 / 120)
			controle.fusil._process(1.0 / 120)
			arme_max = maxf(arme_max, controle.fusil._arme.rotation.x)
			pitch_min = minf(pitch_min, controle.camera.global_rotation.x)
			pitch_max = maxf(pitch_max, controle.camera.global_rotation.x)
		print("Tangage %s avant=%.3f°, pendant=[%.3f°, %.3f°], après=%.3f°, recul arme=%.2f°" % [mode, rad_to_deg(avant_tir), rad_to_deg(pitch_min), rad_to_deg(pitch_max), rad_to_deg(controle.camera.global_rotation.x), rad_to_deg(arme_max)])
		verifier(gestionnaire.tirs - tirs_avant >= 239, "Deux secondes de tir effectif : " + mode)
		verifier(controle.coups_presentes - coups_avant == 20, "Vingt éclairs prédits en deux secondes : " + mode)
		verifier(pitch_min >= avant_tir - 0.001, "Le tir ne baisse jamais la visée : " + mode)
		verifier(absf(controle.camera.global_rotation.x - avant_tir) <= deg_to_rad(1), "Retour de visée à ±1 degré : " + mode)
		verifier(is_equal_approx(controle.tangage, avant_tir), "Le recul ne dérive pas dans les entrées : " + mode)
		verifier(arme_max > 0.05 and is_zero_approx(controle.fusil._arme.rotation.x), "L'arme se relève puis revient au repos : " + mode)
	controle.tactile = null
	souris(true)
	controle._process(0.0)
	var apres_clic: int = controle.coups_presentes
	for _image in 8:
		controle._process(.125)
	verifier(controle.coups_presentes - apres_clic == 10, "Dix tirs en une seconde de rafale à huit images/s")
	souris(false)
	controle._process(0.0)
	# Le clic droit zoome aussi pointeur libre, sans transformer un glisser en regard.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	controle.lacet = 0.0
	controle.tangage = 0.0
	souris(true, MOUSE_BUTTON_RIGHT)
	var libre := InputEventMouseMotion.new()
	libre.screen_relative = Vector2(30, -20)
	controle._input(libre)
	controle._process(0.1)
	verifier(is_zero_approx(controle.lacet) and is_zero_approx(controle.tangage) and controle.camera.fov < 75,
		"Le zoom seul garde les angles du pointeur libre")
	souris(false, MOUSE_BUTTON_RIGHT)
	# Inverser le geste dès l'image qui suit la butée, pendant la même rafale.
	var reglages := get_node_or_null("/root/Commandes")
	if reglages:
		reglages.sensibilite_souris = 1.0
	var pixel_css := maxf(DisplayServer.screen_get_scale(), 1.0)
	souris(true)
	for sens: float in [-1.0, 1.0]:
		controle.lacet = 0.0
		controle.tangage = sens * 1.2
		controle.viser_souris(Vector2(0, -160 * sens) * pixel_css)
		controle._process(1.0 / 120)
		verifier(is_equal_approx(controle.tangage, sens * 1.35), "Butée de tangage atteinte")
		controle.viser_souris(Vector2(24, 40 * sens) * pixel_css)
		controle._process(1.0 / 120)
		verifier(is_equal_approx(controle.tangage, sens * 1.25) and is_equal_approx(controle.lacet, -0.06),
			"Les deux axes répondent dès le retour de butée")
	souris(false)
	controle.survol = 2
	controle.suivi = Vector2(.1, 0)
	controle.lacet = 0.0
	reglages.aide_visee = true
	controle.viser_stick(Vector2.ZERO, .01)
	verifier(is_zero_approx(controle.lacet), "Stick relâché, aucun suivi")
	controle.viser_stick(Vector2.RIGHT, .01)
	verifier(is_equal_approx(controle.lacet, -.024 * .72 + .0018), "Friction et suivi plafonné")
	controle.lacet = 0.0
	controle.viser_pixels(Vector2.RIGHT * 10)
	verifier(is_equal_approx(controle.lacet, -.025), "Souris sans friction")
	reglages.aide_visee = false
	controle.lacet = 0.0
	controle.viser_stick(Vector2.RIGHT, .01)
	verifier(is_equal_approx(controle.lacet, -.024), "Stick sans aide")
	monde.queue_free()
	await get_tree().process_frame
	print("Essai fluidité Vénérarbre : %d échec(s)" % echecs)
	get_tree().quit(0 if echecs == 0 else 1)
