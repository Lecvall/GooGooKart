## Scénographie facultative. Chaque action emprunte le même RPC qu'en jeu.
extends Node

var scenario: String
var capture: String
var declenche := false
var tentative_recharge := false
var ages := 0.0
var conduite_verifiee := false
var images := {}
var mine_lointaine := false
var mine_proche := false
var tentative_objet := false
var equipe := false
@onready var partie := get_parent()
@onready var pouvoirs := $"../Pouvoirs"
@onready var combat := $"../Combat"

static func depart(cas: String, place: int) -> Transform3D:
	var p := Vector3(0,.08,12)
	if cas in ["vinaigre", "aleatoire_vinaigre"]:
		# Couloir sud de l'arène d'essai : le sbire atteint C une fois,
		# puis expire avant d'y revenir depuis le mur est.
		p = Vector3(0, .08, 39)
		if place == 1:
			p.z -= 4
		elif place == 2:
			p.x = 60
		return Transform3D(Basis.IDENTITY, p)
	if cas in ["dj_alpinus", "aleatoire_dj"]:
		p.x += [0.0, 5.0, 17.0][place] if place < 3 else 17.0 + place
		return Transform3D(Basis.IDENTITY, p)
	if place > 0:
		match cas:
			"flaque": p.z += 3
			"missile_arriere": p.z += 5
			"mine": p.z += 13
			"bras": p.x += 5
			"drone":
				p.x += 6
				p.z += (place - 1) * 1.8
			_: p.z -= 4
	var rotation := Basis(Vector3.UP, PI) if cas == "bouclier" and place == 1 else Basis.IDENTITY
	return Transform3D(rotation, p)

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
	var pseudo: String = k.get_node("Pseudo").text
	if scenario in ["vinaigre", "aleatoire_vinaigre"] and pseudo == "C" and not tentative_objet and ages > .2:
		tentative_objet = true
		combat.demander_tir(k)
	if pseudo == "B" and scenario in ["dj_alpinus", "aleatoire_dj"]:
		if pouvoirs.actif(id, "brouille") and not tentative_objet and not combat.etats.get(id, {}).get("arme", "").is_empty():
			tentative_objet = true
			Input.action_press("p1_objet")
			# Vérifie aussi le refus serveur si un client contourne le filtre local.
			combat.tirer.rpc_id(1, k.position, -k.global_basis.z)
			print("Touche objet testée pendant le brouillage")
		elif Input.is_action_pressed("p1_objet"):
			Input.action_release("p1_objet")
	if k.get_node("Pseudo").text == "B" and not conduite_verifiee:
		verifier_conduite(k)
	if not declenche and ages >= .7 and k.get_node("Pseudo").text == "A":
		declenche = true
		if scenario in ["knacki","boost","mine","bouclier","popups"]:
			partie.get_node("Combat").demander_tir(k)
		else:
			if scenario == "missile_arriere":
				Input.action_press("p1_freiner")
			Input.action_press("googoo_time")
	elif Input.is_action_pressed("googoo_time"):
		Input.action_release("googoo_time")
	if declenche and not tentative_recharge and ages >= 1.4 and scenario.begins_with("aleatoire"):
		tentative_recharge = true
		pouvoirs.activer.rpc_id(1, false)
	if k.get_node("Pseudo").text == "B" and scenario == "bouclier" and ages >= 1.9 and not declenche:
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
	if not capture.is_empty():
		for e: Dictionary in pouvoirs.effets.values():
			if scenario == "vinaigre" and e.type != "sbire":
				continue
			if scenario == "dj_alpinus" and e.type != "brouille":
				continue
			if e.type == "commandes_folles" or (e.visuel and not e.visuel.visible):
				continue
			if images.has(e.type) or e.age < (.9 if e.type == "popups" else .22):
				continue
			if e.type in ["popups","ordres_remy","ecran_pixelise","brouille"] and e.cible != id:
				continue
			images[e.type] = true
			photographier(e)

func equiper_kart() -> void:
	if equipe:
		return
	for k: Kart in partie.get_node("Karts").get_children():
		var id := int(str(k.name))
		var pseudo: String = k.get_node("Pseudo").text
		if pseudo == "A" and scenario in ["knacki", "boost", "mine", "bouclier", "popups"]:
			equipe = combat.donner_arme(id)
		elif pseudo == "C" and scenario in ["vinaigre", "aleatoire_vinaigre"]:
			equipe = combat.donner_arme(id)
		elif pseudo == "B" and (scenario == "dj_alpinus" or (scenario == "aleatoire_dj" and pouvoirs.actif(id, "brouille"))):
			equipe = combat.donner_arme(id)


func photographier(e: Dictionary) -> void:
	var type: String = e.type
	if type == "sbire":
		type = "vinaigre"
	elif type == "brouille":
		type = "dj_alpinus"
	var camera: Camera3D
	if e.visuel and type in ["mine","flaque","drone","bras","boost","carbo","bouclier","vinaigre","dj_alpinus"]:
		var centre: Vector3 = e.visuel.position + Vector3.UP * .5
		var recul := Vector3(3.5, 2.4, 4)
		match type:
			"bras": recul = Vector3(3, 4, 10)
			"vinaigre":
				centre = Vector3(0, .4, 39)
				recul = Vector3(8, 10, 9)
			"dj_alpinus":
				centre = Vector3(2.5, .4, 12)
				recul = Vector3(4, 7, 9)
		camera = Camera3D.new()
		add_child(camera)
		camera.global_position = centre + recul
		camera.look_at(centre)
		camera.current = true
	await RenderingServer.frame_post_draw
	var fichier := capture.path_join(type + ".png")
	if get_viewport().get_texture().get_image().save_png(fichier) == OK:
		print("Capture ", type)
	if camera:
		camera.queue_free()

func verifier_conduite(k: Kart) -> void:
	match scenario:
		"flaque":
			Input.action_press("p1_droite")
			conduite_verifiee = k.inverse and k.commandes.direction < -.9
		"bras","carbo":
			Input.action_press("p1_droite")
			conduite_verifiee = k.paralyse and is_zero_approx(k.commandes.direction)
		"missile","missile_arriere":
			if k.ordre >= 0 and k.dernier_ordre == k.ordre:
				match k.ordre:
					0: conduite_verifiee = k.commandes.direction == -1
					1: conduite_verifiee = k.commandes.frein == 1
					2: conduite_verifiee = k.commandes.derapage_appui or k.velocity.y > 0
					3: conduite_verifiee = k.commandes.gaz == 1 and k.commandes.direction == 0
	if conduite_verifiee:
		print("Conduite imposée chez B")
