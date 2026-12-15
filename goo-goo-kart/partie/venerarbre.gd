extends Node3D

signal charge_ramassee(position: Vector3)
signal tir_effectue(id: int)

const Bot := preload("res://bots/venerarbre.gd")
var cerveaux: Dictionary = {}
var attente_activation: Dictionary = {}

const Personnage := preload("res://partie/personnage_venerarbre.gd")
const Volumes := preload("res://partie/volumes_venerarbre.gd")
const ANGLE_AIDE := deg_to_rad(1.75)
const PILOTES := preload("res://karts/pilotes.gd")
const DUREE := 15.0
const RETOUR := 60.0
const DEGATS := 8
const CADENCE := 0.1
const PORTEE := 80.0
const LOT_MAX := 32
var commandes_en_attente: Dictionary = {}
var commande_locale := {"marche": Vector2.ZERO, "lacet": 0.0, "tangage": 0.0, "tir": false, "vise": false, "course": false, "saut": false}
var age_commande_locale := 1.0
var publication_entrees := 0.0
var charges: Dictionary = {}
var actifs: Dictionary = {}
var personnages: Dictionary = {}
var position_arbre := Vector3.ZERO
var arbre_visible := false
var retour := 0.0
var dernier_spot: Node3D
var historiques: Dictionary = {}
var horloge := 0.0
var publication := 0.0
var revision := 0
var visuel_arbre: Node3D
var controle: Node
var debug_volumes: Node3D
@onready var partie := get_parent()
@onready var combat := partie.get_node("Combat")
@onready var karts := partie.get_node("Karts")

func niveau_bot(id: int) -> int:
	var kart = karts.get_node_or_null(str(id))
	return clampi(kart.commandes.niveau, 0, 2) if kart and kart.commandes else 1

func _ready() -> void:
	add_to_group("venerarbre")
	if OS.is_debug_build() and "--debug-volumes-venerarbre" in OS.get_cmdline_user_args():
		debug_volumes = load("res://effets/debug_volumes_venerarbre.gd").new()
		add_child(debug_volumes)
	if DisplayServer.get_name() != "headless" and not OS.has_feature("dedicated_server") and ResourceLoader.exists("res://effets/apparition_venerarbre.gd"):
		visuel_arbre = load("res://effets/apparition_venerarbre.gd").new()
		add_child(visuel_arbre)

func possede(id: int) -> bool:
	return charges.get(id, false)

func est_actif(id: int) -> bool:
	return actifs.has(id)

func secondes_restantes(id: int) -> float:
	return maxf(0, actifs.get(id, {}).get("restant", 0.0))

func cible(id: int) -> Vector3:
	if personnages.has(id):
		return personnages[id].position
	var kart = karts.get_node_or_null(str(id))
	return kart.position if kart else Vector3.ZERO

func cible_a_hauteur(id: int, hauteur: float) -> Vector3:
	var kart := karts.get_node_or_null(str(id)) as Kart
	var haut := kart.haut_effets() if kart and not est_actif(id) else Vector3.UP
	return cible(id) + haut * hauteur

func distance_projectile(id: int, depart: Vector3, fin: Vector3, hauteur_kart: float) -> float:
	if not est_actif(id):
		var centre := cible_a_hauteur(id, hauteur_kart)
		return Geometry3D.get_closest_point_to_segment(centre, depart, fin).distance_to(centre)
	var pieds := cible(id)
	var points := Geometry3D.get_closest_points_between_segments(depart, fin,
		pieds + Vector3.UP * Personnage.RAYON, pieds + Vector3.UP * (Personnage.HAUTEUR - Personnage.RAYON))
	return maxf(0.0, points[0].distance_to(points[1]) - Personnage.RAYON)

