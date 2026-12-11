## Horloge en temps de l'émetteur : les paquets groupés par TCP gardent leur
## espacement d'origine. Le serveur utilise directement le dernier état.
extends RefCounted

const RETARD_MIN := 0.06
const RETARD_MAX := 0.16
const EXTRAPOLATION_MAX := 0.06
const DISTANCE_MAX := 2.0
var etats: Array[Dictionary] = []
var decalages: Array[float] = []
var retard := RETARD_MIN
var decalage := 0.0
var lecture := -1.0

func vider() -> void:
	etats.clear()
	decalages.clear()
	lecture = -1.0
	retard = RETARD_MIN

func ajouter(temps: float, pose: Transform3D, vitesse: Vector3, maintenant: float) -> void:
	if not etats.is_empty() and temps <= float(etats.back().temps):
		return
	if not etats.is_empty():
		var dernier: Dictionary = etats.back()
		var attendu: Vector3 = dernier.pose.origin + dernier.vitesse * (temps - dernier.temps)
		if attendu.distance_to(pose.origin) > 8.0:
			vider()
	etats.append({"temps": temps, "pose": pose, "vitesse": vitesse})
	if etats.size() > 64:
		etats.pop_front()
	decalages.append(maintenant - temps)
	if decalages.size() > 64:
		decalages.pop_front()
	var tries := decalages.duplicate()
	tries.sort()
	decalage = tries[0]
	var gigue: float = tries[floori((tries.size() - 1) * 0.95)] - decalage
	var intervalle := 1.0 / 30.0
	if etats.size() > 1:
		intervalle = minf(0.05, temps - float(etats[-2].temps))
	var cible := clampf(intervalle * 2.0 + gigue, RETARD_MIN, RETARD_MAX)
	retard = cible if cible > retard else lerpf(retard, cible, 0.02)
	if lecture < 0.0:
		lecture = temps - retard

func avancer(delta: float, maintenant: float) -> Transform3D:
	var cible := maintenant - decalage - retard
	# Une adaptation du tampon ne doit jamais faire reculer le kart.
	lecture = move_toward(lecture + delta, cible, delta * 0.1)
	return pose_a(lecture)

func pose_a(temps: float) -> Transform3D:
	if etats.is_empty():
		return Transform3D.IDENTITY
	for i in range(1, etats.size()):
		var b: Dictionary = etats[i]
		# Les états utilisent l'horloge source, pas leur arrivée en rafale.
		if temps <= float(b.temps):
			var a: Dictionary = etats[i - 1]
			var poids := clampf((temps - a.temps) / (b.temps - a.temps), 0.0, 1.0)
			return (a.pose as Transform3D).interpolate_with(b.pose, poids)
	var dernier: Dictionary = etats.back()
	var pose: Transform3D = dernier.pose
	var mouvement: Vector3 = dernier.vitesse * clampf(temps - dernier.temps, 0.0, EXTRAPOLATION_MAX)
	pose.origin += mouvement.limit_length(DISTANCE_MAX)
	return pose
