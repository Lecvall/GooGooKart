extends KartInput

enum Etat { CUBE, CHASSE, RECUL }
const REACTION := [0.24, 0.14, 0.10]
const ANGLE_TIR := [0.28, 0.18, 0.11]

@onready var kart := get_parent() as Kart
@onready var partie := kart.get_parent().get_parent()
@onready var combat := partie.get_node("Combat")
@onready var pouvoirs := partie.get_node("Pouvoirs")
@onready var cubes := partie.get_node("Cubes")
@onready var id := int(str(kart.name))
var rayon_obstacle := PhysicsRayQueryParameters3D.new()
var niveau := 1
var etat := Etat.CUBE
var decision := randf_range(0, 0.1)
var but := Vector3.ZERO
var esquive := 0.0
var point_temoin := Vector3.ZERO
var observation := 0.0
var recul := 0.0
var tentatives := 0

func _ready() -> void:
	rayon_obstacle.collision_mask = 1
	var args := OS.get_cmdline_user_args()
	var i := args.find("--bots-niveau")
	if i >= 0 and i + 1 < args.size():
		var choix := ["facile", "normal", "difficile"].find(args[i + 1])
		if choix >= 0:
			niveau = choix
	point_temoin = kart.position

func lire(delta: float) -> void:
	remettre_a_zero()
	if partie.phase != "en_cours" or kart.paralyse or kart.evanoui or kart.ordre >= 0:
		return
	if partie.course:
		var piste = partie.course.piste
		var distance: float = partie.course.abscisse_kart(kart)
		var variante: Node = partie.course.variante
		var vitesse := maxf(kart.vitesse_avant, 0)
		var avance := clampf(4.0 + vitesse * 0.22, 6.0, 12.0)
		var point: Vector3 = variante.cible_bot(kart.global_position, avance) if variante else piste.to_global(piste.curve.sample_baked(fposmod(distance + avance, piste.curve.get_baked_length())))
		var local := kart.to_local(point)
		if piste.gravite_piste:
			var repere: Transform3D = piste.global_transform * piste.repere(distance)
			var normale := repere.basis.y.normalized()
			var avant := (-kart.global_basis.z).slide(normale).normalized()
			var vers := (point - kart.global_position).slide(normale)
			local = Vector3(vers.dot(avant.cross(normale)), 0.0, -vers.dot(avant))
		var angle := atan2(local.x, -local.z)
		direction = clampf(angle * 2.4, -1.0, 1.0)
		# La cible s'éloigne à mesure que le kart accélère. Si elle sort du
		# virage possible à cette vitesse, freiner avant de saturer le volant.
		var rayon := avance / maxf(0.01, 2.0 * sin(minf(absf(angle), PI / 2)))
		var limite := rayon * deg_to_rad(kart.stats.braquage) * (0.76 - kart.stats.sous_virage * 0.6)
		gaz = clampf(limite / kart.stats.vitesse_max, 0.34, 0.9)
		if vitesse > maxf(limite + 1.0, kart.stats.vitesse_max * 0.36):
			gaz = 0
			frein = 1
		decision -= delta
		if decision <= 0:
			decision = REACTION[niveau]
			var arme: String = combat.etats[id].arme
			if not arme.is_empty() and partie.course.lignes[0].id != id and not kart.turbo_actif() and gaz >= 0.75 and absf(angle) < 0.18:
				objet_appui = arme != "Aspiration" or partie.course.rattrapage.cible(kart) != 0
			partie.course.ultis.decider_bot(id, kart)
		return
	if etat == Etat.RECUL:
		recul -= delta
		frein = 1
		direction = -1
		if recul <= 0:
			etat = Etat.CUBE
			decision = 0
		return
	decision -= delta
	if decision <= 0:
		decision = REACTION[niveau]
		decider()
	var local := kart.to_local(but)
	var angle := atan2(local.x, -local.z)
	direction = esquive if esquive != 0 else clampf(angle * 2, -1, 1)
	gaz = 0.38 if absf(angle) > 0.65 or esquive != 0 else 0.85
	observation += delta
	# Les tentatives successives doivent libérer le kart en moins de cinq
	# secondes, marche arrière comprise.
	if observation >= 1.1:
		if kart.position.distance_to(point_temoin) < 2:
			tentatives += 1
			if tentatives >= 3:
				for point: Marker3D in kart.get_tree().get_nodes_in_group("points_reapparition"):
					if partie._depart_libre(point):
						kart.reapparaitre(point.global_transform)
						break
				tentatives = 0
			else:
				etat = Etat.RECUL
				recul = 0.75
			if partie.journal:
				print("Dégagement ", kart.name, " ", "replacement" if tentatives == 0 else "recul")
		else:
			if tentatives > 0 and partie.journal:
				print("Dégagé ", kart.name)
			tentatives = 0
		observation = 0
		point_temoin = kart.position