func heurter_pieton(id: int, p: Personnage, delta: float) -> void:
	if horloge < actifs[id].get("prochain_choc", 0.0):
		return
	for kart: Kart in karts.get_children():
		var autre := int(str(kart.name))
		if autre == id or est_actif(autre) or not vivant(autre):
			continue
		var poses: Array = historiques.get(autre, [])
		if poses.is_empty():
			continue
		var avant: Vector3 = poses.back()[1]
		var ecart := kart.position - avant
		var vitesse := Vector2(ecart.x, ecart.z).length() / delta
		if ecart.length() > 8.0 or vitesse < 4.0:
			continue
		var centre := kart.position + Vector3.UP * 0.45
		if distance_projectile(id, avant + Vector3.UP * 0.45, centre, 0.0) > 0.75:
			continue
		var direction := Vector3(ecart.x, 0, ecart.z).normalized()
		p.recul = direction * clampf(vitesse * 0.65, 5.0, 15.0)
		p.velocity.y = maxf(p.velocity.y, 3.8)
		actifs[id].prochain_choc = horloge + 0.45
		return

func vivant(id: int) -> bool:
	return combat.etats.get(id, {}).get("pv", 0) > 0

func choisir_arbre() -> void:
	var spots := get_tree().get_nodes_in_group("emplacements_venerarbre")
	if spots.size() > 1:
		spots.erase(dernier_spot)
	if spots.is_empty():
		return
	dernier_spot = spots.pick_random()
	position_arbre = dernier_spot.global_position
	arbre_visible = true
	publier()

func collecter(id: int) -> bool:
	if not arbre_visible or possede(id) or est_actif(id) or not vivant(id):
		return false
	charges[id] = true
	charge_ramassee.emit(position_arbre)
	if id < 0:
		attente_activation[id] = Bot.ACTIVATION[niveau_bot(id)]
	arbre_visible = false
	retour = RETOUR
	publier()
	return true

func demander_activation() -> void:
	if multiplayer.is_server():
		activer(multiplayer.get_unique_id())
	else:
		activation.rpc_id(1)

@rpc("any_peer", "reliable")
func activation() -> void:
	if multiplayer.is_server():
		activer(multiplayer.get_remote_sender_id())

func usage_admin(id: int) -> bool:
	var admin := partie.get_node("Admin")
	return admin.autorises.has(id) or (id == 1 and not partie.serveur)

func activer(id: int) -> void:
	if not multiplayer.is_server() or (not usage_admin(id) and (partie.course != null or partie.phase != "en_cours")) or not possede(id) or not vivant(id) or est_actif(id):
		return
	var kart = karts.get_node_or_null(str(id))
	if not kart:
		return
	# Compatible avec les karts immobilisés par une frappe aérienne.
	if "frappe_immobile" in kart and kart.get("frappe_immobile"):
		return
	var depart := emplacement_pieton(kart)
	if not depart.is_finite():
		return
	charges.erase(id)
	attente_activation.erase(id)
	combat.annuler_visee()
	actifs[id] = {"restant": DUREE, "parking": kart.transform, "position": depart, "marche": Vector2.ZERO, "lacet": kart.rotation.y, "tangage": 0.0, "tir": false, "vise": false, "course": false, "saut": false, "prochain_tir": horloge, "entree": -1.0, "numero": 0, "vitesse": Vector3.ZERO, "instant": horloge, "session": revision + 1}
	publier()

func emplacement_pieton(kart: Kart) -> Vector3:
	var espace := get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.75
	capsule.radius = 0.35
	var requete := PhysicsShapeQueryParameters3D.new()
	requete.shape = capsule
	requete.collision_mask = 1
	for cote: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var point: Vector3 = kart.position + kart.basis * cote * 1.5
		var sol := espace.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP, point + Vector3.DOWN * 2, 1))
		if sol.is_empty() or sol.normal.y < 0.6:
			continue
		point = sol.position + Vector3.UP * 0.05
		requete.transform.origin = point + Vector3.UP * 0.875
		if not espace.intersect_shape(requete, 1).is_empty():
			continue
		# Aucun mur entre le kart et le départ retenu.
		var mur := espace.intersect_ray(PhysicsRayQueryParameters3D.create(kart.position + Vector3.UP * 0.9, point + Vector3.UP * 0.9, 1))
		if mur.is_empty():
			return point
	return Vector3.INF

