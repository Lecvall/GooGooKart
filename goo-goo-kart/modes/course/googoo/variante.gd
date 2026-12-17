extends Node3D
## Le serveur choisit les instants communs. Les clients reçoivent aussi les
## états de collision dans chaque instantané, y compris à l'inscription.

const PONT := preload("res://modes/course/googoo/passerelle.tres")
const Jardin := preload("res://modes/course/googoo/jardin.gd")
const FOURCHE := 7
const JONCTION := 8
const DEMI_PONT := 4.6
const BARRIERE := 15.0
const AVERTISSEMENT := 3.0
const EVACUATION := 13.0

@onready var piste := get_parent() as Path3D
@onready var jardin := $Jardin as Jardin
var phase := 1
var age_phase := 0.0
var age_eruption := 0.0
var acces_ferme := false
var pont_fondu := false
var age_fonte := 0.0
var debut_branche := 0.0
var fin_branche := 0.0


func _ready() -> void:
	debut_branche = piste.curve.get_closest_offset(PONT.get_point_position(0))
	fin_branche = piste.curve.get_closest_offset(PONT.get_point_position(PONT.point_count - 1))
	jardin.construire(piste.curve, PONT, BARRIERE)
	reinitialiser()


func reinitialiser() -> void:
	appliquer([1, 0.0, 0.0, false, false, 0.0])


func instantane() -> Array:
	return [phase, age_phase, age_eruption, acces_ferme, pont_fondu, age_fonte]


func appliquer(etat: Array) -> void:
	phase = etat[0]
	age_phase = etat[1]
	age_eruption = etat[2]
	acces_ferme = etat[3]
	pont_fondu = etat[4]
	age_fonte = etat[5]
	jardin.appliquer(phase, age_phase, age_eruption, acces_ferme, pont_fondu, age_fonte)


func avancer(tour: int, course: Node) -> bool:
	var change := tour > phase
	# Pas physique réel : la revue des bots change le nombre de pas par seconde.
	var delta := get_physics_process_delta_time()
	if change:
		phase = tour
		age_phase = 0.0
	else:
		age_phase += delta
	if phase >= 2:
		age_eruption += delta
	if pont_fondu:
		age_fonte += delta
	elif phase == 3 and age_phase >= AVERTISSEMENT:
		var engages: Array[Dictionary] = []
		var acces_occupe := false
		for e: Dictionary in course.pilotes.values():
			# Diamant ne retarde ni la barrière ni la fonte pour les autres pilotes.
			if e.temps or e.abandon or e.get("bot_medaille", "") == "diamant":
				continue
			var kart: Kart = course.partie.get_node_or_null("Karts/" + str(e.id))
			if not kart:
				continue
			var position_locale := to_local(kart.global_position)
			var d := PONT.get_closest_offset(position_locale)
			if sur_pont(position_locale, d):
				engages.append(e)
				acces_occupe = acces_occupe or d < BARRIERE + 7.0
		if age_phase >= EVACUATION:
			# Un kart arrêté sur le bois repart d'une porte commune. Le
			# remplacement ne vise jamais le tablier ni la barrière.
			for e in engages:
				course.replacer(e)
			change = change or not acces_ferme or not pont_fondu
			acces_ferme = true
			pont_fondu = true
		elif not acces_occupe:
			change = change or not acces_ferme
			acces_ferme = true
			if engages.is_empty():
				pont_fondu = true
				change = true
	jardin.appliquer(phase, age_phase, age_eruption, acces_ferme, pont_fondu, age_fonte)
	return change


func sur_pont(pos: Vector3, d: float) -> bool:
	if d < 5.0 or d > PONT.get_baked_length() - 3.0 or absf(pos.y) > 4.0:
		return false
	var plat := Vector3(pos.x, 0, pos.z)
	var sur_bois := PONT.sample_baked(d).distance_to(plat)
	return sur_bois <= DEMI_PONT + 2.3 and sur_bois < piste.curve.get_closest_point(plat).distance_to(plat)


func abscisse(pos: Vector3, e: Dictionary) -> float:
	var d := piste.curve.get_closest_offset(pos)
	var b := PONT.get_closest_offset(pos)
	if e.porte == FOURCHE and sur_pont(pos, b):
		return lerpf(debut_branche, fin_branche, b / PONT.get_baked_length())
	return d


func dans_porte(index: int, passage: Vector3) -> bool:
	var d: float = piste.distances[index]
	var limites: Vector2 = jardin.largeurs(piste.curve, d)
	return passage.x >= -limites.x and passage.x <= limites.y and absf(passage.y) <= 3.0


func sens(pos: Vector3) -> Vector3:
	var d := PONT.get_closest_offset(pos)
	if not pont_fondu and sur_pont(pos, d):
		return -jardin.repere(PONT, d).basis.z
	return -piste.repere(piste.curve.get_closest_offset(pos)).basis.z


func cible_bot(pos: Vector3, avance := 6.0) -> Vector3:
	var local := to_local(pos)
	var d := piste.curve.get_closest_offset(local)
	var b := PONT.get_closest_offset(local)
	if not pont_fondu and (sur_pont(local, b) or
			(phase < 3 and d >= debut_branche - avance and d <= debut_branche + 15.0)):
		if b + avance < PONT.get_baked_length():
			return to_global(PONT.sample_baked(b + avance))
		d = fin_branche + b - PONT.get_baked_length()
	return to_global(piste.curve.sample_baked(fposmod(d + avance, piste.curve.get_baked_length())))


func ralentit(pos: Vector3) -> bool:
	return jardin.ralentit(to_local(pos), phase, age_phase, age_eruption)
