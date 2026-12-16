extends Node3D

signal elimination(tireur: int, victime: int, verbe: String)
signal explosion(centre: Vector3) # Accroche audio.

const RAYON := 6.0
const CENTRE := 1.5
const VITESSE := 40.0
const DUREE := 3.0
const PROTECTION_MS := 2000
const Balayage := preload("res://partie/balayage.gd")
const RAYON_PROJECTILE := 0.12
const RETARD_VISEE := 0.08
const RECUL_VISEE_MAX := 2.0
var positions_precedentes := {}
var historiques := {}
const MORTS_DECOR := ["noyé", "jeté dans le vide"]
const ARMES := ["Knacki froide", "Eau gazeuse à prouts", "Salve de pop-ups", "Bouclier", "Mine glitch",
	"Confiture de fraises", "Confiture de pommes", "Crâne FAAAH", "Sauce Lawin", "Caca boudin", "Drone de combat"]
const POIDS := [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
## Identifiants courts des ARMES, dans le même ordre : options du serveur et icônes du HUD.
const IDS := ["knacki", "eau", "popups", "bouclier", "mine", "fraises", "pommes", "crane", "lawin", "caca", "drone"]
## Objets que les cubes peuvent donner, choisis à la création du serveur (tous par défaut).
var objets := _objets_autorises()
var hasard := RandomNumberGenerator.new()
@onready var pouvoirs := $"../Pouvoirs"
var dernier_coup_local := -1000

var etats := {}
var manche := 0
var roquettes := {}
var salves := {}
var charges := {}
var debut_visee := -1
var apercu: Node3D
var numero := 0
var tir_auto := "--tir-auto" in OS.get_cmdline_user_args()
var essai_cubes := "--essai-cubes" in OS.get_cmdline_user_args()
var essai_sans_arme := essai_cubes
var journal := "--journal" in OS.get_cmdline_user_args()
@onready var karts := $"../Karts"

static func _objets_autorises() -> Array[String]:
	var args := OS.get_cmdline_user_args()
	var option := args.find("--objets")
	var choisis: Array[String] = []
	if option >= 0 and option + 1 < args.size():
		for id in args[option + 1].split(","):
			if id in IDS and id not in choisis:
				choisis.append(id)
	if choisis.is_empty():
		choisis.assign(IDS)
	return choisis

static func degats(distance: float) -> int:
	return roundi(100 * clampf((RAYON - distance) / (RAYON - CENTRE), 0, 1))

func _etat_initial() -> Dictionary:
	return {"pv": 100, "arme": "", "eliminations": 0, "morts": 0, "protection": 0}

func vider_roquettes() -> void:
	var venerarbre := get_parent().get_node("Venerarbre")
	for n: int in roquettes.keys():
		retirer.rpc(n)

func reinitialiser() -> void:
	manche += 1
	charges.clear()
	annuler_visee()
	vider_roquettes()
	for id: int in etats:
		etats[id] = _etat_initial()
		publier(id)

func inscrire(id: int) -> void:
	etats[id] = _etat_initial()
	publier(id)
	if id < 0:
		return
	# Le nouveau joueur reçoit également les scores et les vies déjà en cours.
	for autre: int in etats:
		if autre != id:
			var restant := maxi(0, etats[autre].protection - Time.get_ticks_msec())
			recevoir_etat.rpc_id(id, autre, etats[autre], restant)

	for n: int in roquettes:
		var r: Dictionary = roquettes[n]
		creer_roquette.rpc_id(id, n, r.tireur, r.visuel.position, r.direction, r.salve)

func donner_arme(id: int) -> bool:
	if not multiplayer.is_server() or get_parent().phase == "scores" or not etats.has(id):
		return false
	if get_parent().course and (get_parent().course.speedrun or not get_parent().course.ciblable(id)):
		return false
	var etat: Dictionary = etats[id]
	if etat.pv <= 0 or not etat.arme.is_empty():
		return false
	if get_parent().course:
		var objets_course: RefCounted = get_parent().course.rattrapage
		if not objets_course or not objets_course.donner(id, etat):
			return false
		publier(id)
		return true
	var poids := PackedFloat32Array(POIDS)
	for i in IDS.size():
		if IDS[i] not in objets:
			poids[i] = 0.0
	var indice := hasard.rand_weighted(poids)
	var args := OS.get_cmdline_user_args()
	var option := args.find("--arme")
	if option >= 0 and option + 1 < args.size() and args[option + 1] in ARMES:
		etat.arme = args[option + 1]
	else:
		etat.arme = ARMES[indice]
	publier(id)
	return true

func publier(id: int) -> void:
	var restant := maxi(0, etats[id].protection - Time.get_ticks_msec())
	recevoir_etat.rpc(id, etats[id], restant)

@rpc("authority", "call_local", "reliable")
func recevoir_etat(id: int, etat: Dictionary, protection_ms: int) -> void:
	if not multiplayer.is_server():
		etats[id] = etat
		etat.protection = Time.get_ticks_msec() + protection_ms
	var kart := karts.get_node_or_null(str(id)) as Kart
	if kart:
		var ancien_pv: int = kart.get_meta("pv_affiches", etat.pv)
		kart.set_meta("pv_affiches", etat.pv)
		if etat.pv < ancien_pv:
			retour_degats(kart, ancien_pv - etat.pv, etat.pv == 0)
		elif ancien_pv == 0 and protection_ms > 0:
			pouvoirs.formes.lancer(self, "reapparition", kart.position,
				{"temporaire": true, "duree": .55, "rayon": 1.65})
		kart.visible = etat.pv > 0
		kart.collision_layer = (Kart.CALQUE_FANTOME if kart.fantome else 2) if kart.visible else 0
		kart.set_physics_process(kart.visible and kart.simule() and not kart.get_meta("venerarbre_actif", false))
		if kart.get_meta("venerarbre_actif", false):
			kart.collision_layer = 0
	var arme: String = "aucune" if etat.arme.is_empty() else etat.arme
	if kart and journal:
		print("État %s PV=%d éliminations=%d morts=%d arme=%s" % [kart.get_node("Pseudo").text,
				etat.pv, etat.eliminations, etat.morts, arme])
	if id == multiplayer.get_unique_id():
		if kart and essai_sans_arme and etat.arme.is_empty():
			essai_sans_arme = false
			demander_tir(kart)

func demander_tir(kart: Kart) -> void:
	var id := int(str(kart.name))
	if id == multiplayer.get_unique_id() and get_parent().commandes_locales_suspendues:
		return
	if pouvoirs.actif(id, "brouille"):
		return
	if etats.get(id, {}).get("arme", "") == "Caca boudin":
		if id < 0 and multiplayer.is_server():
			# Le bot vise sa cible avec la même plage de portée que les humains.
			var trajet: Vector3 = kart.commandes.but - kart.position
			trajet.y = 0
			var charge := inverse_lerp(pouvoirs.PORTEE_CACA_MIN, pouvoirs.PORTEE_CACA_MAX, trajet.length())
			_tirer(id, trajet, clampf(charge, 0, 1))
			return
		if debut_visee >= 0:
			return
		debut_visee = Time.get_ticks_msec()
		if multiplayer.is_server():
			_commencer_charge(id)
		else:
			commencer_charge.rpc_id(1)
		return
	if multiplayer.is_server():
		_tirer(id, direction_tir(kart))
		return
	tirer.rpc_id(1, direction_tir(kart))

## Avant du kart, ou arrière si le pilote humain vise derrière (stick droit
## ou flèche bas) au moment du tir, comme le pouvoir. Les bots tirent toujours devant eux.
func direction_tir(kart: Kart) -> Vector3:
	var arriere: bool = kart.commandes is PlayerKartInput and kart.commandes.vise_arriere()
	return kart.global_basis.z if arriere else -kart.global_basis.z

@rpc("any_peer", "reliable")
func commencer_charge() -> void:
	_commencer_charge(multiplayer.get_remote_sender_id())

func _commencer_charge(id: int) -> void:
	if multiplayer.is_server() and get_parent().phase == "en_cours" and etats.get(id, {}).get("arme", "") == "Caca boudin" and etats[id].pv > 0 and not pouvoirs.actif(id, "brouille"):
		charges[id] = Time.get_ticks_msec()

func annuler_visee() -> void:
	debut_visee = -1
	if is_instance_valid(apercu):
		apercu.queue_free()
	apercu = null

func actualiser_visee() -> void:
	if debut_visee < 0:
		return
	var id := multiplayer.get_unique_id()
	var joueur := karts.get_node_or_null(str(id)) as Kart
	if not joueur or get_parent().phase != "en_cours" or etats.get(id, {}).get("pv", 0) <= 0 or etats[id].arme != "Caca boudin" or pouvoirs.actif(id, "brouille") or joueur.paralyse or joueur.evanoui or joueur.course_bloquee:
		annuler_visee()
		return
	if not Input.is_action_pressed("p1_objet"):
		annuler_visee()
		if multiplayer.is_server():
			_tirer(id, direction_tir(joueur))
		else:
			tirer.rpc_id(1, direction_tir(joueur))
		return
	# Cet aperçu reste local : aucun RPC ne le crée chez les autres pilotes.
	if DisplayServer.get_name() != "headless":
		if not is_instance_valid(apercu):
			apercu = preload("res://effets/visee_caca.gd").new()
			add_child(apercu)
		var charge := clampf((Time.get_ticks_msec() - debut_visee) / (pouvoirs.CHARGE_CACA * 1000), 0, 1)
		apercu.actualiser(joueur.position + Vector3.UP * pouvoirs.HAUTEUR_MORTIER,
			pouvoirs.cibles_mortier(joueur, direction_tir(joueur), charge), pouvoirs.RAYON_CACA)

@rpc("any_peer", "reliable")
func tirer(direction: Vector3) -> void:
	_tirer(multiplayer.get_remote_sender_id(), direction)

func _tirer(id: int, direction: Vector3, charge_bot := -1.0, force_dj := false) -> void:
	if get_parent().get_node("Venerarbre").est_actif(id):
		return
	if not multiplayer.is_server() or get_parent().phase == "scores":
		return
	if not etats.has(id) or (get_parent().course and not get_parent().course.ciblable(id)):
		return
	if pouvoirs.actif(id, "frappe"):
		return
	# Le pilote touché par DJ Alpinus danse : il ne peut pas tirer.
	if pouvoirs.actif(id, "brouille") and not force_dj:
		if journal:
			print("Tir refusé pendant le brouillage")
		return
	var e: Dictionary = etats[id]
	var kart := karts.get_node(str(id)) as Kart
	if e.pv <= 0:
		return
	if e.arme.is_empty():
		if journal:
			print("Tir refusé pour %s (aucune arme)" % kart.get_node("Pseudo").text)
		return
	if get_parent().course:
		if get_parent().course.rattrapage:
			get_parent().course.rattrapage.utiliser(id, kart, e)
		return
	if not direction.is_finite() or direction.is_zero_approx():
		return
	# En roulant, les arrondis déforment peu à peu l'orientation du kart :
	# exiger une longueur de 1 bloquait l'objet jusqu'à la réapparition.
	direction = direction.normalized()
	var arme: String = e.arme
	if arme != ARMES[0]:
		# Le serveur mesure lui-même le maintien, le client ne fournit pas de portée.
		var charge := clampf((Time.get_ticks_msec() - int(charges.get(id, Time.get_ticks_msec()))) / (pouvoirs.CHARGE_CACA * 1000), 0, 1)
		if (id < 0 or force_dj) and charge_bot >= 0:
			charge = charge_bot
		charges.erase(id)
		if pouvoirs.objet(id, arme, 1.0, direction, charge):
			e.arme = ""
			publier(id)
		return
	e.arme = ""
	publier(id)
	var salve := numero + 1
	var haut := kart.haut_effets()
	var cote := direction.cross(haut).normalized()
	var centre := kart.position + haut * .42
	for decalage in [-.85, 0.0, .85]:
		var origine: Vector3 = centre + cote * decalage
		var mur := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(centre, origine, 1)) if decalage != 0 else {}
		if not mur.is_empty():
			origine = mur.position - cote * signf(decalage) * .03
		numero += 1
		creer_roquette.rpc(numero, id, origine, direction, salve)
	print("Roquette créée par ", kart.get_node("Pseudo").text)