func commander_local(marche: Vector2, lacet: float, tangage: float, tir: bool, vise: bool, course := false, saut := false) -> void:
	if multiplayer.is_server():
		commander(multiplayer.get_unique_id(), marche, lacet, tangage, tir, vise, course, saut)
	else:
		commande_locale = {"marche": marche.limit_length(), "lacet": lacet, "tangage": tangage, "tir": tir, "vise": vise, "course": course, "saut": saut}
		age_commande_locale = 0.0

@rpc("any_peer", "unreliable_ordered")
func entrees(lot: Array, session: int) -> void:
	if multiplayer.is_server():
		recevoir_commandes(multiplayer.get_remote_sender_id(), lot, session)

func recevoir_commandes(id: int, lot: Array, session: int) -> void:
	if not est_actif(id) or session != actifs[id].session or lot.is_empty() or lot.size() > LOT_MAX:
		return
	var e: Dictionary = actifs[id]
	var attente: Dictionary = commandes_en_attente.get_or_add(id, {})
	for valeur: Variant in lot:
		if not valeur is Dictionary:
			continue
		var c: Dictionary = valeur
		if (not c.get("numero") is int or not c.get("marche") is Vector2
			or not c.get("lacet") is float or not c.get("tangage") is float
			or not c.get("tir") is bool or not c.get("vise") is bool
			or not c.get("aide", true) is bool or not c.get("course", false) is bool or not c.get("saut", false) is bool):
			continue
		# Ni position ni durée fournies par le client : un seul pas serveur par tick.
		if c.numero <= e.numero or c.numero >= 2147483647 or not c.marche.is_finite() or not is_finite(c.lacet) or not is_finite(c.tangage):
			continue
		if not attente.has(c.numero) and attente.size() < Personnage.HISTORIQUE_MAX:
			attente[c.numero] = {"aide": c.get("aide", true), "marche": c.marche.limit_length(), "lacet": wrapf(c.lacet, -PI, PI), "tangage": clampf(c.tangage, -1.45, 1.45), "tir": c.tir, "vise": c.vise, "course": c.get("course", false), "saut": c.get("saut", false)}
			e.entree = horloge

func consommer_commande(id: int) -> bool:
	var attente: Dictionary = commandes_en_attente.get(id, {})
	if attente.is_empty():
		return false
	var numeros := attente.keys()
	numeros.sort()
	var numero: int = numeros[0]
	var c: Dictionary = attente[numero]
	attente.erase(numero)
	var e: Dictionary = actifs[id]
	e.numero = numero
	for cle: String in c:
		e[cle] = c[cle]
	return true

@rpc("any_peer", "unreliable_ordered")
func entree(marche: Vector2, lacet: float, tangage: float, tir: bool, vise: bool) -> void:
	if multiplayer.is_server():
		commander(multiplayer.get_remote_sender_id(), marche, lacet, tangage, tir, vise)

func commander(id: int, marche: Vector2, lacet: float, tangage: float, tir: bool, vise: bool, course := false, saut := false) -> void:
	if not est_actif(id) or not marche.is_finite() or not is_finite(lacet) or not is_finite(tangage):
		return
	var e: Dictionary = actifs[id]
	if horloge - e.entree < 0.025:
		return
	e.entree = horloge
	e.marche = marche.limit_length()
	e.lacet = wrapf(lacet, -PI, PI)
	e.tangage = clampf(tangage, -1.45, 1.45)
	e.tir = tir
	e.vise = vise
	e.course = course
	e.saut = saut

func terminer(id: int) -> void:
	if not est_actif(id):
		return
	var parking: Transform3D = actifs[id].parking
	actifs.erase(id)
	cerveaux.erase(id)
	commandes_en_attente.erase(id)
	if karts.has_node(str(id)):
		combat.teleporter.rpc(id, parking)
	publier()

func reinitialiser() -> void:
	for id: int in actifs.keys():
		terminer(id)
	charges.clear()
	attente_activation.clear()
	cerveaux.clear()
	historiques.clear()
	arbre_visible = false
	retour = 0
	publier()

func publier() -> void:
	revision += 1
	appliquer(charges, actifs, position_arbre, arbre_visible)
	for id in multiplayer.get_peers():
		synchroniser(id)

