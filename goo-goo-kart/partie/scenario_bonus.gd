## Scénographie facultative. Chaque action emprunte le même RPC qu'en jeu.
extends Node

const OBJETS_A := ["knacki", "boost", "mine", "bouclier", "popups", "conduite", "fraises", "fraises_zone", "pommes", "crane", "lawin", "caca", "drone"]
var scenario: String
var capture: String
var declenche := false
var tentative_recharge := false
var ages := 0.0
var conduite_verifiee := false
var images := {}
var mine_lointaine := false
var mine_proche := false
var photo_en_cours := false
var objets_conduite: Array[Node3D] = []
var pic_dessin := 0
var camera_photo: Camera3D
var cible_photo: Node3D
var recul_photo := Vector3.ZERO
var tentative_objet := false
var equipe := false
var sommeil := 0.0
var marqueurs_caca_verifies := false
var tirs_aeriens := 0
var attaque_invalide := false
@onready var partie := get_parent()
@onready var pouvoirs := $"../Pouvoirs"
@onready var combat := $"../Combat"

static func depart(cas: String, place: int) -> Transform3D:
	var p := Vector3(0,.08,12)
	if cas in ["vinaigre", "aleatoire_vinaigre"]:
		# C est proche du mur : le retour du sbire touche pendant
		# le délai de protection entre deux contacts.
		p = Vector3(0, .08, 29)
		if place == 1:
			p.z -= 4
		elif place == 2:
			p.x = 44.5
		return Transform3D(Basis.IDENTITY, p)
	if cas in ["dj_alpinus", "aleatoire_dj"]:
		p.x += [0.0, 15.0, 21.0][place] if place < 3 else 21.0 + place
		return Transform3D(Basis.IDENTITY, p)
	if cas.begins_with("margeniol"):
		if place > 0:
			p.x = 10 + (place - 1) * 2
		return Transform3D(Basis.IDENTITY, p)
	if place > 0:
		match cas:
			"knacki", "fraises": p.z -= 20
			"caca": p += Vector3(1.2, 0, -12)
			"fraises_zone":
				# C est hors de la trajectoire du pot, mais dans l'éclaboussure.
				p.z -= 20
				p.x += (place - 1) * 2.8
			"flaque": p.z -= 5
			"missile": p.z -= 12
			"missile_arriere": p.z += 5
			"mine": p.z += 13
			"popups": p += Vector3(3.2, 0, -4)
			"bras": p.x += 5
			"drone":
				p.x += 6
				p.z += (place - 1) * 1.8
			_: p.z -= 4
	var rotation := Basis(Vector3.UP, PI) if cas == "bouclier" and place == 1 else Basis.IDENTITY
	return Transform3D(rotation, p)

func simuler_googoo_time() -> void:
	for presse in [true, false]:
		if scenario == "manette":
			var bouton := InputEventJoypadButton.new()
			bouton.device = 2
			bouton.button_index = JOY_BUTTON_Y
			bouton.pressed = presse
			Input.parse_input_event(bouton)
		else:
			var touche := InputEventKey.new()
			touche.physical_keycode = KEY_F
			touche.pressed = presse
			Input.parse_input_event(touche)