@rpc("authority", "call_local", "reliable")
func creer_roquette(n: int, id: int, origine: Vector3, direction: Vector3, salve := 0) -> void:
	if salve == 0:
		salve = n
	if not salves.has(salve):
		salves[salve] = {}
	var visuel: Node3D = pouvoirs.formes.lancer(self, "knacki", origine,
		{"duree": DUREE, "orientation": Basis(Quaternion(Vector3.UP, direction))})
	roquettes[n] = {"visuel": visuel, "direction": direction, "tireur": id, "age": 0.0, "salve": salve, "touches": salves[salve]}

func _physics_process(delta: float) -> void:
	actualiser_visee()
	if multiplayer.is_server():
		for id: int in charges.keys():
			if not etats.has(id) or etats[id].pv <= 0 or etats[id].arme != "Caca boudin" or get_parent().phase != "en_cours" or pouvoirs.actif(id, "brouille") or pouvoirs.actif(id, "paralyse") or pouvoirs.actif(id, "evanoui"):
				charges.erase(id)
	for kart: Kart in karts.get_children():
		var id := int(str(kart.name))
		if etats.has(id):
			var restant := int(etats[id].protection) - Time.get_ticks_msec()
			var pivot := kart.get_node("KartRig") as Node3D
			pivot.visible = not pouvoirs.actif(id, "carbo") and (restant <= 0 or (restant / 120) % 2 == 0)
			# Le serveur dédié retire le script du pivot : seuls les clients font danser le modèle.
			if pivot is KartRig:
				(pivot as KartRig).danse = pouvoirs.actif(id, "brouille") or pouvoirs.actif(id, "danse")
	if tir_auto and karts.get_child_count() == 2:
		var id := multiplayer.get_unique_id()
		var kart := karts.get_node_or_null(str(id)) as Kart
		var arme: String = etats.get(id, {}).get("arme", "")
		# L'essai traverse Cube2 avec une arme déjà chargée avant de la tirer.
		var cube2 := get_node("../Cubes").cubes.get(&"Cube2") as Node3D if essai_cubes else null
		if kart and not arme.is_empty() and (cube2 == null or kart.position.z < cube2.position.z - 5.0):
			tir_auto = false
			demander_tir(kart)
	var venerarbre := get_parent().get_node("Venerarbre")
	for n: int in roquettes.keys():
		var r: Dictionary = roquettes[n]
		var visuel: Node3D = r.visuel
		var fin: Vector3 = visuel.position + r.direction * VITESSE * delta
		if multiplayer.is_server():
			var exclusions: Array[RID] = []
			var tireur := karts.get_node_or_null(str(r.tireur)) as Kart
			if tireur and r.age < 0.1:
				exclusions.append(tireur.get_rid())
			var impact := Balayage.impact(get_world_3d().direct_space_state,
				visuel.position, fin, RAYON_PROJECTILE, exclusions)
			# Le serveur conserve la position brute des karts. Le mouvement relatif
			# couvre aussi leur déplacement entre deux réceptions, sans rewind libre.
			var bout: Vector3 = impact.get("position", fin)
			for cible: Kart in karts.get_children():
				if cible.fantome or not cible.visible or (cible == tireur and r.age < 0.1):
					continue
				var cible_id := int(str(cible.name))
				if venerarbre.est_actif(cible_id):
					# La capsule physique est déjà balayée par le projectile.
					continue
				var centre: Vector3 = venerarbre.cible_a_hauteur(cible_id, 0.42)
				var avant: Vector3 = positions_precedentes.get(cible.name, centre)
				var touche := Balayage.croise(visuel.position, bout, avant, centre, 0.42 + RAYON_PROJECTILE)
				var contact := centre
				if not touche and tireur and not tireur.is_multiplayer_authority():
					# Petit recul de vue décidé par le serveur, sans timestamp client.
					# Le mur déjà trouvé borne aussi ce trajet compensé.
					contact = position_visee(cible.name, centre)
					touche = Balayage.croise(visuel.position, bout, contact, contact, 0.42 + RAYON_PROJECTILE)
				if touche:
					var point := Geometry3D.get_closest_point_to_segment(contact, visuel.position, bout)
					impact = {"position": point}
					bout = point
			if not impact.is_empty() or r.age >= DUREE:
				retirer.rpc(n)
				if not impact.is_empty():
					exploser(impact.position, r.tireur, r.touches)
				continue
		visuel.position = fin
		r.age += delta
	if multiplayer.is_server():
		positions_precedentes.clear()
		for kart: Kart in karts.get_children():
			var centre: Vector3 = venerarbre.cible_a_hauteur(int(str(kart.name)), 0.42)
			positions_precedentes[kart.name] = centre
			var histoire: Array = historiques.get_or_add(kart.name, [])
			histoire.append([Engine.get_physics_frames() / float(Engine.physics_ticks_per_second), centre])
			if histoire.size() > 16:
				histoire.pop_front()