func obstacle(vers: Vector3, roulable := false) -> bool:
	rayon_obstacle.from = kart.global_position + Vector3.UP * 0.6
	rayon_obstacle.to = vers + Vector3.UP * 0.6
	var touche := kart.get_world_3d().direct_space_state.intersect_ray(rayon_obstacle)
	# Une rampe se monte, elle ne s'esquive pas.
	return not touche.is_empty() and (not roulable or touche.normal.y < 0.7)

func decider() -> void:
	var venerarbre := partie.get_node("Venerarbre")
	var cible := false
	var position_cible := Vector3.ZERO
	var score := INF
	var derriere := false
	var proche := INF
	var adversaires := 0
	for autre: Kart in kart.get_parent().get_children():
		if autre == kart or not autre.visible or not partie.get_node("Admin").ciblable(int(str(autre.name))) or (partie.course and not partie.course.ciblable(int(str(autre.name)))):
			continue
		adversaires += 1
		var point: Vector3 = venerarbre.cible(int(str(autre.name)))
		var distance := kart.position.distance_to(point)
		proche = minf(proche, distance)
		if distance < 10 and kart.to_local(point).z > 0:
			derriere = true
		var pv: int = combat.etats.get(int(str(autre.name)), {}).get("pv", 100)
		var valeur := distance + pv * niveau * 0.07
		# Un obstacle peut seulement augmenter le coût de cette cible.
		if valeur >= score:
			continue
		if niveau > 0 and obstacle(point):
			valeur += 15 * niveau
		if valeur < score:
			score = valeur
			cible = true
			position_cible = point
	var arme: String = combat.etats[id].arme
	# Pendant la Sauce Lawin, le bot garde sa cible dans le jet au lieu de repartir aux cubes.
	etat = Etat.CUBE if arme.is_empty() and not pouvoirs.actif(id, "lawin") else Etat.CHASSE
	if cible:
		but = position_cible
		var relatif := kart.to_local(but)
		match arme:
			"Knacki froide", "Confiture de fraises", "Confiture de pommes":
				objet_appui = absf(atan2(relatif.x, -relatif.z)) < ANGLE_TIR[niveau] and not obstacle(but)
			"Mine glitch": objet_appui = derriere
			"Bouclier": objet_appui = proche < 16
			"Eau gazeuse à prouts": objet_appui = derriere or relatif.z < -2
			"Salve de pop-ups": objet_appui = true
			"Crâne FAAAH": objet_appui = proche < pouvoirs.RAYON_FAAAH * 0.8
			"Sauce Lawin": objet_appui = absf(relatif.x) < 1.5 and relatif.z < 0 and -relatif.z < pouvoirs.PORTEE_LAWIN * 0.8 and not obstacle(but)
			"Caca boudin": objet_appui = relatif.z < -pouvoirs.PORTEE_CACA_MIN and relatif.z > -pouvoirs.PORTEE_CACA_MAX and absf(relatif.x) < 6 and not obstacle(but)
		var type: String = pouvoirs.prochain.get(id, "")
		var portee_ok := true
		match type:
			"googoo": portee_ok = absf(relatif.x) < pouvoirs.RAYON_FLAQUE * .85 and absf(relatif.z) < pouvoirs.DEPOTS_VOMI[-1] + pouvoirs.RAYON_FLAQUE and not obstacle(but)
			"hmigo", "carbo": portee_ok = proche < 7
			"vinaigre": portee_ok = adversaires >= 2
			"dj_alpinus": portee_ok = proche < pouvoirs.RAYON_ONDE * .85
		if pouvoirs.secondes_recharge(id) == 0 and portee_ok:
			pouvoirs.activer_pour(id, relatif.z > 0)
	if etat == Etat.CUBE:
		var meilleur := INF
		for cube: Node3D in cubes.cubes.values():
			if cube.visible:
				var cout := kart.position.distance_to(cube.position)
				if cout < meilleur:
					but = cube.position
					meilleur = cout
	if venerarbre.arbre_visible and not venerarbre.possede(id) and preload("res://bots/venerarbre.gd").chercher(niveau, kart.position.distance_to(venerarbre.position_arbre)):
		but = venerarbre.position_arbre
	var arene := partie.get_node("Arene")
	if arene.has_method("contourner"):
		but = arene.contourner(kart.position, but)
	esquive = 0
	var longueur := clampf(absf(kart.vitesse_avant) * 0.35, 2.4, 6)
	if obstacle(kart.to_global(Vector3.FORWARD * longueur), true):
		esquive = -1 if obstacle(kart.to_global(Vector3(2, 0, -longueur)), true) else 1
	for effet: Dictionary in pouvoirs.effets.values():
		if effet.type in ["mine", "flaque"] and effet.source != id:
			var danger := kart.to_local(effet.position)
			if danger.z < 0 and danger.z > -6 and absf(danger.x) < 2.6:
				esquive = -1 if danger.x > 0 else 1
