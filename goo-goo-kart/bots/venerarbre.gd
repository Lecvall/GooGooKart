## Décisions locales au serveur ; aucun changement aux dégâts ou à la cadence.
extends RefCounted

const REACTION := [1.1, 0.45, 0.22]
const ROTATION := [65.0, 130.0, 220.0]
const DISPERSION := [9.0, 3.9, 2.7]
const RAFALE := [0.2, 0.4, 0.6]
const PAUSE := [1.2, 0.65, 0.35]
const SUIVI := [0.3, 0.16, 0.08]
const ACTIVATION := [4.0, 1.2, 0.25]
var cible_id := 0
var reaction := 0.0
var cycle := 0.0
var observation := 0.0
var direction := Vector3.FORWARD
var precedente := Vector3.ZERO
var connue := false

static func chercher(niveau: int, distance: float) -> bool:
	return niveau == 2 or (niveau == 1 and distance < 18.0)

func avancer(e: Dictionary, trajet: Vector3, id: int, visible: bool, niveau: int, delta: float) -> void:
	e.tir = false
	e.marche = Vector2.ZERO
	var angle := atan2(-trajet.x, -trajet.z)
	var ecart := absf(wrapf(angle - e.lacet, -PI, PI))
	# Une traversée très rapide casse le suivi ; hors champ ou derrière un mur,
	# le bot doit acquérir de nouveau la cible avant de tirer.
	var rapide := connue and precedente.normalized().angle_to(trajet.normalized()) / delta > deg_to_rad([55.0, 100.0, 180.0][niveau])
	precedente = trajet
	connue = true
	if not visible or id == 0 or ecart > deg_to_rad(80.0) or rapide:
		cible_id = 0
		reaction = REACTION[niveau]
		cycle = 0.0
		# Tourner pour explorer sans acquérir une cible située hors champ.
		if ecart > deg_to_rad(80.0):
			e.lacet += deg_to_rad(ROTATION[niveau]) * delta
		return
	if cible_id != id:
		cible_id = id
		reaction = REACTION[niveau]
		observation = 0.0
		cycle = 0.0
	observation -= delta
	if observation <= 0:
		direction = trajet
		observation = SUIVI[niveau]
	var pas := deg_to_rad(ROTATION[niveau]) * delta
	e.lacet += clampf(wrapf(atan2(-direction.x, -direction.z) - e.lacet, -PI, PI), -pas, pas)
	var vertical := atan2(direction.y, Vector2(direction.x, direction.z).length())
	e.tangage = move_toward(e.tangage, vertical, pas)
	e.marche = Vector2(0, -1) if trajet.length() > 25 else Vector2.ZERO
	reaction -= delta
	if reaction > 0:
		return
	cycle = fmod(cycle + delta, RAFALE[niveau] + PAUSE[niveau])
	e.tir = cycle < RAFALE[niveau] and ecart < deg_to_rad(12.0)