func _physics_process(delta: float) -> void:
	if partie.phase != "en_cours":
		return
	if partie.serveur:
		equiper_kart()
		return
	var id := multiplayer.get_unique_id()
	var k: Kart = pouvoirs.kart(id)
	if not k:
		return
	ages += delta
	if scenario.begins_with("margeniol"):
		essayer_frappe(k)
	var pseudo: String = k.get_node("Pseudo").text
	if scenario == "caca" and not marqueurs_caca_verifies and DisplayServer.get_name() != "headless":
		var boules: Array = pouvoirs.effets.values().filter(func(e): return e.type == "caca")
		if boules.size() == 3:
			var marques := 0
			for e: Dictionary in boules:
				var marqueur := is_instance_valid(e.visuel.marqueur_caca)
				if marqueur:
					marques += 1
				if marqueur != (e.source == id):
					push_error("Le marqueur du mortier doit rester privé au lanceur.")
			print("Marqueurs caca privés : ", marques)
			marqueurs_caca_verifies = true
	if scenario in ["vinaigre", "aleatoire_vinaigre"] and pseudo == "C" and not tentative_objet and ages > .2:
		tentative_objet = true
		combat.demander_tir(k)
	if pseudo == "B" and scenario in ["dj_alpinus", "aleatoire_dj"]:
		if pouvoirs.actif(id, "brouille") and not tentative_objet and not combat.etats.get(id, {}).get("arme", "").is_empty():
			tentative_objet = true
			Input.action_press("p1_objet")
			# Vérifie aussi le refus serveur si un client contourne le filtre local.
			combat.tirer.rpc_id(1, -k.global_basis.z)
			print("Touche objet testée pendant le brouillage")
		elif Input.is_action_pressed("p1_objet"):
			Input.action_release("p1_objet")
	if k.get_node("Pseudo").text == "B" and not conduite_verifiee:
		verifier_conduite(k)
	if scenario == "lawin" and pseudo == "B" and pouvoirs.actif(id, "brulure"):
		Input.action_press("p1_accelerer")
	if scenario == "pommes" and pseudo == "B" and k.evanoui:
		sommeil += delta
		if sommeil > 1.8:
			# Marteler : un appui, puis un relâchement.
			if Input.is_action_pressed("p1_deraper"):
				Input.action_release("p1_deraper")
			else:
				Input.action_press("p1_deraper")
	if not declenche and ages >= .7 and k.get_node("Pseudo").text == "A":
		declenche = true
		if scenario in OBJETS_A:
			if scenario == "caca":
				Input.action_press("p1_objet")
			else:
				partie.get_node("Combat").demander_tir(k)
		else:
			if scenario == "missile_arriere":
				Input.action_press("p1_viser_arriere")
			if "--manette-externe" not in OS.get_cmdline_user_args():
				simuler_googoo_time()
	if scenario == "caca" and pseudo == "A" and ages >= 1.4:
		Input.action_release("p1_objet")
	if declenche and not tentative_recharge and ages >= 1.4 and scenario.begins_with("aleatoire"):
		tentative_recharge = true
		pouvoirs.activer.rpc_id(1, false)
	if k.get_node("Pseudo").text == "B" and scenario == "bouclier" and ages >= 2.6 and not declenche:
		declenche = true
		pouvoirs.activer.rpc_id(1, false)
	if k.get_node("Pseudo").text == "B" and scenario == "mine" and ages >= 2.4:
		Input.action_press("p1_accelerer")
	if scenario == "mine" and k.get_node("Pseudo").text == "B":
		for e: Dictionary in pouvoirs.effets.values():
			if e.type != "mine" or e.age < .05:
				continue
			if not e.visuel.visible and not mine_lointaine:
				mine_lointaine = true
				print("Mine masquée au loin")
			if e.visuel.visible and not mine_proche:
				mine_proche = true
				print("Mine visible de près")
	if scenario == "conduite" and "--mesure-effets" in OS.get_cmdline_user_args():
		mesurer_conduite(k)
	if not capture.is_empty() and not photo_en_cours:
		var combat := partie.get_node("Combat")
		if scenario == "knacki":
			for roquette: Dictionary in combat.roquettes.values():
				if not images.has("knacki") and roquette.age >= .07:
					images.knacki = true
					photographier({"type":"knacki", "visuel":roquette.visuel})
					return
			for visuel: Node in combat.get_children():
				# L'ancienne explosion était une sphère directement sous Combat.
				var ancienne := visuel is MeshInstance3D and (visuel as MeshInstance3D).mesh is SphereMesh
				if not images.has("explosion") and (visuel.get_meta("effet_visuel", "") == "explosion" or ancienne):
					images.explosion = true
					photographier({"type":"explosion", "visuel":visuel})
					return
		if scenario == "aleatoire" and tentative_recharge and not images.has("aleatoire"):
			images.aleatoire = true
			photographier({"type":"aleatoire", "visuel":null})
			return
		if scenario == "margeniol" and not images.has("bulles"):
			for v: Node in pouvoirs.get_children():
				if v.get_meta("effet_visuel", "") == "bulles":
					images.bulles = true
					photographier({"type":"bulles", "visuel":v})
					return
		for e: Dictionary in pouvoirs.effets.values():
			if scenario == "vinaigre" and e.type != "sbire":
				continue
			if scenario == "dj_alpinus" and e.type not in ["onde", "brouille"]:
				continue
			if e.visuel and not e.visuel.visible:
				continue
			var age_photo: float = {"popups":1.3, "drone":2.1, "missile":.045, "bouclier":.03, "ordres_remy":.14, "pot_fraises":.12, "pot_pommes":.06, "evanoui":1.2, "lawin":.9, "brulure":1.0, "frappe":.35, "bouteille":.4}.get(e.type, .22)
			if images.has(e.type) or e.age < age_photo:
				continue
			if e.type in ["popups","ordres_remy","ecran_pixelise","brouille","evanoui"] and e.cible != id:
				continue
			images[e.type] = true
			photographier(e)
			return

