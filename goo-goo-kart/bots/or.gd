extends KartInput
## Le kart conserve sa physique normale. Toutes les distances sont en mètres.
@onready var kart := get_parent() as Kart
@onready var partie := kart.get_parent().get_parent()
@onready var course: Node = partie.course
@onready var piste: Path3D = course.piste
@onready var id := int(str(kart.name))
var saut := 0.0
var sens := 0.0
## Abscisse et décalage latéral dans le repère du tracé principal.
var plaques: Array[Vector2] = []

func _ready() -> void:
	for zone in piste.find_children("*", "Area3D", true, false):
		if zone.get_script() != preload("res://modes/course/zone.gd") or zone.effet != 0:
			continue
		var point := piste.to_local(zone.global_position)
		var d := piste.curve.get_closest_offset(point)
		var local: Vector3 = piste.repere(d).affine_inverse() * point
		if not course.variante or zone != course.variante.jardin.turbo_pont:
			plaques.append(Vector2(d, local.x))

func cible(d: float, avance: float) -> Vector3:
	# Sur la passerelle, la projection sur le tracé principal peut sauter
	# d'une rive à l'autre. La variante sait aussi gérer la fermeture du pont.
	if (course.variante and d > course.variante.debut_branche - avance
			and d < course.variante.fin_branche + 5):
		return course.variante.cible_bot(kart.global_position, avance)
	var longueur := piste.curve.get_baked_length()
	var distance := fposmod(d + avance, longueur)
	var repere: Transform3D = piste.repere(distance)
	var point := repere.origin
	var droite := repere.basis.x
	# La seconde différence donne le côté et l'intensité du virage.
	# Viser la corde sauf à l'approche d'une plaque, même excentrée.
	var corde := (piste.curve.sample_baked(fposmod(distance + 10, longueur))
			+ piste.curve.sample_baked(fposmod(distance - 10, longueur)) - point * 2)
	var decalage := clampf(corde.dot(droite) * 0.42, -1.6, 1.6)
	for plaque in plaques:
		var ecart := absf(wrapf(plaque.x - distance, -longueur / 2, longueur / 2))
		decalage = lerpf(plaque.y, decalage, smoothstep(4, 23, ecart))
	return piste.to_global(point + droite * decalage)

func lire(delta: float) -> void:
	remettre_a_zero()
	if partie.phase != "en_cours" or kart.paralyse or kart.evanoui or kart.ordre >= 0:
		saut = 0
		return
	var vitesse := maxf(kart.vitesse_avant, 0)
	var stats := kart.stats
	var d: float = course.abscisse_kart(kart)
	var normale := Vector3.UP
	if piste.gravite_piste:
		normale = (piste.global_basis * piste.repere(d).basis.y).normalized()
	var avant := (-kart.global_basis.z).slide(normale).normalized()
	var droite := avant.cross(normale)
	var avance := clampf(4 + vitesse * 0.32, 7, 18)
	for plaque in plaques:
		if absf(plaque.x - d) < 30:
			avance = minf(avance, 10.0)
	var vers := (cible(d, avance) - kart.global_position).slide(normale)
	var angle := atan2(vers.dot(droite), vers.dot(avant))
	# Vitesse angulaire nécessaire pour rejoindre la cible sur un arc.
	# La butée dépend de la cylindrée et du sous-virage à pleine vitesse.
	var limite := deg_to_rad(stats.braquage) * stats.facteur_braquage(1) * (1 - stats.sous_virage)
	var lacet := 2 * vitesse * sin(clampf(angle, -PI / 2, PI / 2)) / maxf(vers.length(), 2)
	direction = clampf(angle * 2.9, -1, 1)
	gaz = 1
	if absf(lacet) > limite * 1.32 and vitesse > stats.vitesse_max * 0.53:
		gaz = 0
		frein = 1

	# Pendant le saut, le kart ne tourne pas. Garder la commande jusqu'au
	# contact puis ouvrir progressivement le volant pour charger le violet.
	saut = maxf(0, saut - delta)
	if kart.derape:
		var demande := lacet * sens
		derapage = kart.palier < stats.paliers_charge.size() and demande > -0.52 and frein == 0
		if derapage:
			var neutre := deg_to_rad(stats.derapage_neutre) * (1 - stats.sous_virage)
			direction = sens * clampf((demande - neutre) / (neutre * 0.65), -1, 1)
	elif saut > 0:
		derapage = true
		direction = sens
	elif kart.au_sol and vitesse > stats.vitesse_max * 0.7 and kart.turbo_restant < 0.15 and frein == 0:
		var loin := (cible(d, 2.4 * avance) - kart.global_position).slide(normale)
		var virage := atan2(loin.dot(droite), loin.dot(avant))
		if absf(virage) > 0.13 and absf(angle) < 0.28 and virage * angle >= 0:
			sens = signf(virage)
			saut = 2 * stats.saut / stats.gravite + 0.07
			derapage_appui = true
			derapage = true
			direction = sens
	# L'ulti Carbo exige une ligne dégagée devant soi (test de Course).
	# Éviter de le superposer au turbo d'une plaque ou d'une sortie de virage.
	if kart.turbo_restant < 0.1 and frein == 0:
		course.ultis.decider_bot(id, kart)
