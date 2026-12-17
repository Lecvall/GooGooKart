extends KartInput
## Diamant : commandes réelles, ressources indépendantes des références Or.
var medaille := "diamant"
## Le kart conserve sa physique normale. Toutes les distances sont en mètres.
@onready var kart := get_parent() as Kart
@onready var partie := kart.get_parent().get_parent()
@onready var course: Node = partie.course
@onready var piste: Path3D = course.piste
@onready var id := int(str(kart.name))
const Trace := preload("res://bots/trace.gd")
var guide_humain: Trace
var guide: Trace
var curseur_guide := 0
var trace: Trace
var trace_grille: Trace
var trace_relance: Trace
var enregistrer := false
## Recalculer les commandes à partir du secteur optimise la reprise après un écart.
var conduite_sectorielle := true
var depart_pose := false
var amorcage_termine := false
var profil := Vector4(0.42, 1.6, 0.15, 3)
var curseur := 0
var secours := 0
var depart_alpinus := false
var pas_elan := 0
var poursuite := false
var erreur_precedente := 0.0
var saut := 0.0
var sens := 0.0
## Anticipation, seuil de freinage, décalage latéral et priorité aux rampes.
## Au-dessus de 1, préparer la figure sans sauter et rester sur la route principale.
var reglage := Vector4(1, 1, 0, 0)
var appui_precedent := false
## Abscisse et décalage latéral dans le repère du tracé principal.
var plaques: Array[Vector2] = []

func _ready() -> void:
	kart.replace.connect(func():
		pas_elan = 0
		depart_pose = kart.is_on_floor()
		amorcage_termine = false
		# Le premier pas peut déjà recevoir les gaz après la balade.
		if trace_relance and not enregistrer:
			trace = trace_relance if kart.is_on_floor() else trace_grille
		curseur = 0
		curseur_guide = 0
		poursuite = false
		erreur_precedente = 0
		saut = 0
		appui_precedent = false)
	# Si les deux places d'un salon ont été occupées par des humains,
	# le fantôme peut revenir dans la case laissée libre par le premier joueur.
	var circuit: String = course.chemin.get_file().get_basename()
	depart_alpinus = circuit == "alpinus" and course.cylindree == 1000 and partie.places.get(id) == 0
	var guide_fichier := guide_chemin(circuit, partie.places.get(id) == 1)
	if ResourceLoader.exists(guide_fichier):
		guide = load(guide_fichier)
	var humain_fichier := "res://bots/diamant_guides_humains/%s_%d.res" % [circuit, course.cylindree]
	if not ResourceLoader.exists(humain_fichier):
		humain_fichier = "res://bots/diamant_guides_humains/%s_1000.res" % circuit
	if ResourceLoader.exists(humain_fichier):
		guide_humain = load(humain_fichier)
	var fichier := chemin(circuit, course.cylindree)
	var seconde: bool = partie.places.get(id) == 1
	var autre := chemin(circuit, course.cylindree, seconde)
	if ResourceLoader.exists(autre):
		fichier = autre
	var relance := chemin(circuit, course.cylindree, seconde, true)
	if ResourceLoader.exists(relance):
		trace_relance = load(relance)
	if ResourceLoader.exists(fichier):
		trace = load(fichier)
		trace_grille = trace
	for zone in piste.find_children("*", "Area3D", true, false):
		if zone.get_script() != preload("res://modes/course/zone.gd") or zone.effet != 0:
			continue
		var point := piste.to_local(zone.global_position)
		var d := piste.curve.get_closest_offset(point)
		var local: Vector3 = piste.repere(d).affine_inverse() * point
		if not course.variante or zone != course.variante.jardin.turbo_pont:
			plaques.append(Vector2(d, local.x))