func equiper_kart() -> void:
	if scenario == "venerarbre":
		# Banc navigateur : la vue à pied reste active pendant toutes les mesures.
		var arbre := partie.get_node("Venerarbre")
		for id: int in arbre.actifs:
			arbre.actifs[id].restant = maxf(arbre.actifs[id].restant, 5.0)
	if equipe:
		return
	if scenario == "venerarbre":
		var arbre := partie.get_node("Venerarbre")
		for joueur: Kart in partie.get_node("Karts").get_children():
			var id := int(str(joueur.name))
			if id <= 0:
				continue
			if arbre.possede(id):
				combat.teleporter.rpc(id, Transform3D(Basis.IDENTITY, Vector3(0, .08, 12)))
				equipe = true
				print("Vénérarbre prêt pour le contrôle navigateur")
			elif arbre.arbre_visible:
				combat.teleporter.rpc(id, Transform3D(Basis.IDENTITY, arbre.position_arbre))
			return
		return
	for k: Kart in partie.get_node("Karts").get_children():
		var id := int(str(k.name))
		var pseudo: String = k.get_node("Pseudo").text
		if pseudo == "A" and scenario in OBJETS_A:
			equipe = combat.donner_arme(id)
		elif pseudo == "C" and scenario in ["vinaigre", "aleatoire_vinaigre"]:
			equipe = combat.donner_arme(id)
		elif pseudo == "B" and (scenario == "dj_alpinus" or (scenario == "aleatoire_dj" and pouvoirs.actif(id, "brouille"))):
			equipe = combat.donner_arme(id)


func photographier(e: Dictionary) -> void:
	photo_en_cours = true
	var type: String = e.type
	if type == "sbire":
		type = "vinaigre"
	elif type == "brouille":
		type = "dj_alpinus"
	elif type == "onde":
		type = "dj_onde"
	if type == "frappe":
		type = "vue_aerienne"
	var camera: Camera3D
	var ancienne_camera := get_viewport().get_camera_3d()
	if e.visuel and type not in ["ordres_remy","paralyse","evanoui"]:
		camera = Camera3D.new()
		add_child(camera)
		var recul := Vector3(3,4,10) if type in ["bras","explosion","elastique"] else Vector3(3.5,2.4,4)
		if type == "dj_onde":
			recul = Vector3(3.5,5.2,9)
		var args := OS.get_cmdline_user_args()
		var option := args.find("--distance-photo")
		if option >= 0 and option + 1 < args.size():
			recul = recul.normalized() * args[option + 1].to_float()
		camera_photo = camera
		cible_photo = e.visuel
		recul_photo = recul
		cadrer_photo()
		camera.current = true
	if type in ["explosion", "bulles"]:
		await get_tree().create_timer(.20).timeout
	await RenderingServer.frame_post_draw
	var fichier := capture.path_join(type + ".png")
	if get_viewport().get_texture().get_image().save_png(fichier) == OK:
		print("Capture ", type)
	if camera:
		if is_instance_valid(ancienne_camera):
			ancienne_camera.make_current()
		camera.queue_free()
		camera_photo = null
		cible_photo = null
	photo_en_cours = false

func _process(_delta: float) -> void:
	if camera_photo and is_instance_valid(cible_photo):
		cadrer_photo()

func cadrer_photo() -> void:
	var centre := cible_photo.global_position + Vector3.UP * .5
	camera_photo.global_position = centre + recul_photo
	camera_photo.look_at(centre)

