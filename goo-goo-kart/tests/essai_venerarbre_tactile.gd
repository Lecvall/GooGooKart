extends SceneTree

const Tactile := preload("res://ui/hud/commandes_tactiles.gd")
var erreurs := 0
var touches: Control

class GestionnaireEssai extends Node:
	var personnages := {}
	var activation := 0
	var actif := false
	var commande := []
	func est_actif(_id: int) -> bool: return actif
	func demander_activation() -> void: activation += 1
	func commander_local(marche: Vector2, lacet: float, tangage: float, tir: bool, vise: bool, course := false, saut := false) -> void:
		commande = [marche, lacet, tangage, tir, vise, course, saut]

func verifier(condition: bool, texte: String) -> void:
	if not condition:
		erreurs += 1
		push_error(texte)

func toucher(index: int, point: Vector2, appui := true) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = point * touches.echelle
	ev.pressed = appui
	root.push_input(ev, true)

func glisser(index: int, point: Vector2, relatif: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = point * touches.echelle
	ev.relative = relatif
	touches._input(ev)

func _initialize() -> void:
	call_deferred("essayer")

func essayer() -> void:
	for nom in ["p1_venerarbre", "p1_accelerer", "p1_freiner", "p1_gauche", "p1_droite"]:
		if not InputMap.has_action(nom): InputMap.add_action(nom)
	touches = Tactile.new()
	root.add_child(touches)
	touches.size = Vector2(1000, 600)
	touches._adapter()
	verifier(not touches.zones.has("p1_venerarbre"), "Pouvoir absent sans charge")
	touches.configurer_arbre(false, true)
	verifier(touches.zones.has("p1_venerarbre"), "Pouvoir présent avec charge")
	toucher(0, touches.zones.p1_venerarbre.get_center())
	verifier(Input.is_action_pressed("p1_venerarbre"), "Activation tactile envoyée")
	toucher(0, touches.zones.p1_venerarbre.get_center(), false)
	touches.configurer_arbre(true, false)
	verifier(not touches.zones.has("p1_objet"), "Objet suspendu à pied")
	toucher(1, touches.centre_joystick)
	glisser(1, touches.centre_joystick + Vector2(25, -25), Vector2(25, -25))
	verifier(touches.marche.length() > .5, "Marche tactile")
	toucher(2, Vector2(400, 180))
	glisser(2, Vector2(420, 190), Vector2(20, 10))
	verifier(touches.regard == Vector2(20, 10), "Regard tactile")
	toucher(3, touches.zones.tir.get_center())
	toucher(4, touches.zones.vise.get_center())
	verifier("tir" in touches.doigts.values() and "vise" in touches.doigts.values(), "Tir et visée simultanés")
	paused = true
	touches._process(.01)
	verifier(touches.doigts.is_empty() and touches.marche == Vector2.ZERO and touches.doigt_visee == -1, "Relâchement pause")
	paused = false
	toucher(3, touches.zones.tir.get_center())
	touches.afficher_fin(true)
	verifier(touches.doigts.is_empty() and touches.doigt_joystick == -1, "Relâchement fin")
	# Chargement dans le projet : les dépendances du HUD utilisent les autoloads.
	verifier(load("res://ui/hud.gd") != null, "Compilation HUD et dépendances")
	var gestionnaire := GestionnaireEssai.new()
	root.add_child(gestionnaire)
	var personnage := CharacterBody3D.new()
	gestionnaire.add_child(personnage)
	var silhouette := Node3D.new()
	silhouette.name = "Visuel"
	personnage.add_child(silhouette)
	gestionnaire.personnages[1] = personnage
	var controle = load("res://ui/venerarbre_controles.gd").new()
	controle.gestionnaire = gestionnaire
	controle.tactile = touches
	gestionnaire.add_child(controle)
	touches.afficher_fin(false)
	touches.configurer_arbre(false, true)
	toucher(0, touches.zones.p1_venerarbre.get_center())
	verifier(gestionnaire.activation == 1, "Toucher transmis par le viewport au gestionnaire")
	controle._process(.04)
	verifier(gestionnaire.activation == 1, "Pas de double activation tactile au traitement suivant")
	toucher(0, touches.zones.p1_venerarbre.get_center(), false)
	var activation := InputEventAction.new()
	activation.action = "p1_venerarbre"
	activation.pressed = true
	controle._input(activation)
	verifier(gestionnaire.activation == 2, "Activation déléguée au gestionnaire")
	controle._process(.04)
	verifier(gestionnaire.activation == 2, "Pas de double activation par événement")
	touches.afficher_fin(false)
	touches.configurer_arbre(true, false)
	gestionnaire.actif = true
	controle._process(.04)
	verifier(not silhouette.visible, "Silhouette locale masquée en FPS")
	toucher(1, touches.centre_joystick)
	glisser(1, touches.centre_joystick + Vector2(20, -25), Vector2(20, -25))
	toucher(3, touches.zones.tir.get_center())
	toucher(4, touches.zones.vise.get_center())
	toucher(5, touches.zones.course.get_center())
	toucher(6, touches.zones.saut.get_center())
	controle._process(.04)
	verifier(gestionnaire.commande.size() == 7 and gestionnaire.commande[0].length() > .5 and gestionnaire.commande[3] and gestionnaire.commande[4] and gestionnaire.commande[5] and gestionnaire.commande[6], "Commande FPS déléguée au gestionnaire")
	verifier(is_equal_approx(controle.age_tir, .1), "Cadence visuelle du tir alignée sur le serveur")
	paused = true
	controle._process(.04)
	verifier(gestionnaire.commande[0] == Vector2.ZERO and not gestionnaire.commande[3] and touches.doigts.is_empty(), "Pause FPS neutralisée")
	paused = false
	gestionnaire.actif = false
	controle._process(.04)
	verifier(controle.camera == null, "Caméra libérée à la sortie")
	verifier(silhouette.visible, "Silhouette locale restaurée à la sortie")
	verifier(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Souris visible à la sortie FPS")
	gestionnaire.queue_free()
	touches.queue_free()
	print("Essai Vénérarbre tactile : %d erreur(s)" % erreurs)
	quit(1 if erreurs else 0)