func position_visee(id: StringName, actuelle: Vector3) -> Vector3:
	var temps := Engine.get_physics_frames() / float(Engine.physics_ticks_per_second) - RETARD_VISEE
	var histoire: Array = historiques.get(id, [])
	for i in range(1, histoire.size()):
		var a: Array = histoire[i - 1]
		var b: Array = histoire[i]
		if temps >= float(a[0]) and temps <= float(b[0]):
			var ancienne: Vector3 = (a[1] as Vector3).lerp(b[1], (temps - a[0]) / (b[0] - a[0]))
			return actuelle + (ancienne - actuelle).limit_length(RECUL_VISEE_MAX)
	return actuelle

@rpc("authority", "call_local", "reliable")
func retirer(n: int) -> void:
	if roquettes.has(n):
		var salve: int = roquettes[n].salve
		pouvoirs.formes.arreter(roquettes[n].visuel)
		roquettes.erase(n)
		if not roquettes.values().any(func(r): return r.salve == salve):
			salves.erase(salve)

func exploser(centre: Vector3, tireur: int, touches: Dictionary = {}) -> void:
	print("Explosion de la Knacki")
	effet.rpc(centre)
	for kart: Kart in karts.get_children():
		var id := int(str(kart.name))
		if not etats.has(id):
			continue
		var distance: float = get_parent().get_node("Venerarbre").distance_projectile(id, centre, centre, 0.42)
		var perte := degats(distance)
		if perte > 0 and not touches.has(id):
			# Le bouclier et la protection absorbent aussi toute la salve.
			touches[id] = true
			if pouvoirs.vulnerable(id):
				blesser(id, tireur, perte, "knacké", (kart.position - centre).normalized() * 3 + kart.haut_effets() * 4)