func etats_pour(id: int) -> Dictionary:
	if not actifs.has(id):
		return actifs
	# Le propriétaire reçoit la pose de sa capsule et son acquittement.
	# Les angles de regard servent seulement aux représentations distantes.
	var etats := actifs.duplicate()
	var local: Dictionary = actifs[id].duplicate()
	local.erase("lacet")
	local.erase("tangage")
	etats[id] = local
	return etats

func synchroniser(id: int) -> void:
	if id != multiplayer.get_unique_id():
		recevoir.rpc_id(id, charges, etats_pour(id), position_arbre, arbre_visible, revision)

@rpc("authority", "reliable")
func recevoir(stock: Dictionary, etats: Dictionary, arbre: Vector3, present: bool, version := 0) -> void:
	if version < revision:
		return
	revision = version
	if arbre_visible and not present and stock.size() > charges.size():
		charge_ramassee.emit(arbre)
	appliquer(stock, etats, arbre, present)

@rpc("authority", "unreliable_ordered")
func mouvement(etats: Dictionary, version: int) -> void:
	if version != revision:
		return
	appliquer(charges, etats, position_arbre, arbre_visible)

func _fin_visuel(id: int, visuel: Node3D) -> void:
	# La fin du bonus précède l'état de combat sur le canal fiable.
	# Ne garder que le dessin, hors de la capsule, le temps de recevoir les PV.
	visuel.reparent(self)
	if not multiplayer.is_server() and vivant(id):
		var limite := Time.get_ticks_msec() + 150
		while vivant(id) and Time.get_ticks_msec() < limite:
			await get_tree().process_frame
			if not is_instance_valid(visuel):
				return
			if vivant(id):
				visuel.hide()
	if combat.etats.get(id, {}).get("pv", -1) == 0:
		visuel.show()
		visuel.mourir()
	else:
		visuel.queue_free()

func appliquer(stock: Dictionary, etats: Dictionary, arbre: Vector3, present: bool) -> void:
	charges = stock
	actifs = etats
	position_arbre = arbre
	arbre_visible = present
	for id: int in personnages.keys():
		if not actifs.has(id):
			var dessin: Node3D = personnages[id].visuel
			if id != multiplayer.get_unique_id() and dessin.has_method("mourir"):
				_fin_visuel(id, dessin)
			personnages[id].queue_free()
			personnages.erase(id)
			if id == multiplayer.get_unique_id():
				commande_locale.marche = Vector2.ZERO
				commande_locale.tir = false
				commande_locale.course = false
				commande_locale.saut = false
				age_commande_locale = 1.0
	for id: int in actifs:
		var nouveau := not personnages.has(id)
		if not personnages.has(id):
			var p := Personnage.new()
			p.name = "Pilote" + str(id)
			add_child(p)
			personnages[id] = p
			var kart = karts.get_node_or_null(str(id))
			if p.visuel.has_method("configurer") and kart:
				var pilote: StringName = pilote_cible(id)
				var indice := 0
				for i in PILOTES.FICHES.size():
					if PILOTES.FICHES[i].id == pilote:
						indice = i
				p.visuel.configurer(indice)
		if nouveau or multiplayer.is_server():
			personnages[id].position = actifs[id].position
			if not multiplayer.is_server() and id == multiplayer.get_unique_id():
				# Premier pas prédit, même si la physique précède la création de la caméra.
				var parking: Transform3D = actifs[id].parking
				personnages[id].lacet = parking.basis.get_euler().y
				commander_local(Vector2.ZERO, personnages[id].lacet, 0.0, false, false)
			else:
				personnages[id].lacet = actifs[id].lacet
				personnages[id].tangage = actifs[id].tangage
			if nouveau:
				personnages[id].reset_physics_interpolation()
		if not multiplayer.is_server():
			personnages[id].recevoir_pose(actifs[id], id == multiplayer.get_unique_id(), horloge)
	for kart: Kart in karts.get_children():
		var id := int(str(kart.name))
		var avant: bool = kart.get_meta("venerarbre_actif", false)
		var pilote_assis := kart.get_node_or_null("KartRig/Modele/Body/Driver") as Node3D
		# Le modèle est choisi dynamiquement par KartRig.
		var rig := kart.get_node_or_null("KartRig")
		if rig is KartRig and rig.modele:
			pilote_assis = rig.modele.get_node_or_null("Body/Driver") as Node3D
		if pilote_assis:
			pilote_assis.visible = not est_actif(id)
		if avant != est_actif(id) and DisplayServer.get_name() != "headless" and not OS.has_feature("dedicated_server"):
			partie.get_node("Pouvoirs").formes.lancer(self, "reapparition", cible(id), {"temporaire": true, "duree": 0.4, "rayon": 1.0})
		kart.set_meta("venerarbre_actif", est_actif(id))
		if est_actif(id):
			kart.transform = actifs[id].parking
			kart.velocity = Vector3.ZERO
			kart.collision_layer = 0
			kart.set_physics_process(false)
		else:
			kart.collision_layer = 2 if vivant(id) else 0
			# En Course, le client prédit son kart même si le serveur en a l’autorité.
			kart.set_physics_process(vivant(id) and kart.simule())

