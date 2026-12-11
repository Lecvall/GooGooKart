## Volume continu des projectiles, évalué uniquement par le serveur.
extends RefCounted

static func impact(espace: PhysicsDirectSpaceState3D, depart: Vector3, fin: Vector3,
		rayon: float, exclusions: Array[RID] = [], masque := 3) -> Dictionary:
	var sphere := SphereShape3D.new()
	sphere.radius = rayon
	var requete := PhysicsShapeQueryParameters3D.new()
	requete.shape = sphere
	requete.transform.origin = depart
	requete.collision_mask = masque
	requete.exclude = exclusions
	# cast_motion ignore les corps déjà dans le volume au départ.
	if not espace.intersect_shape(requete, 1).is_empty():
		return {"position": depart, "fraction": 0.0}
	requete.motion = fin - depart
	var fractions := espace.cast_motion(requete)
	if fractions[0] >= 1.0:
		return {}
	return {"position": depart.lerp(fin, fractions[0]), "fraction": fractions[0]}

## Mouvement relatif : une cible qui traverse tout le trajet entre deux états
## réseau doit aussi être touchée. Un saut de plus de 8 m est une téléportation.
static func croise(depart: Vector3, fin: Vector3, avant: Vector3, apres: Vector3, rayon: float) -> bool:
	if avant.distance_to(apres) > 8.0:
		avant = apres
	return Geometry3D.get_closest_point_to_segment(Vector3.ZERO, depart - avant, fin - apres).length() <= rayon
