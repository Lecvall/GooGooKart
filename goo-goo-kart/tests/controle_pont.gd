extends RefCounted
## Test géométrique indépendant des commandes et sans limite de hauteur.
static func franchissements(variante: Node3D, precedent: Vector3, position: Vector3) -> int:
	var nombre := 0
	for barrage: Node3D in [variante.jardin.grille, variante.jardin.barrage, variante.jardin.barrage_sortie]:
		var a := barrage.to_local(precedent)
		var b := barrage.to_local(position)
		if barrage.collision_layer == 1 and a.z > 0 and b.z <= 0:
			var croisement := a.lerp(b, a.z / (a.z - b.z))
			var largeur: float = variante.jardin.LARGEUR if barrage == variante.jardin.grille else variante.DEMI_PONT
			if absf(croisement.x) <= largeur + 0.7:
				nombre += 1
	return nombre