func blesser(id: int, tireur: int, perte: int, verbe: String, poussee := Vector3.ZERO, decor := false) -> void:
	if not multiplayer.is_server() or get_parent().get_node("Admin").protege(id):
		return
	if not decor and pouvoirs.actif(id, "frappe"):
		return
	if get_parent().course and not get_parent().course.ciblable(id):
		return
	if get_parent().course and not decor:
		get_parent().course.voler_aura(tireur, id)
	var e: Dictionary = etats[id]
	var kart := karts.get_node(str(id)) as Kart
	if get_parent().course and perte < e.pv:
		# En course, les PV ne baissent pas : le coup paralyse le kart en proportion,
		# 100 PV valant l'arrêt d'une destruction (--arret).
		paralyser_course(id, tireur, perte)
		if poussee != Vector3.ZERO and not get_parent().get_node("Venerarbre").est_actif(id):
			if kart.is_multiplayer_authority():
				kart.pousser(poussee)
			else:
				pousser.rpc_id(id, poussee)
		return
	e.pv = maxi(0, e.pv - perte)
	print("PV %s %d" % [kart.get_node("Pseudo").text, e.pv])
	if e.pv == 0:
		get_parent().get_node("Venerarbre").terminer(id)
		charges.erase(id)
		pouvoirs.nettoyer(id, true)
		e.arme = ""
		if get_parent().course:
			effet.rpc(kart.position, true)
			var course = get_parent().course
			course.pilotes[id].gel = Time.get_ticks_msec() + course.gel_ms
			e.pv = 100
			course.publier()
			publier(id)
			return
		if get_parent().phase == "en_cours":
			e.morts += 1
			if tireur != id and etats.has(tireur):
				etats[tireur].eliminations += 1
				publier(tireur)
			if etats.has(tireur):
				annoncer.rpc(tireur, id, verbe)
		reapparition(id, manche)
	elif poussee != Vector3.ZERO and not get_parent().get_node("Venerarbre").est_actif(id):
		if kart.is_multiplayer_authority():
			kart.pousser(poussee)
		else:
			pousser.rpc_id(id, poussee)
	publier(id)

