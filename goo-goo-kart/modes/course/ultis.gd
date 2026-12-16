## Géométrie et décisions des GooGoo Times, côté serveur uniquement.
extends RefCounted

const SOL := preload("res://partie/pose_sol.gd")
const RAYON_ONDE := 10.0
var course: Node
var pouvoirs: Node
var piste: Path3D
var portee_remy: float
var vitesse_remy: float

func _init(gestion: Node) -> void:
	course = gestion
	piste = course.piste
	pouvoirs = course.partie.get_node("Pouvoirs")
	vitesse_remy = pouvoirs.VITESSE_MISSILE * course.facteur
	portee_remy = vitesse_remy * pouvoirs.DUREES.missile

func sur_pont(pos: Vector3) -> bool:
	var v: Node = course.variante
	if not v:
		return false
	var local := piste.to_local(pos)
	return v.sur_pont(local, v.PONT.get_closest_offset(local))

func surface_kart(k: Kart) -> Dictionary:
	return {"ulti_course": true, "abscisse": course.abscisse_kart(k), "normale": k.haut_effets(), "pont": sur_pont(k.position)}

## Conserver l'abscisse de l'effet, même si le lanceur change de branche ou termine.
func avancer(surface: Dictionary, pos: Vector3, rayon: float) -> void:
	if piste.gravite_piste:
		surface.abscisse = piste.abscisse_locale(piste.to_local(pos), surface.abscisse, rayon)
		surface.normale = (piste.global_basis * piste.repere(surface.abscisse).basis.y).normalized()
	elif course.variante:
		surface.pont = sur_pont(pos)

func meme_branche(surface: Dictionary, id: int, centre: Vector3) -> bool:
	if not course.ciblable(id):
		return false
	var k: Kart = pouvoirs.kart(id)
	if course.variante:
		return surface.pont == sur_pont(k.position)
	if piste.gravite_piste:
		var tour := piste.curve.get_baked_length()
		var ecart := wrapf(course.abscisse_kart(k) - surface.abscisse, -tour / 2, tour / 2)
		# Deux tronçons du huit peuvent se superposer dans l'espace.
		return absf(ecart) <= 5.0 + centre.distance_to(k.position) * 1.5
	return true

func libre(a: Vector3, b: Vector3) -> bool:
	var rayon := PhysicsRayQueryParameters3D.create(a, b, 1)
	rayon.hit_from_inside = true
	return piste.get_world_3d().direct_space_state.intersect_ray(rayon).is_empty()

func activer(type: String, id: int, k: Kart, dir: Vector3) -> bool:
	var surface := surface_kart(k)
	var haut: Vector3 = surface.normale
	match type:
		"googoo":
			return pouvoirs.projeter_vomi(id, dir, surface)
		"hmigo":
			pouvoirs.ajouter("bras", id, id, k.position, Vector3.ZERO, -1, surface)
		"carbo":
			pouvoirs.ajouter("carbo", id, id, k.position, Vector3.ZERO, 2.0, surface)
		"vinaigre":
			var origine: Vector3 = k.position + haut * pouvoirs.HAUTEUR_SBIRE
			for i in pouvoirs.NOMBRE_SBIRES:
				var direction := (-k.global_basis.z).rotated(haut, TAU * i / pouvoirs.NOMBRE_SBIRES)
				var depart: Vector3 = origine + direction * pouvoirs.RAYON_SBIRE
				if not libre(origine, depart):
					depart = origine
				surface.premiere = i == 0
				pouvoirs.ajouter("sbire", id, 0, depart, direction, -1, surface.duplicate())
		"dj_alpinus":
			surface.rayon = RAYON_ONDE
			pouvoirs.ajouter("onde", id, 0, k.position, Vector3.ZERO, -1, surface)
		"remy":
			var cible := 0
			var distance := portee_remy
			for autre in pouvoirs.adversaires(id):
				var trajet: Vector3 = pouvoirs.position_cible(autre) - k.position
				if trajet.dot(dir) > 0 and trajet.length() < distance and meme_branche(surface, autre, k.position):
					distance = trajet.length()
					cible = autre
			pouvoirs.ajouter("missile", id, cible, k.position, dir, -1, surface)
		"margeniol":
			return not pouvoirs.actif(id, "evanoui") and pouvoirs.frappe.salve_course(id, k)
		_:
			return false
	return true