func orientation(id: int) -> Basis:
	var kart := karts.get_node_or_null(str(id)) as Kart
	return kart.basis.orthonormalized() if kart and not est_actif(id) else Basis.IDENTITY

func pose_cible(id: int, compenser: bool) -> Transform3D:
	var actuelle := Transform3D(orientation(id), cible(id))
	if not compenser:
		return actuelle
	var histoire: Array = historiques.get(id, [])
	var apres := actuelle
	var temps := horloge
	for i in range(histoire.size() - 1, -1, -1):
		var pose: Array = histoire[i]
		if pose[3] != est_actif(id):
			break
		var avant := Transform3D(pose[2], pose[1])
		if pose[0] <= horloge - .08:
			var fraction := inverse_lerp(pose[0], temps, horloge - .08)
			var vue := avant.interpolate_with(apres, fraction)
			vue.origin = actuelle.origin + (vue.origin - actuelle.origin).limit_length(2.0)
			return vue
		apres = avant
		temps = pose[0]
	return actuelle

func pilote_cible(id: int) -> String:
	# Les clients ne reçoivent la fiche de pouvoir que pour leur propre pilote.
	var kart := karts.get_node_or_null(str(id))
	return kart.get_meta("pilote", &"googoo") if kart else "googoo"

func obstacle(origine: Vector3, fin: Vector3) -> Dictionary:
	var rayon := PhysicsRayQueryParameters3D.create(origine, fin, 1)
	rayon.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(rayon)

## Même requête pour le réticule local (sans aide ni recul) et le tir serveur.
func tracer(id: int, origine: Vector3, direction: Vector3, compenser: bool, aide: bool) -> Dictionary:
	var fin := origine + direction * PORTEE
	var mur := obstacle(origine, fin)
	fin = mur.get("position", fin)
	var resultat := {"id": 0, "fin": fin, "impact": not mur.is_empty()}
	if origine.is_equal_approx(fin):
		return resultat
	var distance := origine.distance_to(fin)
	var angle := ANGLE_AIDE
	for autre: int in combat.etats:
		if autre == id or partie.est_fantome(autre) or not vivant(autre) or not karts.has_node(str(autre)):
			continue
		var visible: bool = partie.get_node("Admin").ciblable(autre)
		if not compenser and not visible:
			continue
		var pose := pose_cible(autre, compenser)
		var assister := aide and id > 0 and visible and angle > 0.0
		for point in Volumes.contacts(pose, pilote_cible(autre), est_actif(autre), origine, fin, assister):
			var vers := point - origine
			var profondeur := vers.dot(direction)
			if profondeur < 0 or profondeur >= distance or vers.length() > PORTEE:
				continue
			var ecart := (vers - direction * profondeur).length()
			var deviation := 0.0
			if ecart > .0001:
				if not assister or ecart > Volumes.MARGE_AIDE:
					continue
				deviation = atan2(ecart, profondeur)
				if deviation >= angle or not obstacle(origine, point).is_empty():
					continue
			else:
				# Un contact direct prime toujours, même derrière une cible assistée.
				distance = profondeur
			angle = deviation
			resultat = {"id": autre, "fin": point, "impact": true}
	return resultat