## Les malus s'ajoutent à la paralysie en cours sans dépasser l'arrêt d'une
## destruction, sauf si l'effet d'origine (bras, Carbo) dure déjà plus.
func paralyser_course(id: int, tireur: int, perte: int) -> void:
	var arret: float = get_parent().course.gel_ms / 1000.0
	var restant := 0.0
	for n: int in pouvoirs.effets:
		var effet: Dictionary = pouvoirs.effets[n]
		if effet.type == "paralyse" and effet.cible == id:
			restant = maxf(restant, effet.restant)
	var duree := maxf(restant, minf(restant + arret * perte / 100.0, arret))
	if duree > restant:
		pouvoirs.ajouter("paralyse", tireur, id, pouvoirs.position_cible(id), Vector3.ZERO, duree)

## Noyade ou chute, à appeler là où le kart est piloté : sa position y est exacte.
func tuer_par_decor(kart: Kart, verbe: String) -> void:
	if multiplayer.is_server():
		_tuer_par_decor.call_deferred(int(str(kart.name)), verbe)
	else:
		signaler_mort_decor.rpc_id(1, verbe)

@rpc("any_peer", "reliable")
func signaler_mort_decor(verbe: String) -> void:
	if multiplayer.is_server() and verbe in MORTS_DECOR:
		_tuer_par_decor(multiplayer.get_remote_sender_id(), verbe)

