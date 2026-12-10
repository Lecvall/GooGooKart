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
@onready var partie := get_parent()
@onready var pouvoirs := $"../Pouvoirs"

static func depart(cas: String, place: int) -> Transform3D:
	var p := Vector3(0,.08,12)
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
	if partie.phase != "en_cours" or partie.serveur:
		return
	var id := multiplayer.get_unique_id()
	var k: Kart = pouvoirs.kart(id)
	if not k:
		return
	ages += delta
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
	if declenche and not tentative_recharge and ages >= 1.4 and scenario == "aleatoire":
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
			if e.type == "commandes_folles" or (e.visuel and not e.visuel.visible):
				continue
			if images.has(e.type) or e.age < (.9 if e.type == "popups" else .22):
				continue
			if e.type in ["popups","ordres_remy","ecran_pixelise"] and e.cible != id:
				continue
			images[e.type] = true
			photographier(e)

func photographier(e: Dictionary) -> void:
	var type: String = e.type
	var camera: Camera3D
	if e.visuel and type in ["mine","flaque","drone","bras","boost","carbo","bouclier"]:
		var centre: Vector3 = e.visuel.position + Vector3.UP * .5
		camera = Camera3D.new()
		add_child(camera)
		camera.global_position = centre + (Vector3(3,4,10) if type == "bras" else Vector3(3.5,2.4,4))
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
