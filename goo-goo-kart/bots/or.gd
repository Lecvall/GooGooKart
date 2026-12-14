extends KartInput
## Le kart conserve sa physique normale. Toutes les distances sont en mètres.
@onready var kart := get_parent() as Kart
@onready var partie := kart.get_parent().get_parent()
@onready var course: Node = partie.course
@onready var piste: Path3D = course.piste
@onready var id := int(str(kart.name))
const Trace := preload("res://bots/trace.gd")
var trace: Trace
var enregistrer := false
var profil := Vector4(0.42, 1.6, 0.15, 3)
var curseur := 0
var secours := 0
var poursuite := false
var erreur_precedente := 0.0
var saut := 0.0
var sens := 0.0
## Abscisse et décalage latéral dans le repère du tracé principal.
var plaques: Array[Vector2] = []

func _ready() -> void:
	kart.replace.connect(func():
		curseur = 0
		poursuite = false
		erreur_precedente = 0
		saut = 0)
	var fichier := Trace.chemin(course.chemin.get_file().get_basename(), course.cylindree)
	if course.cylindree == 1000 and ResourceLoader.exists(fichier):
		trace = load(fichier)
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
	var decalage := clampf(corde.dot(droite) * profil.x, -profil.y, profil.y)
	for plaque in plaques:
		var ecart := absf(wrapf(plaque.x - distance, -longueur / 2, longueur / 2))
		decalage = lerpf(plaque.y, decalage, smoothstep(4, 23, ecart))
	return piste.to_global(point + droite * decalage)

func lire(delta: float) -> void:
	remettre_a_zero()
	if partie.phase != "en_cours" or kart.paralyse or kart.evanoui or kart.ordre >= 0:
		saut = 0
		return
	var e: Dictionary = course.pilotes[id]
	var secteur: int = (e.tour - 1) * piste.portes.size() + e.porte
	if not enregistrer and trace and suivre(secteur, delta):
		return
	secours += 1
	conduire(delta)
	if enregistrer:
		if secteur == trace.portes.size():
			trace.portes.append(trace.points.size())
		trace.points.append(kart.global_position)
		trace.volant.append(direction)
		trace.boutons.append(int(derapage) + 2 * int(derapage_appui) + 4 * int(frein))

## Se recaler par porte et par tour pour ne pas sauter sur une autre
## branche du huit. Aucune écriture de position, vitesse ou état de drift.
func suivre(secteur: int, delta: float) -> bool:
	if secteur >= trace.portes.size():
		return false
	var debut := trace.portes[secteur]
	var fin := trace.portes[secteur + 1] if secteur + 1 < trace.portes.size() else trace.points.size()
	curseur = clampi(curseur, debut, fin - 1)
	var pos := kart.global_position
	var distance := pos.distance_squared_to(trace.points[curseur])
	if distance > 0.01:
		for i in range(debut, fin):
			var ecart := pos.distance_squared_to(trace.points[i])
			if ecart < distance:
				distance = ecart
				curseur = i
	var futur := trace.points[mini(curseur + 8, trace.points.size() - 1)]
	var tangente := trace.points[curseur].direction_to(futur)
	if distance > 16 or (distance > 0.25 and tangente.dot(-kart.global_basis.z) < 0.65):
		erreur_precedente = 0
		return false
	# Après un écart important, les sauts enregistrés risquent de
	# tomber au milieu d’un autre drift. Suivre alors la géométrie
	# de la trace avec les décisions de dérive du pilote autonome.
	if distance > 0.09 or (poursuite and (distance > 0.01 or kart.derape)):
		poursuite = true
		erreur_precedente = 0
		conduire(delta, true)
		return true
	poursuite = false
	var bits := trace.boutons[curseur]
	frein = float((bits & 4) != 0)
	gaz = 1 - frein
	derapage = (bits & 1) != 0
	derapage_appui = (bits & 2) != 0
	var erreur := (trace.points[curseur] - pos).dot(tangente.cross(kart.up_direction))
	var correction := erreur * 0.28 + (erreur - erreur_precedente) * 5.0
	erreur_precedente = erreur
	direction = clampf(trace.volant[curseur] + correction, -1, 1)
	curseur += 1
	return true