func tirer(id: int) -> void:
	var e: Dictionary = actifs[id]
	if horloge + 0.00001 < e.prochain_tir:
		return
	e.prochain_tir = horloge + CADENCE
	var origine: Vector3 = personnages[id].position + Vector3.UP * 1.55
	var dispersion := deg_to_rad(Bot.DISPERSION[niveau_bot(id)]) if id < 0 else 0.006
	var direction := Basis.from_euler(Vector3(e.tangage + randf_range(-dispersion, dispersion), e.lacet + randf_range(-dispersion, dispersion), 0)) * Vector3.FORWARD
	var resultat := tracer(id, origine, direction, true, e.get("aide", true))
	var victime: int = resultat.id
	var blesse := false
	if victime != 0 and partie.get_node("Pouvoirs").vulnerable(victime):
		var avant: int = combat.etats[victime].pv
		combat.blesser(victime, id, DEGATS, "vénérarbré")
		blesse = combat.etats[victime].pv < avant
	coup.rpc(id, origine, resultat.fin, resultat.impact, blesse)

@rpc("authority", "call_local", "unreliable")
func coup(id: int, origine: Vector3, fin: Vector3, impact: bool, blesse := false) -> void:
	tir_effectue.emit(id)
	if DisplayServer.get_name() == "headless" or OS.has_feature("dedicated_server") or not ResourceLoader.exists("res://effets/tir_venerarbre.gd"):
		return
	var personnel := id == multiplayer.get_unique_id()
	if personnel and blesse and controle:
		controle.marquer_touche()
	if personnel and not impact:
		return
	var effet = load("res://effets/tir_venerarbre.gd").new()
	add_child(effet)
	if personnel:
		effet.afficher_impact(fin)
		return
	effet.configurer(origine, fin, impact)
	if personnages.has(id) and personnages[id].fusil and personnages[id].fusil.has_method("tirer"):
		personnages[id].fusil.tirer()
	if personnages.has(id) and personnages[id].visuel.has_method("tirer"):
		personnages[id].visuel.tirer()

func _animer(id: int, trajet: Vector3, delta: float) -> void:
	var p = personnages[id]
	if not p.visuel.visible or not p.visuel.has_method("animer") or delta <= 0:
		return
	# Mesurer le déplacement réellement affiché, après interpolation ou collision.
	trajet.y = 0
	var vitesse: Vector3 = actifs[id].vitesse
	p.visuel.animer(trajet.length() / delta, actifs[id].vise, delta,
		p.basis.inverse() * trajet, vitesse.y, p.tangage, combat.etats.get(id, {}).get("pv", 100))