## Continuer sur le tracé principal après la jonction de la passerelle.
func repere_devant(k: Kart, distance: float) -> Transform3D:
	var d: float = course.abscisse_kart(k) + distance
	if course.variante and not course.variante.pont_fondu and sur_pont(k.position):
		var v: Node = course.variante
		var b: float = v.PONT.get_closest_offset(piste.to_local(k.position)) + distance
		if b < v.PONT.get_baked_length():
			return piste.global_transform * v.jardin.repere(v.PONT, b)
		d = v.fin_branche + b - v.PONT.get_baked_length()
	return piste.global_transform * piste.repere(d)

func deplacer_remy(e: Dictionary, delta: float) -> bool:
	var surface: Dictionary = e.pose_sol
	var haut: Vector3 = surface.normale
	var debut: Vector3 = e.position
	if e.cible:
		if not meme_branche(surface, e.cible, debut):
			return false
		e.direction = debut.direction_to(pouvoirs.position_cible(e.cible))
	var fin: Vector3 = debut + e.direction.slide(haut).normalized() * vitesse_remy * delta
	avancer(surface, fin, 2.0 + vitesse_remy * delta)
	var sol := SOL.sonder(piste.get_world_3d().direct_space_state, fin, .7, 1.2, surface.normale)
	if sol.is_empty() or not libre(debut + haut * .48, sol.position + surface.normale * .48):
		return false
	e.position = sol.position
	return not surface.pont or not course.variante.pont_fondu

func impact(e: Dictionary, id: int) -> void:
	course.voler_aura(e.source, id)
	match e.type:
		"bras":
			pouvoirs.ajouter("paralyse", e.source, id, pouvoirs.position_cible(id), Vector3.ZERO, .5, {"ulti_course": true})
		"carbo": ralentir(e, id, "ralenti_carbo", .75, 1.0)
		"flaque": ralentir(e, id, "ralenti_flaque", .7)
		"missile": ralentir(e, id, "leve_pied", .65)
		"onde": ralentir(e, id, "danse", .75)
		"sbire": ralentir(e, id, "ralenti_sbire", pouvoirs.VITESSE_RALENTIE, pouvoirs.DUREES.ralenti_sbire)
		"bouteille": ralentir(e, id, "ralenti_frappe", .65)

func ralentir(e: Dictionary, id: int, type: String, facteur: float, duree := 1.5) -> void:
	pouvoirs.ajouter(type, e.source, id, pouvoirs.position_cible(id), Vector3.ZERO, duree, {"ulti_course": true, "facteur": facteur})

func decider_bot(id: int, k: Kart) -> void:
	if not course.ciblable(id) or pouvoirs.secondes_recharge(id) > 0:
		return
	var type: String = pouvoirs.prochain.get(id, "")
	if type == "carbo":
		var avant := -k.global_basis.z
		if course.dans_le_sens(k) and avant.dot(-repere_devant(k, 12).basis.z) > .95 and avant.dot(-repere_devant(k, 30).basis.z) > .90:
			pouvoirs.activer_pour(id, false)
		return
	var surface := surface_kart(k)
	for autre in pouvoirs.adversaires(id):
		var pos: Vector3 = pouvoirs.position_cible(autre)
		var local := k.to_local(pos)
		if local.length() > portee_remy or not meme_branche(surface, autre, k.position):
			continue
		var ok := false
		match type:
			"googoo": ok = absf(local.x) < 2.5 and absf(local.z) < 10
			"hmigo": ok = absf(local.x) <= pouvoirs.LONGUEUR_BRAS and absf(local.z) < pouvoirs.CONTACT
			"remy": ok = absf(local.z) > .1
			"vinaigre": ok = local.length() < 12
			"dj_alpinus": ok = local.length() <= RAYON_ONDE
			"margeniol": ok = local.z < 0 and local.z >= -35 * course.facteur and absf(local.x) < 5
		if ok and libre(k.position + k.haut_effets() * .5, pos + pouvoirs.kart(autre).haut_effets() * .5):
			pouvoirs.activer_pour(id, local.z > 0)
			return
