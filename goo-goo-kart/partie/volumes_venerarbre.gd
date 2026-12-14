## Coordonnées locales en mètres, relevées sur les huit scènes au repos.
## Le torse et la tête partagent une boîte si leurs largeurs sont proches.
extends RefCounted

const MARGE_AIDE := .60
const CHASSIS := AABB(Vector3(-.66, 0, -.92), Vector3(1.32, .84, 1.94))
const PILOTES := {
	"googoo": AABB(Vector3(-.34, .39, -.44), Vector3(.66, 1.06, .79)),
	"aleatoire": AABB(Vector3(-.45, .39, -.37), Vector3(.90, .87, .90)),
	"hmigo": AABB(Vector3(-.47, .39, -.25), Vector3(.84, 1.16, .66)),
	"remy": AABB(Vector3(-.41, .35, -.38), Vector3(.69, .70, 1.06)),
	"margeniol": AABB(Vector3(-.42, .39, -.44), Vector3(.84, .59, .80)),
	"vinaigre": AABB(Vector3(-.38, .39, -.43), Vector3(.76, .61, .94)),
	"carbo": AABB(Vector3(-.29, .39, -.28), Vector3(.58, .90, .58)),
	"dj_alpinus": AABB(Vector3(-.49, .39, -.31), Vector3(.98, .59, .63)),
}
const TETES := {
	"remy": AABB(Vector3(-.24, .73, -.29), Vector3(.48, .65, .57)),
	"margeniol": AABB(Vector3(-.18, .92, -.09), Vector3(.35, .44, .32)),
	"vinaigre": AABB(Vector3(-.34, .69, -.27), Vector3(.68, .61, .59)),
	"dj_alpinus": AABB(Vector3(-.30, .72, -.20), Vector3(.60, .56, .45)),
}
const RAYONS := {"googoo": .82, "aleatoire": .88, "hmigo": .82, "remy": 1.07,
	"margeniol": .80, "vinaigre": .91, "carbo": .65, "dj_alpinus": .93}
# La pose des pieds est large et la marche relève le modèle de 8 cm.
const BAS := .04
const HAUT := 1.72
const CALOTTE := .11

static func boites(pilote: String) -> Array[AABB]:
	var volumes: Array[AABB] = [CHASSIS, PILOTES.get(pilote, PILOTES.googoo)]
	if TETES.has(pilote):
		volumes.append(TETES[pilote])
	return volumes

## Point de surface le plus proche du rayon quand il manque la boîte.
## Pour une face parallèle, une de ses arêtes donne la même distance.
static func bord(boite: AABB, origine: Vector3, fin: Vector3) -> Vector3:
	var meilleur := Vector3.INF
	var minimum := INF
	for i in 8:
		for bit in [1, 2, 4]:
			if i & bit:
				continue
			var paire := Geometry3D.get_closest_points_between_segments(origine, fin,
				boite.get_endpoint(i), boite.get_endpoint(i | bit))
			var d := paire[0].distance_squared_to(paire[1])
			if d < minimum:
				minimum = d
				meilleur = paire[1]
	return meilleur

## Capsule à calottes aplaties pour les pilotes larges. On ramène les calottes
## à des sphères unitaires puis on cherche la première entrée sur le segment.
static func capsule(origine: Vector3, fin: Vector3, rayon: float, aide: bool) -> Vector3:
	var echelle := Vector3(rayon, CALOTTE, rayon)
	var bas := Vector3.UP * (BAS / CALOTTE)
	var haut := Vector3.UP * (HAUT / CALOTTE)
	var depart := origine / echelle
	var paire := Geometry3D.get_closest_points_between_segments(depart, fin / echelle, bas, haut)
	var ecart := paire[0] - paire[1]
	if ecart.length_squared() > 1.0:
		return (paire[1] + ecart.normalized()) * echelle if aide else Vector3.INF
	var dehors := depart
	var dedans := paire[0]
	for i in 16:
		var milieu := (dehors + dedans) * .5
		if milieu.distance_squared_to(Geometry3D.get_closest_point_to_segment(milieu, bas, haut)) <= 1.0:
			dedans = milieu
		else:
			dehors = milieu
	return dedans * echelle

static func contacts(pose: Transform3D, pilote: String, pieton: bool, origine: Vector3, fin: Vector3, aide: bool) -> Array[Vector3]:
	var debut := origine * pose
	var bout := fin * pose
	var points: Array[Vector3] = []
	if pieton:
		var point := capsule(debut, bout, RAYONS.get(pilote, RAYONS.googoo), aide)
		if point.is_finite():
			points.append(pose * point)
	else:
		for boite in boites(pilote):
			var impact = boite.intersects_segment(debut, bout)
			if impact != null:
				points.append(pose * impact)
			elif aide and boite.grow(MARGE_AIDE).intersects_segment(debut, bout) != null:
				points.append(pose * bord(boite, debut, bout))
	return points