func _tuer_par_decor(id: int, verbe: String) -> void:
	if multiplayer.is_server() and get_parent().get_node("Admin").protege(id):
		get_parent().get_node("Venerarbre").terminer(id)
		for point in get_tree().get_nodes_in_group("points_reapparition"):
			if get_parent()._depart_libre(point):
				pouvoirs.annuler_frappe(id)
				teleporter.rpc(id, point.global_transform)
				return
		var kart := karts.get_node_or_null(str(id)) as Kart
		if kart and kart.has_meta("apparition_sure"):
			pouvoirs.annuler_frappe(id)
			teleporter.rpc(id, kart.get_meta("apparition_sure"))
		return
	if etats.has(id) and etats[id].pv > 0:
		blesser(id, id, etats[id].pv, verbe, Vector3.ZERO, true)

@rpc("authority", "reliable")
func pousser(impulsion: Vector3) -> void:
	var kart := karts.get_node(str(multiplayer.get_unique_id())) as Kart
	kart.pousser(impulsion)

func rebond_bouclier(id: int, normale: Vector3, vitesse: float) -> void:
	if not multiplayer.is_server():
		return
	var kart := karts.get_node(str(id)) as Kart
	if kart.is_multiplayer_authority():
		kart.rebondir(normale, vitesse)
	else:
		recevoir_rebond_bouclier.rpc_id(id, normale, vitesse)

