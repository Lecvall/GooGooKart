extends SceneTree

const Piste := preload("res://modes/course/piste.gd")
const Course := preload("res://modes/course/course.gd")

class CombatEssai extends Node:
	var retour := Transform3D.IDENTITY

	@rpc("authority", "call_local", "reliable")
	func teleporter(_id: int, point: Transform3D) -> void:
		retour = point

class PartieEssai extends Node3D:
	var journal := false
	var places := {1: 0}
	var phase := "en_cours"

class VenerarbreEssai extends Node:
	func est_actif(_id: int) -> bool:
		return false

var erreurs := 0

func _initialize() -> void:
	essayer.call_deferred()

func verifier(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		erreurs += 1

func boucle_inversee() -> Piste:
	var piste := Piste.new()
	piste.gravite_piste = true
	piste.espacement = 36.0
	piste.position = Vector3(15, -45, 10)
	piste.rotation.y = 0.4
	piste.curve = Curve3D.new()
	for i in 4:
		var rayon := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 4.0)
		var tangente := Vector3.UP.cross(rayon) * 26.0 * 0.5522848
		piste.curve.add_point(rayon * 26.0, -tangente, tangente)
		piste.curve.set_point_tilt(i, PI)
	piste.curve.closed = true
	return piste

func essayer() -> void:
	var partie := PartieEssai.new()
	var combat := CombatEssai.new()
	combat.name = "Combat"
	partie.add_child(combat)
	var venerarbre := VenerarbreEssai.new()
	venerarbre.name = "Venerarbre"
	partie.add_child(venerarbre)
	var karts := Node3D.new()
	karts.name = "Karts"
	partie.add_child(karts)
	var kart := Kart.new()
	kart.name = "1"
	kart.set_physics_process(false)
	var pseudo := Label3D.new()
	pseudo.name = "Pseudo"
	kart.add_child(pseudo)
	karts.add_child(kart)
	var piste := boucle_inversee()
	partie.add_child(piste)
	var course := Course.new()
	course.piste = piste
	course.partie = partie
	course.tours = 1
	partie.add_child(course)
	root.add_child(partie)
	course.inscrire(1)
	var e: Dictionary = course.pilotes[1]
	var longueur := piste.curve.get_baked_length()
	var depart := piste.repere(0)
	verifier(piste._get_configuration_warnings().is_empty(), "La boucle synthétique doit être valide.")
	verifier(depart.basis.y.dot(Vector3.DOWN) > 0.99, "La normale roulée doit pointer vers le bas.")
	verifier(piste.repere(-0.02).basis.z.dot(piste.repere(0.02).basis.z) > 0.999, "La tangente doit rester continue au raccord.")
	for point in get_nodes_in_group("points_cubes") + piste.grille:
		verifier(point.global_basis.y.dot(Vector3.DOWN) > 0.99, "Les cubes et les départs doivent suivre le plafond.")
	verifier(combat.retour.is_equal_approx(piste.grille[0].global_transform), "Le départ doit conserver son orientation.")

	# Franchir l'arrivée en ligne droite ne valide pas les portes manquantes.
	for d in [-2.0, -1.0, 0.0, 1.0]:
		mesurer(course, e, d)
	verifier(e.porte == 0 and e.temps == 0, "L'arrivée seule ne doit pas compter.")

	var premier := piste.distances[1]
	var d := 2.0
	while d < premier - 0.1:
		mesurer(course, e, d)
		d += 1.0
	for retour in [premier - 1.0, premier - 2.0, premier - 3.0, premier - 4.0]:
		mesurer(course, e, retour)
	verifier(e.inverse and e.porte == 0, "Le recul au plafond doit signaler le contresens.")
	# Présenter le même checkpoint dans le mauvais sens.
	var porte := piste.portes[1]
	e.precedent = porte.to_global(Vector3(0, 0.2, -1))
	e.abscisse = premier + 1.0
	course.mesurer(e, porte.to_global(Vector3(0, 0.2, 1)), 100)
	verifier(e.porte == 0, "Un checkpoint franchi à rebours doit être refusé.")
	mesurer(course, e, premier + 1.0)
	verifier(e.porte == 1, "Le checkpoint inversé doit valider un passage dans le bon sens.")
	var retour_attendu := porte.global_transform.translated_local(Vector3(0, 0.2, -1))
	verifier(kart._point_retour.is_equal_approx(retour_attendu), "Le kart local doit recevoir le point de retour inversé.")
	kart.global_transform = retour_attendu
	verifier(course.dans_le_sens(kart), "La direction de la plaque doit accepter un kart orienté au plafond.")
	kart.rotate_object_local(Vector3.UP, PI)
	verifier(not course.dans_le_sens(kart), "La plaque doit refuser le contresens au plafond.")

	# Au plafond, passer derrière la chaussée revient à monter dans le repère monde.
	course.mesurer(e, porte.to_global(Vector3(0, -6.0, -1)), 100)
	verifier(combat.retour.is_equal_approx(retour_attendu), "Le serveur doit replacer sous la chaussée, à la dernière porte.")
	verifier(e.precedent.is_equal_approx(retour_attendu.origin) and not e.inverse, "Le replacement doit réinitialiser la progression locale.")
	d = premier + 2.0
	while d < longueur:
		mesurer(course, e, d)
		d += 1.0
	mesurer(course, e, longueur + 1.0)
	verifier(e.porte == 0 and e.temps > 0 and e.meilleur > 0, "Toutes les portes et l'arrivée doivent valider le tour.")
	essayer_croisement(course, e)
	if erreurs == 0:
		print("OK : repères inversés, ordre et sens des checkpoints, tour, turbo, replacement et croisement.")
	quit(1 if erreurs else 0)

func mesurer(course: Course, e: Dictionary, distance: float) -> void:
	var piste: Piste = course.piste
	course.mesurer(e, piste.to_global(piste.repere(distance) * Vector3(0, 0.2, 0)), 100)

func essayer_croisement(course: Course, e: Dictionary) -> void:
	var piste := Piste.new()
	piste.gravite_piste = true
	piste.curve = Curve3D.new()
	for point in [Vector3(-20, 0, 0), Vector3(20, 0, 0), Vector3(-12, 2, -20), Vector3(12, 2, 20)]:
		piste.curve.add_point(point)
	piste.curve.closed = true
	root.add_child(piste)
	var pos := Vector3(0, 1.2, 0)
	var d := piste.curve.get_closest_offset(pos)
	verifier(d > 60.0, "La projection globale doit préférer le niveau supérieur de cet essai.")
	var d_local := piste.abscisse_locale(pos, 19.0, 5.0)
	verifier(absf(d_local - 20.0) < 0.01, "Un kart suivi sur le niveau inférieur doit rester sur sa branche.")
	course.piste = piste
	var porte := piste.portes[1]
	porte.transform = piste.repere(d)
	piste.distances[1] = d
	var avant := Vector3(-1, 0.2, 0)
	var apres := Vector3(1, 0.2, 0)
	verifier(porte.to_local(avant).z > 0.0 and porte.to_local(apres).z < 0.0, "Le kart doit couper le plan de la porte supérieure.")
	e.porte = 0
	e.precedent = avant
	e.abscisse = 19.0
	course.mesurer(e, apres, 100)
	verifier(e.porte == 0 and absf(e.abscisse - 21.0) < 0.01, "Ce passage ne doit pas valider une porte appartenant à l'autre branche.")