func cible(d: float, avance: float) -> Vector3:
	if reglage.w > 8.0 and guide_humain:
		return cible_guide(avance, guide_humain)
	if reglage.w > 2.0 and guide:
		return cible_guide(avance)
	# Sur la passerelle, la projection sur le tracé principal peut sauter
	# d'une rive à l'autre. La variante sait aussi gérer la fermeture du pont.
	if (course.variante and reglage.w <= 1 and int(course.pilotes[id].porte) != 8 and d > course.variante.debut_branche - avance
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
	decalage += reglage.z
	if reglage.w > 0:
		for rampe in course.aura_circuits.rampes:
			var ecart := absf(wrapf(rampe.distance - distance, -longueur / 2, longueur / 2))
			decalage *= lerpf(1, smoothstep(8, 32, ecart), minf(reglage.w, 1.0))
	return piste.to_global(point + droite * decalage)

func lire(delta: float) -> void:
	remettre_a_zero()
	if partie.phase != "en_cours" or kart.ordre >= 0:
		saut = 0
		appui_precedent = false
		return
	var e: Dictionary = course.pilotes[id]
	if e.temps:
		arreter()
		return
	if e.abandon:
		return
	var secteur: int = (e.tour - 1) * piste.portes.size() + e.porte
	var optimise := trace != null and secteur >= 0 and secteur * 2 + 1 < trace.secteurs.size()
	if kart.paralyse or kart.evanoui:
		saut = 0
		appui_precedent = false
		if enregistrer:
			noter(secteur)
		return
	if optimise:
		profil = trace.secteurs[secteur * 2]
		reglage = trace.secteurs[secteur * 2 + 1]
	var demarrage_trace: bool = depart_pose and not trace_relance and not amorcage_termine
	# Transmettre la main après un appui relâché au sol : une porte peut
	# être franchie au milieu du saut ou du drift initial.
	if demarrage_trace and secteur > 0 and kart.au_sol and not kart.derape and not appui_precedent:
		amorcage_termine = true
		demarrage_trace = false
	if enregistrer or (optimise and conduite_sectorielle and not demarrage_trace):
		# La couronne à huit mètres impose de revenir de la gauche de la
		# grille, puis de contre-braquer avant le décollage. La figure
		# conserve la logique normale de nouvel appui ci-dessous.
		if depart_alpinus and secteur == 0 and not depart_pose and pas_elan < 65:
			pas_elan += 1
			gaz = 1.0
			direction = 1.0 if pas_elan <= 23 else -1.0 if pas_elan <= 46 else 0.0
		else:
			conduire(delta)
	elif not trace or not suivre(secteur, delta):
		secours += 1
		if optimise and not enregistrer:
			# Après un écart, ne plus lancer les sauts d'une autre trajectoire.
			# Sur les pistes étroites, réduire la corde et garder le choix
			# de la passerelle conditionné à son état réel.
			if course.variante:
				profil = Vector4(2.6, 5.2, 2, 1)
				reglage = Vector4(1, 1, 0, 0)
			elif piste.gravite_piste or piste.largeur <= 14:
				profil = Vector4(1.7, 4.3, 0.85, 1)
				reglage = Vector4(1, 1, 0, 1)
			if kart.derape:
				sens = kart.sens_derapage
		conduire(delta)
	if optimise:
		# Une figure exige un nouvel appui, même en quittant une dérive.
		if kart.aura.en_vol and not kart.aura.figure and kart.aura.age < 0.2:
			derapage = not appui_precedent
		derapage_appui = derapage and not appui_precedent
		appui_precedent = derapage
	if enregistrer:
		noter(secteur)

## Conserver aussi les pas où la physique impose des commandes nulles.
func noter(secteur: int) -> void:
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
	# Après une balade, Godot peut encore signaler le dernier contact au
	# sol à la mise en grille. Attendre le premier déplacement de la trace
	# avant de donner les gaz, sans déplacer le kart ni toucher au chrono.
	var attente := (curseur + 1 < fin and kart.is_on_floor() and secteur == 0
			and (trace.points[curseur + 1] - trace.points[0]).slide(Vector3.UP).length_squared() < 0.000001)
	if attente:
		distance = (pos - trace.points[curseur]).slide(Vector3.UP).length_squared()
	if not trace.secteurs.is_empty():
		# Conserver un repère de progression dans le secteur même quand la
		# vitesse après une perturbation interdit de rejouer les appuis.
		if poursuite or distance > 0.01:
			poursuite = true
			for i in range(maxi(debut, curseur - 2), mini(fin, curseur + 6)):
				var ecart := pos.distance_squared_to(trace.points[i])
				if ecart < distance:
					distance = ecart
					curseur = i
			return false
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
	gaz = 0 if attente else 1 - frein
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

## Dans les trois lacets en contrebas du pont d'Alpinus, conserver la dérive
## à la corde puis viser le bord extérieur de l'entrée suivante. La cible de
## sortie corrige le cap du kart en fonction de son écart latéral en mètres.
func epingle_alpinus(cote: float, charger: bool, sortie_z: float) -> void:
	var avant := -kart.global_basis.z
	var angle := rad_to_deg(atan2(-cote * avant.x, avant.z))
	var cible_cap := 90.0 + clampf((kart.global_position.z - sortie_z) * 2.3, -23.0, 23.0)
	direction = cote * clampf((cible_cap - angle) * 0.075, -1.0, 1.0)
	derapage = charger and (not kart.derape or kart.sens_derapage == cote)
	gaz = 1.0
	saut = 0.0

func conduire(delta: float, sur_trace := false) -> void:
	# Une reprise après le premier secteur TAS peut déjà être en dérive.
	if kart.derape:
		sens = kart.sens_derapage
	var vitesse := maxf(kart.vitesse_avant, 0)
	var stats := kart.stats
	var d: float = course.abscisse_kart(kart)
	if depart_alpinus and pas_elan == 65 and d >= 2166 and d < 2640:
		# La dérive se termine à une abscisse propre à chaque épingle.
		# Relâcher dès le violet pousse le kart vers le mur extérieur.
		if d < 2344:
			epingle_alpinus(1.0, d < 2256, -144.0)
		elif d < 2498:
			epingle_alpinus(-1.0, d < 2442, -91.0)
		else:
			epingle_alpinus(1.0, d < 2616, -28.0)
		return
	if depart_alpinus and pas_elan == 65 and d >= 2640:
		# Turbos courts vers la ligne. Conserver les réglages de la trace
		# pour les relances déjà posées au sol au début du décompte.
		profil = Vector4(2.0, 4.0, 0.85, 1.0)
		reglage = Vector4(1.25, 8.0, 0.0, 1.0)
	var normale := Vector3.UP
	if piste.gravite_piste:
		normale = (piste.global_basis * piste.repere(d).basis.y).normalized()
	var avant := (-kart.global_basis.z).slide(normale).normalized()
	var droite := avant.cross(normale)
	var rapide := profil.z >= 2.0
	var entrainement := enregistrer or (trace and not trace.secteurs.is_empty())
	var vitesse_saut := stats.derapage_vitesse_min if entrainement else stats.vitesse_max * 0.7
	var seuil_turbo := profil.z / sqrt(course.facteur) if entrainement else 0.15
	var seuil_sortie := (-1.6 if rapide else -0.85) if entrainement else -0.52
	var avance := clampf(4 + vitesse * 0.32, 7, 24 if rapide else 18)
	for plaque in plaques:
		if absf(plaque.x - d) < 30:
			avance = minf(avance, 17.0 if rapide else 10.0)
	avance *= reglage.x
	var approche := false
	if reglage.w > 1:
		for rampe in course.aura_circuits.rampes:
			var restant := fposmod(rampe.distance - d, piste.curve.get_baked_length())
			if restant < 42:
				approche = true
				avance = minf(avance, clampf(restant + 4, 10, 17))
	var objectif := point_devant(avance) if sur_trace else cible(d, avance)
	var vers := (objectif - kart.global_position).slide(normale)
	var angle := atan2(vers.dot(droite), vers.dot(avant))
	# Vitesse angulaire nécessaire pour rejoindre la cible sur un arc.
	# La butée dépend de la cylindrée et du sous-virage à pleine vitesse.
	var limite := deg_to_rad(stats.braquage) * stats.facteur_braquage(1) * (1 - stats.sous_virage)
	var lacet := 2 * vitesse * sin(clampf(angle, -PI / 2, PI / 2)) / maxf(vers.length(), 2)
	direction = clampf(lacet / maxf(limite, 0.01), -1, 1) if reglage.w > 3.0 else clampf(angle * 2.9, -1, 1)
	gaz = 1
	if absf(lacet) > limite * reglage.y * (1.85 if rapide else 1.32) and vitesse > stats.vitesse_max * 0.53:
		gaz = 0
		frein = 1

	# Pendant le saut, le kart ne tourne pas. Garder la commande jusqu'au
	# contact puis ouvrir progressivement le volant pour charger le violet.
	saut = maxf(0, saut - delta)
	if kart.derape:
		var demande := lacet * sens
		derapage = not approche and kart.palier < profil.w and demande > seuil_sortie and frein == 0
		if derapage:
			var neutre := deg_to_rad(stats.derapage_neutre) * (1 - stats.sous_virage)
			direction = sens * clampf((demande - neutre) / (neutre * 0.65), -1, 1)
			# Un appui franc jusqu’au braquage demandé maximise la charge.
			if profil.z > 0.3:
				direction = 1.0 if direction > kart.volant else -1.0
	elif saut > 0:
		derapage = true
		direction = sens * (0.36 if rapide else 1.0)
	elif not approche and kart.au_sol and vitesse > vitesse_saut and kart.turbo_restant < seuil_turbo and frein == 0:
		var loin := (cible(d, (1.45 if rapide else 2.4) * avance) - kart.global_position).slide(normale)
		var virage := atan2(loin.dot(droite), loin.dot(avant))
		if absf(angle) < (0.46 if rapide else 0.28) and (profil.z > 0.3 or (absf(virage) > 0.13 and virage * angle >= 0)):
			sens = signf(virage)
			saut = 2 * stats.saut / stats.gravite + 0.07
			derapage_appui = true
			derapage = true
			direction = sens * (0.36 if rapide else 1.0)

static func chemin(circuit: String, cc: int, seconde := false, relance := false) -> String:
	return "res://bots/diamant_tas/%s_%d%s.res" % [circuit, cc, Trace.suffixe(seconde, relance)]

## Le guide géométrique ne pose jamais le kart : il fournit une cible au volant.
func cible_guide(avance: float, source: Trace = null) -> Vector3:
	var ligne: Trace = source if source else guide
	var e: Dictionary = course.pilotes[id]
	var secteur: int = (e.tour - 1) * piste.portes.size() + e.porte
	if secteur >= ligne.portes.size():
		return ligne.points[-1]
	var debut := ligne.portes[secteur]
	var fin := ligne.portes[secteur+1] if secteur+1 < ligne.portes.size() else ligne.points.size()
	curseur_guide = clampi(curseur_guide, debut, fin-1)
	var distance := INF
	for j in range(maxi(debut, curseur_guide-3), mini(fin, curseur_guide+16)):
		var ecart := kart.global_position.distance_squared_to(ligne.points[j])
		if ecart < distance:
			distance = ecart
			curseur_guide = j
	var i := curseur_guide
	var restant := avance
	while i+1 < ligne.points.size():
		var a := ligne.points[i]
		var b := ligne.points[i+1]
		var longueur := a.distance_to(b)
		if longueur >= restant and longueur > 0:
			return a.lerp(b, restant/longueur)
		restant -= longueur
		i += 1
	return ligne.points[-1] + ligne.points[-2].direction_to(ligne.points[-1]) * restant

## Copie figée des points de départ de la recherche (842b67d).
static func guide_chemin(circuit: String, seconde := false, relance := false) -> String:
	var base := "res://bots/diamant_guides/%s_1000" % circuit
	var variante := base + Trace.suffixe(seconde, relance) + ".res"
	return variante if ResourceLoader.exists(variante) else base + ".res"

## Entre l’arrivée et sa publication, freiner et revenir vers le ruban par
## les commandes normales évite de continuer tout droit dans le vide.
func arreter() -> void:
	frein = 1.0 if kart.vitesse_avant > 0.5 else 0.0
	var d: float = course.abscisse_kart(kart)
	var repere: Transform3D = piste.repere(fposmod(d+8.0,piste.curve.get_baked_length()))
	var normale := (piste.global_basis*repere.basis.y).normalized() if piste.gravite_piste else Vector3.UP
	var avant := (-kart.global_basis.z).slide(normale).normalized()
	var vers := (piste.to_global(repere.origin)-kart.global_position).slide(normale)
	direction = clampf(atan2(vers.dot(avant.cross(normale)),vers.dot(avant))*3.0,-1.0,1.0)
