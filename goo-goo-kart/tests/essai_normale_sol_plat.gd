extends SceneTree
## Régression Jolt sur un vrai joint GooGoo, puis appui légitime sur Alpinus.
## godot --headless --audio-driver Dummy --fixed-fps 60 --path goo-goo-kart -s tests/essai_normale_sol_plat.gd
const Cylindree := preload("res://modes/course/cylindree.gd")
var erreurs := 0
class Contexte extends Node:
	var piste: Path3D

func _initialize() -> void:
	executer.call_deferred()

func verifier(condition: bool, texte: String) -> void:
	if not condition:
		erreurs += 1
		push_error(texte)

func creer(position: Vector3, cap_deg: float) -> Kart:
	var kart: Kart = load("res://karts/kart.tscn").instantiate()
	kart.stats = Cylindree.reglages(500)
	kart.commandes = KartInput.new()
	kart.add_child(kart.commandes)
	var cap := deg_to_rad(cap_deg)
	kart.transform = Transform3D(Basis.looking_at(Vector3(sin(cap), 0, cos(cap))), position)
	kart.set_physics_process(false)
	root.add_child(kart)
	for child in kart.get_children():
		child.process_mode = Node.PROCESS_MODE_DISABLED
	kart.au_sol = true
	return kart

func executer() -> void:
	verifier(Engine.physics_ticks_per_second == 60, "Le banc exige 60 pas physiques/s")
	verifier(ProjectSettings.get_setting("physics/3d/physics_engine") == "Jolt Physics", "Le banc exige Jolt")
	var piste: Node3D = load("res://modes/course/googoo/googoo.tscn").instantiate()
	root.add_child(piste)
	await physics_frame
	await physics_frame
	# État relevé juste avant le pas 34 du rejeu GooGoo, départ 450 m,
	# 500 cc, 26,25 m/s. Le corps est placé une seule fois avant la mesure.
	var kart := creer(Vector3(-63.1962471008301, 0.00719418562949, 12.5195121765137), -168.358687596999)
	await physics_frame
	var contact := KinematicCollision3D.new()
	verifier(kart.test_move(kart.global_transform, Vector3.DOWN * .05, contact), "Le joint GooGoo doit porter la capsule")
	verifier(contact.get_normal().y < .99, "Le témoin doit reproduire la normale oblique de séparation")
	var requete := PhysicsRayQueryParameters3D.create(kart.position + Vector3.UP * .5, kart.position - Vector3.UP * .3, 1, [kart.get_rid()])
	var rayon := kart.get_world_3d().direct_space_state.intersect_ray(requete)
	verifier(not rayon.is_empty() and (rayon.normal as Vector3).is_equal_approx(Vector3.UP), "Le joint mesuré est horizontal")
	kart._sonder_sol()
	verifier(kart.au_sol and kart.normale_sol.distance_to(Vector3.UP) < .0001, "Un joint plat ne doit pas incliner le plan de conduite")
	kart.velocity = Vector3(-5.29683494567871, 0, -25.7100391387939)
	kart.commandes.gaz = .75
	kart.commandes.direction = .365174782217698
	kart._physics_process(1.0 / 60)
	verifier(absf(kart.vitesse_approche.y) < .01, "Le joint plat ne doit pas injecter de vitesse verticale : %.6f m/s" % kart.vitesse_approche.y)
	print("NORMALE_PLAT ", JSON.stringify({"separation": str(contact.get_normal()), "vitesse_verticale": kart.vitesse_approche.y, "normale": str(kart.normale_sol)}))
	kart.free()
	piste.free()
	await physics_frame
	# Sur Alpinus, le volume porte réellement sur le triangle voisin du rayon.
	# Ce choix d'appui doit être conservé, y compris si leurs normales diffèrent.
	piste = load("res://modes/course/alpinus/alpinus.tscn").instantiate()
	root.add_child(piste)
	await physics_frame
	await physics_frame
	kart = creer(Vector3(179.70085144043, 29.0090522766113, -213.047241210938), 40.6760926338983)
	await physics_frame
	contact = KinematicCollision3D.new()
	verifier(kart.test_move(kart.global_transform, Vector3.DOWN * .05, contact), "Appui Alpinus absent")
	var attendu := contact.get_normal()
	verifier(attendu.y > .9 and attendu.y < .99, "Le témoin Alpinus doit être incliné")
	kart._sonder_sol()
	verifier(kart.au_sol and kart.normale_sol.distance_to(attendu) < .0001, "Conserver l'appui légitime de la capsule sur Alpinus")
	print("NORMALE_ALPINUS ", JSON.stringify({"attendu": str(attendu), "normale": str(kart.normale_sol)}))
	kart.free()
	piste.free()
	await physics_frame
	# Le rayon de confirmation peut voir la chaussée derrière le pied d'un
	# tremplin. Cette autre forme n'autorise pas à aplatir l'appui légitime.
	piste = load("res://modes/course/blocus_2/blocus_2.tscn").instantiate()
	root.add_child(piste)
	await physics_frame
	await physics_frame
	var contexte := Contexte.new()
	contexte.piste = piste as Path3D
	root.add_child(contexte)
	var rampes := preload("res://modes/course/aura/circuits.gd").new()
	rampes.course = contexte
	root.add_child(rampes)
	rampes.set_physics_process(false)
	rampes.installer()
	for rampe in rampes.rampes:
		rampe.set_physics_process(false)
	await physics_frame
	kart = creer(Vector3(-73.90565, .019858, -117.4029), -34.5082786816609)
	await physics_frame
	contact = KinematicCollision3D.new()
	verifier(kart.test_move(kart.global_transform, Vector3.DOWN * .05, contact), "Appui de tremplin absent")
	attendu = contact.get_normal()
	verifier(attendu.y > .9 and attendu.y < .999, "Le témoin doit porter sur le pied incliné du tremplin")
	kart._sonder_sol()
	verifier(kart.au_sol and kart.normale_sol.distance_to(attendu) < .0001, "Le sol derrière un tremplin ne doit pas remplacer son appui")
	print("NORMALE_TREMPLIN ", JSON.stringify({"attendu": str(attendu), "normale": str(kart.normale_sol)}))
	kart.free()
	# Même protection quand la capsule reprend la chaussée depuis la pelouse.
	# Le rayon central décrit encore le hors-piste, avec sa surface distincte.
	kart = creer(Vector3(8.26457, -.03535, 49.41381), 168.630425491847)
	await physics_frame
	contact = KinematicCollision3D.new()
	verifier(kart.test_move(kart.global_transform, Vector3.DOWN * .05, contact), "Appui de reprise hors piste absent")
	attendu = contact.get_normal()
	verifier(attendu.y > .85 and attendu.y < .99, "Le témoin doit porter sur le bord de chaussée")
	kart._sonder_sol()
	verifier(kart.au_sol and kart.normale_sol.distance_to(attendu) < .0001, "Conserver l'appui pendant la reprise depuis le hors-piste")
	print("NORMALE_BORD ", JSON.stringify({"attendu": str(attendu), "normale": str(kart.normale_sol)}))
	kart.free()
	rampes.free()
	contexte.free()
	piste.free()
	print("Normales de sol : %d erreur(s)" % erreurs)
	quit(int(erreurs > 0))
