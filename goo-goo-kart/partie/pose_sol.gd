extends RefCounted
## Repère des plaques et contrôle de leur empreinte, sur la couche du décor seulement.

static func orientation(normale: Vector3) -> Basis:
	var z := Vector3.BACK.slide(normale).normalized()
	if z.is_zero_approx():
		z = Vector3.RIGHT.slide(normale).normalized()
	return Basis(normale.cross(z).normalized(), normale, z)

static func sonder(espace: PhysicsDirectSpaceState3D, point: Vector3, haut := 1.0, bas := 2.0, axe := Vector3.UP) -> Dictionary:
	var rayon := PhysicsRayQueryParameters3D.create(point + axe * haut, point - axe * bas, 1)
	rayon.hit_from_inside = true
	var contact := espace.intersect_ray(rayon)
	if contact.is_empty() or contact.normal.dot(axe) < .57:
		return {}
	return contact

static func empreinte(espace: PhysicsDirectSpaceState3D, contact: Dictionary, rayon: float, axe := Vector3.UP) -> bool:
	var repere := orientation(contact.normal)
	# Une plaque plane ne doit ni enjamber une arête, ni traverser un mur.
	for i in 12:
		var angle := TAU * i / 12
		var point: Vector3 = contact.position + (repere.x * cos(angle) + repere.z * sin(angle)) * rayon
		var bord := sonder(espace, point, .35, .35, axe)
		if bord.is_empty() or absf((bord.position - point).dot(contact.normal)) > .10 or bord.normal.dot(contact.normal) < .96:
			return false
	return true

static func plaque(espace: PhysicsDirectSpaceState3D, point: Vector3, rayon: float, reduire := false, marge_modele := 1.0, axe := Vector3.UP) -> Dictionary:
	var contact := sonder(espace, point, 2, 2, axe)
	if contact.is_empty():
		return {}
	for facteur in ([1.0, .75, .5, .25] if reduire else [1.0]):
		var taille: float = rayon * facteur
		if not empreinte(espace, contact, taille * marge_modele, axe):
			continue
		var repere := orientation(contact.normal)
		var volume := BoxShape3D.new()
		volume.size = Vector3(taille * marge_modele * 2, 1.0 if not reduire else .18, taille * marge_modele * 2)
		var requete := PhysicsShapeQueryParameters3D.new()
		requete.shape = volume
		requete.collision_mask = 1
		requete.transform = Transform3D(repere, contact.position + contact.normal * (volume.size.y / 2 + .03))
		if not espace.intersect_shape(requete, 1).is_empty():
			continue
		return {"position": contact.position + contact.normal * .025, "normale": contact.normal, "rayon": taille}
	return {}