func point_devant(avance: float) -> Vector3:
	var i := curseur
	var restant := avance
	while i + 1 < trace.points.size():
		var a := trace.points[i]
		var b := trace.points[i + 1]
		var longueur := a.distance_to(b)
		if longueur >= restant:
			return a.lerp(b, restant / longueur)
		restant -= longueur
		i += 1
	return trace.points[-1] + (trace.points[-2].direction_to(trace.points[-1]) * restant)

func conduire(delta: float, sur_trace := false) -> void:
	var vitesse := maxf(kart.vitesse_avant, 0)
	var stats := kart.stats
	var d: float = course.abscisse_kart(kart)
	var normale := Vector3.UP
	if piste.gravite_piste:
		normale = (piste.global_basis * piste.repere(d).basis.y).normalized()
	var avant := (-kart.global_basis.z).slide(normale).normalized()
	var droite := avant.cross(normale)
	var rapide := profil.z >= 2.0
	var vitesse_saut := stats.derapage_vitesse_min if enregistrer else stats.vitesse_max * 0.7
	var seuil_turbo := profil.z / sqrt(course.facteur) if enregistrer else 0.15
	var seuil_sortie := (-1.6 if rapide else -0.85) if enregistrer else -0.52
	var avance := clampf(4 + vitesse * 0.32, 7, 24 if rapide else 18)
	for plaque in plaques:
		if absf(plaque.x - d) < 30:
			avance = minf(avance, 17.0 if rapide else 10.0)
	var objectif := point_devant(avance) if sur_trace else cible(d, avance)
	var vers := (objectif - kart.global_position).slide(normale)
	var angle := atan2(vers.dot(droite), vers.dot(avant))
	# Vitesse angulaire nécessaire pour rejoindre la cible sur un arc.
	# La butée dépend de la cylindrée et du sous-virage à pleine vitesse.
	var limite := deg_to_rad(stats.braquage) * stats.facteur_braquage(1) * (1 - stats.sous_virage)
	var lacet := 2 * vitesse * sin(clampf(angle, -PI / 2, PI / 2)) / maxf(vers.length(), 2)
	direction = clampf(angle * 2.9, -1, 1)
	gaz = 1
	if absf(lacet) > limite * (1.85 if rapide else 1.32) and vitesse > stats.vitesse_max * 0.53:
		gaz = 0
		frein = 1

	# Pendant le saut, le kart ne tourne pas. Garder la commande jusqu'au
	# contact puis ouvrir progressivement le volant pour charger le violet.
	saut = maxf(0, saut - delta)
	if kart.derape:
		var demande := lacet * sens
		derapage = kart.palier < profil.w and demande > seuil_sortie and frein == 0
		if derapage:
			var neutre := deg_to_rad(stats.derapage_neutre) * (1 - stats.sous_virage)
			direction = sens * clampf((demande - neutre) / (neutre * 0.65), -1, 1)
			# Un appui franc jusqu’au braquage demandé maximise la charge.
			if profil.z > 0.3:
				direction = 1.0 if direction > kart.volant else -1.0
	elif saut > 0:
		derapage = true
		direction = sens * (0.36 if rapide else 1.0)
	elif kart.au_sol and vitesse > vitesse_saut and kart.turbo_restant < seuil_turbo and frein == 0:
		var loin := (cible(d, (1.45 if rapide else 2.4) * avance) - kart.global_position).slide(normale)
		var virage := atan2(loin.dot(droite), loin.dot(avant))
		if absf(angle) < (0.46 if rapide else 0.28) and (profil.z > 0.3 or (absf(virage) > 0.13 and virage * angle >= 0)):
			sens = signf(virage)
			saut = 2 * stats.saut / stats.gravite + 0.07
			derapage_appui = true
			derapage = true
			direction = sens * (0.36 if rapide else 1.0)