func mesurer_conduite(k: Kart) -> void:
	if ages >= .72 and ages < 2.0 and objets_conduite.is_empty():
		for type in ["bouclier", "bras"]:
			var visuel: Node3D = pouvoirs.formes.lancer(k, type, Vector3.ZERO, {"duree": 2.0})
			if visuel:
				objets_conduite.append(visuel)
				if visuel.has_method("actualiser"):
					visuel.call("actualiser", {"longueur": 5.0})
	if objets_conduite.size() != 2 or not pouvoirs.actif(multiplayer.get_unique_id(), "boost"):
		return
	var dessin := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if dessin > pic_dessin:
		pic_dessin = dessin
		print("Dessin conduite ", pic_dessin)

func verifier_conduite(k: Kart) -> void:
	match scenario:
		"flaque":
			Input.action_press("p1_droite")
			conduite_verifiee = k.inverse and k.commandes.direction < -.9
		"bras","carbo":
			Input.action_press("p1_droite")
			conduite_verifiee = k.paralyse and is_zero_approx(k.commandes.direction)
		"missile","missile_arriere":
			match k.ordre:
				Kart.OrdreRemy.GAUCHE: conduite_verifiee = k.commandes.direction == -1
				Kart.OrdreRemy.DROITE: conduite_verifiee = k.commandes.direction == 1
				Kart.OrdreRemy.FREIN: conduite_verifiee = k.commandes.frein == 1
				Kart.OrdreRemy.TOUT_DROIT: conduite_verifiee = k.commandes.gaz == 1 and k.commandes.direction == 0
		"pommes":
			Input.action_press("p1_droite")
			conduite_verifiee = k.evanoui and k.commandes.gaz == 1 and is_zero_approx(k.commandes.direction)
		"fraises":
			# B recule vers A, malgré l'accélérateur.
			if k.traction != Vector3.ZERO:
				Input.action_press("p1_accelerer")
				conduite_verifiee = k.commandes.gaz > 0 and k.velocity.z > 10
	if conduite_verifiee:
		print("Conduite imposée chez B")

## Exerce les RPC publics, y compris les refus avant activation et entre deux tirs.
func essayer_frappe(k: Kart) -> void:
	var id := int(str(k.name))
	if k.get_node("Pseudo").text == "B" and ages >= .9 and not attaque_invalide:
		attaque_invalide = true
		pouvoirs.frappe.demander(Vector3(10, 0, 12))
	if k.get_node("Pseudo").text != "A":
		return
	if scenario == "margeniol_delai":
		return
	if pouvoirs.actif(id, "frappe") and ages >= 1.5 + tirs_aeriens * .65 and tirs_aeriens < 3:
		var frappe: Node = pouvoirs.frappe
		if is_instance_valid(frappe.camera):
			# Les captures passent par les vraies entrées : souris, manette et tactile.
			# Éviter la frontière d'arrondi exacte des 17,5 dégâts à deux mètres.
			var point: Vector2 = frappe.camera.unproject_position(Vector3(10.01, 0, 12))
			frappe.curseur = point
			var evenement: InputEvent
			match tirs_aeriens:
				0:
					var clic := InputEventMouseButton.new()
					clic.button_index = MOUSE_BUTTON_LEFT
					clic.position = point
					clic.pressed = true
					evenement = clic
				1:
					var bouton := InputEventJoypadButton.new()
					bouton.button_index = JOY_BUTTON_LEFT_SHOULDER
					bouton.pressed = true
					evenement = bouton
				2:
					var tap := InputEventScreenTouch.new()
					tap.position = point
					tap.pressed = true
					evenement = tap
			# Le point projeté est déjà dans le viewport, après le redimensionnement.
			get_viewport().push_input(evenement, true)
		else:
			frappe.demander(Vector3(10, 0, 12))
		# Ces requêtes supplémentaires ne doivent créer aucun missile.
		if not is_instance_valid(frappe.camera):
			frappe.demander(Vector3(10, 0, 12))
		pouvoirs.frappe.demander(Vector3(10000, 0, 12))
		tirs_aeriens += 1
		if tirs_aeriens == 1:
			print("Kart immobilisé : ", k.frappe_immobile)
	if tirs_aeriens == 3 and not pouvoirs.actif(id, "frappe") and not conduite_verifiee:
		conduite_verifiee = true
		print("Retour à la conduite : ", not k.frappe_immobile)