@rpc("authority", "reliable")
func recevoir_rebond_bouclier(normale: Vector3, vitesse: float) -> void:
	var kart := karts.get_node_or_null(str(multiplayer.get_unique_id())) as Kart
	if kart:
		kart.rebondir(normale, vitesse)

@rpc("authority", "call_local", "reliable")
func annoncer(tireur: int, victime: int, verbe: String) -> void:
	elimination.emit(tireur, victime, verbe)

@rpc("authority", "call_local", "reliable")
func effet(centre: Vector3, arret_course := false) -> void:
	explosion.emit(centre)
	if DisplayServer.get_name() == "headless":
		return
	if arret_course:
		pouvoirs.formes.lancer(self, "elimination", centre + Vector3.UP * .32,
			{"temporaire": true, "duree": .68, "rayon": 2.8})
		return
	var requete := PhysicsRayQueryParameters3D.create(centre + Vector3.UP, centre + Vector3.DOWN * 12.0, 1)
	var surface := get_world_3d().direct_space_state.intersect_ray(requete)
	var sol: Vector3 = surface.get("position", centre - Vector3.UP * .32)
	pouvoirs.formes.lancer(self, "explosion", centre,
		{"temporaire": true, "duree": .65, "rayon": RAYON, "hauteur_onde": sol.y - centre.y + .05})

func retour_degats(kart: Kart, perte: int, mort: bool) -> void:
	pouvoirs.formes.lancer(self, "degats", kart.position,
		{"temporaire": true, "duree": .72, "texte": "−%d" % perte})
	if mort:
		pouvoirs.formes.lancer(self, "elimination", kart.position + Vector3.UP * .32,
			{"temporaire": true, "duree": .68, "rayon": 2.8})
	# En local, les bots appartiennent aussi à notre pair : seul notre kart fait rougir l'écran.
	if int(str(kart.name)) == multiplayer.get_unique_id():
		dernier_coup_local = -1000 if mort else Time.get_ticks_msec()
		secouer_camera(kart, .24 if mort else .19)

func secouer_camera(kart: Kart, force: float) -> void:
	var camera := get_viewport().get_camera_3d() as KartCamera
	if camera and camera.cible == kart:
		camera.secouer(force)

func reapparition(id: int, manche_mort: int) -> void:
	await get_tree().create_timer(3.0, false).timeout
	while manche_mort == manche and etats.has(id):
		var points := get_tree().get_nodes_in_group("points_reapparition")
		points.shuffle()
		for point: Marker3D in points:
			if not get_parent()._depart_libre(point):
				continue
			teleporter.rpc(id, point.global_transform)
			etats[id].pv = 100
			etats[id].protection = Time.get_ticks_msec() + PROTECTION_MS
			publier(id)
			print("Réapparition %s PV 100" % karts.get_node(str(id)).get_node("Pseudo").text)
			return
		await get_tree().create_timer(0.2, false).timeout

@rpc("authority", "call_local", "reliable")
func teleporter(id: int, point: Transform3D) -> void:
	var kart := karts.get_node(str(id)) as Kart
	kart.reapparaitre(point)
	positions_precedentes.erase(kart.name)
	historiques.erase(kart.name)
	kart.get_node("Synchronisation").reinitialiser(point)