func _physics_process(delta: float) -> void:
	if debug_volumes:
		debug_volumes.visible = false
		for id: int in combat.etats:
			if vivant(id) and karts.has_node(str(id)):
				if not debug_volumes.visible:
					debug_volumes.commencer()
					debug_volumes.visible = true
				debug_volumes.ajouter(pose_cible(id, multiplayer.is_server()), pilote_cible(id), est_actif(id))
		if debug_volumes.visible:
			debug_volumes.terminer()
	if DisplayServer.get_name() != "headless" and not controle and ResourceLoader.exists("res://ui/venerarbre_controles.gd"):
		controle = load("res://ui/venerarbre_controles.gd").new()
		add_child(controle)
		if controle.has_method("configurer"):
			controle.configurer(self)
	if visuel_arbre:
		visuel_arbre.position = position_arbre
		visuel_arbre.afficher(arbre_visible)
	var moi := multiplayer.get_unique_id()
	if controle and is_instance_valid(controle.camera) and est_actif(moi):
		var tir_local: bool = controle.tir_au_pas()
		if multiplayer.is_server():
			actifs[moi].tir = tir_local
			actifs[moi].aide = get_node("/root/Commandes").aide_visee
		else:
			commande_locale.tir = tir_local
	for id: int in personnages:
		var p = personnages[id]
		p.rotation.y = p.lacet
	if not multiplayer.is_server():
		horloge += delta
		age_commande_locale += delta
		publication_entrees += delta
		for id: int in personnages:
			if id != moi:
				var p = personnages[id]
				var avant: Vector3 = p.position
				p.interpoler(delta, horloge)
				_animer(id, p.position - avant, delta)
		if personnages.has(moi):
			var p = personnages[moi]
			var c := commande_locale
			var entree_recente := age_commande_locale < 0.25
			p.predire(c.marche if entree_recente else Vector2.ZERO, c.lacet, c.tangage,
				c.tir and entree_recente, c.vise, delta, c.course and entree_recente, c.saut and entree_recente)
			p.historique.back()["aide"] = get_node("/root/Commandes").aide_visee
			if publication_entrees >= 0.04:
				publication_entrees = 0.0
				# Répéter les pas récents pour récupérer une perte sans accélérer le serveur.
				entrees.rpc_id(1, p.historique.slice(maxi(0, p.historique.size() - LOT_MAX)), actifs[moi].session)
		return
	horloge += delta
	if partie.course or partie.phase != "en_cours":
		var stock_avant := charges.size()
		for id: int in charges.keys():
			if not usage_admin(id):
				charges.erase(id)
		if stock_avant != charges.size():
			publier()
		for id: int in actifs.keys():
			if not usage_admin(id):
				terminer(id)
	# Les apparitions naturelles restent propres à la Bataille en cours.
	if not partie.course and partie.phase == "en_cours":
		if not arbre_visible:
			retour -= delta
			if retour <= 0:
				choisir_arbre()
		for kart: Kart in karts.get_children():
			var id := int(str(kart.name))
			if arbre_visible and kart.position.distance_to(position_arbre) < 2.5:
				collecter(id)
			if id < 0 and possede(id):
				attente_activation[id] = attente_activation.get(id, Bot.ACTIVATION[niveau_bot(id)]) - delta
				if attente_activation[id] <= 0:
					activer(id)
	for id: int in actifs.keys():
		if not vivant(id) or not karts.has_node(str(id)):
			terminer(id)
			continue
		var e: Dictionary = actifs[id]
		e.restant -= delta
		if e.restant <= 0:
			terminer(id)
			continue
		var pas_reseau := commandes_en_attente.has(id)
		var avancer_reseau := consommer_commande(id) if pas_reseau else true
		if id < 0:
			var proche := INF
			var choisi := 0
			var trajet := Vector3.FORWARD
			var origine: Vector3 = personnages[id].position + Vector3.UP * 1.55
			for autre: int in combat.etats:
				if autre == id or partie.est_fantome(autre) or not vivant(autre) or not partie.get_node("Admin").ciblable(autre):
					continue
				var vers := cible(autre) + Vector3.UP * (0.9 if est_actif(autre) else 0.42) - origine
				if vers.length() < proche:
					proche = vers.length()
					choisi = autre
					trajet = vers
			var visible := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origine, origine + trajet, 1)).is_empty()
			var cerveau = cerveaux.get_or_add(id, Bot.new())
			cerveau.avancer(e, trajet, choisi, visible, niveau_bot(id), delta)
		elif horloge - e.entree > 0.25:
			e.marche = Vector2.ZERO
			e.tir = false
			e.course = false
			e.saut = false
		var p = personnages[id]
		p.lacet = e.lacet
		p.tangage = e.tangage
		heurter_pieton(id, p, delta)
		p.avancer(e.marche if avancer_reseau else Vector2.ZERO, delta, e.course, e.saut)
		e.recul = p.recul
		e.saut_maintenu = p.saut_maintenu
		e.position = p.position
		e.vitesse = p.velocity
		_animer(id, p.position - p.precedente_position, delta)
		e.instant = horloge
		if p.position.y < -25:
			combat.blesser(id, id, 100, "jeté dans le vide", Vector3.ZERO, true)
		elif e.tir and avancer_reseau:
			tirer(id)
	for id: int in combat.etats:
		var histoire: Array = historiques.get_or_add(id, [])
		histoire.append([horloge, cible(id), orientation(id), est_actif(id)])
		if histoire.size() > 16:
			histoire.pop_front()
	publication += delta
	if publication >= 0.05:
		publication = 0
		if actifs.is_empty():
			return
		for id in multiplayer.get_peers():
			mouvement.rpc_id(id, etats_pour(id), revision)
