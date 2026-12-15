extends Node3D
## Placement déterministe sur les portions droites, plates, avec réception dégagée.
signal pret
const Rampe := preload("res://modes/course/aura/rampe.gd")
var course: Node
var rampes: Array[Node3D] = []
var termine := false
var _attente := 2

func _physics_process(_delta: float) -> void:
	_attente -= 1
	if _attente > 0:
		return
	set_physics_process(false)
	installer()

func installer() -> void:
	# Attendre la création des collisions procédurales du circuit, sans réimporter les scènes.
	var piste: Path3D = course.piste
	var longueur := piste.curve.get_baked_length()
	var candidats: Array[Dictionary] = []
	for i in range(8, int(longueur) - 24, 4):
		var pose: Transform3D = piste.global_transform * piste.repere(i)
		if pose.basis.y.dot(Vector3.UP) < 0.995 or absf(pose.basis.z.y) > 0.035:
			continue
		var libre := true
		var score := 0.0
		for pas in [-8.0, 0.0, 8.0, 16.0, 24.0, 32.0]:
			var p: Transform3D = piste.global_transform * piste.repere(i + pas)
			var ecart := pose.affine_inverse() * p.origin
			if absf(ecart.x) > minf(2.8, piste.largeur/2 - 2.0) or absf(ecart.y) > 0.35 or p.basis.z.dot(pose.basis.z) < 0.94:
				libre = false
				break
			score += absf(ecart.x)
			for cote in [-1.6, 0.0, 1.6]:
				# Tester la tangente réellement suivie pendant le saut, pas seulement la courbe.
				var axe: Vector3 = pose * Vector3(cote, 0, -pas)
				var sol := sonder(axe + Vector3.UP*0.8, axe + Vector3.DOWN*0.8)
				if sol.is_empty() or sol.normal.y < 0.98 or absf(sol.position.y - p.origin.y) > 0.45:
					libre = false
					break
				if not sonder(axe + Vector3.UP*0.9, axe + Vector3.UP*5.5).is_empty():
					libre = false
					break
			if not libre:
				break
		if libre:
			candidats.append({"distance": float(i), "pose": pose, "score": score})
	candidats.sort_custom(func(a, b): return a.score < b.score if not is_equal_approx(a.score, b.score) else a.distance < b.distance)
	for candidat: Dictionary in candidats:
		var proche := false
		for rampe in rampes:
			if absf(wrapf(candidat.distance - rampe.distance, -longueur/2, longueur/2)) < 100.0:
				proche = true
		if proche:
			continue
		var rampe := Rampe.new()
		rampe.course = course
		rampe.distance = candidat.distance
		rampe.name = "RampeAura%d" % rampes.size()
		add_child(rampe)
		rampe.global_transform = candidat.pose
		rampes.append(rampe)
		if rampes.size() >= 4:
			break
	termine = true
	pret.emit()

func sonder(depart: Vector3, arrivee: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(depart, arrivee, 1))
