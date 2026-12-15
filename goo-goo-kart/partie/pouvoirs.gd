extends Node3D

signal effet_declenche(type: String, joueur: int) # Accroche audio. « brouille » est émis chez la victime pour le son à l’écran.
signal voix_effet(numero: int, fahhh: bool)
signal ordre_donne(cible: int, ordre: int)
signal replique_sbire(source: int)
signal impact_sbire(position_impact: Vector3) # Accroche audio spatiale pour chaque rebond ou contact.
signal pot_casse(position_impact: Vector3) # Accroche audio spatiale.
signal atterrissage_faaah(position_impact: Vector3) # Accroche audio spatiale.
signal caca_ecrase(position_impact: Vector3) # Accroche audio spatiale.

enum Menace { COMBAT, POMMES, DECOR }

const Pilotes := preload("res://karts/pilotes.gd")
const TIRAGES := ["googoo", "hmigo", "remy", "margeniol", "carbo", "vinaigre", "dj_alpinus"]
const DUREES := {"boost":2.0, "popups":2.5, "bouclier":9.0, "mine":30.0, "ecran_pixelise":3.0,
	"flaque":10.0, "commandes_folles":3.0, "bras":1.2, "missile":5.0, "ordres_remy":6.0,
	"drone":12.0, "carbo":4.0, "sbire":6.0, "onde":0.6, "brouille":7.0, "ralenti_sbire":1.0,
	"pot_fraises":1.5, "pot_pommes":1.5, "elastique":2.0, "evanoui":5.0,
	"faaah":3.0, "lawin":5.0, "brulure":5.0, "mortier":0.9, "caca":1.6, "frappe":8.0, "bouteille":0.9}
# Délai laissé au message de retrait du serveur avant qu'un client retire seul un effet expiré.
const MARGE_RETRAIT := 0.5
const NOMBRE_SBIRES := 6
const VITESSE_SBIRE := 14.0
const HAUTEUR_SBIRE := 0.65
const RAYON_SBIRE := 1.35
const INTERVALLE_CONTACT_SBIRE := 1.0
const INTERVALLE_SYNC_SBIRE := 0.1
const POUSSEE_SBIRE := 3.0
const VITESSE_RALENTIE := 0.55
const RAYON_ONDE := 18.0
const DEGATS_ONDE := 20
const POUSSEE_ONDE := 3.0
const ORDRES := ["À GAUCHE !", "FREINE !", "TOUT DROIT !", "UTILISE TON ITEM !", "UTILISE TON GOOGOO TIME !", "À DROITE !"]
const INTERVALLE_ORDRE := 1.5
const INTERVALLE_SALVE := 2.0
const TRANSFERT := 0.8
const Balayage := preload("res://partie/balayage.gd")
const CONTACT := 2.1
const RAYON_REBOND_BOUCLIER := 1.95
const MARGE_REBOND_BOUCLIER := .4
const VITESSE_CHARGE_BOUCLIER := 8.0
const DELAI_REBOND_BOUCLIER := .4
const RAYON_FLAQUE := 3.0
# Trois flaques jointives : zone dangereuse sur environ dix mètres.
const DEPOTS_VOMI := [2.2, 4.7, 7.2]
const DEGATS_VOMI := 18
const VITESSE_VOMI := 0.7
const RECHARGE_POPUPS := 6.0
const ACCELERATION_POPUPS := 1.6
const VITESSE_POPUPS_MAX := 4.0
const IMMUNITE_POPUPS := 4.0 # Secondes de conduite libre après la fin de la salve.
const DISTANCE_MINE := 8.0
const DEPOT := 2.2
const LONGUEUR_BRAS := 7.0
const EXTENSION := 0.5
const VITESSE_MISSILE := 18.0
const DEGATS := {"mine":35, "carbo":45, "drone":12, "sbire":22, "bras":35}
const PARALYSIE := {"bras":2.5, "carbo":2.0}
const POSE_SOL := preload("res://partie/pose_sol.gd")
const RAYON_MINE := .85 # Le modèle atteint .80 m de rayon.
const IMPULSION_BOISSON := 4.0
const VITESSE_CARBO := 1.65
# Chaque pot de confiture, et l'effet subi par le kart qui le reçoit.
const POTS := {"pot_fraises":"elastique", "pot_pommes":"evanoui"}
const COULEURS_POTS := {"pot_fraises":Color("#c4122f"), "pot_pommes":Color("#b9d63c")}
const VITESSE_POT := 32.0
const HAUTEUR_POT := 0.7
const RAYON_POT := 1.7
# En se brisant, le pot éclabousse tous les adversaires proches.
const RAYON_ECLABOUSSURE := 3.5
const VITESSE_ELASTIQUE := 24.0
const ARRET_ELASTIQUE := 3.5
const COUPS_REVEIL := 10
# Crâne FAAAH : le kart bondit très haut, et son atterrissage frappe tout autour.
const SAUT_FAAAH := 18.0
const RAYON_FAAAH := 7.0
const DEGATS_FAAAH := 50
const POUSSEE_FAAAH := 6.0
const VIOLET_FAAAH := Color("#9b3dff")
# Sauce Lawin : le pilote crache du feu devant lui. Le jet s'élargit avec la distance.
const PORTEE_LAWIN := 8.0
const LARGEUR_LAWIN := 0.9
const OUVERTURE_LAWIN := 0.27 # Élargissement par mètre, de chaque côté.
const DEGATS_LAWIN := 12
const INTERVALLE_LAWIN := 0.4
const POUSSEE_LAWIN := 2.0
# Touché par le jet, l'adversaire prend feu : il continue de brûler après en être sorti (DUREES.brulure).
const DEGATS_BRULURE := 10
const TICKS_BRULURE := 3
const INTERVALLE_BRULURE := 5.0 / TICKS_BRULURE
const DEGATS_FRAISES := 55
const DEGATS_CACA := 120
# Caca boudin : un mortier envoie trois boules dans le ciel, qui retombent devant le lanceur.
# Distance relative à la visée, décalage sur le côté, durée du vol.
const BOULES_CACA := [Vector3(-1.5, 0, 1.3), Vector3(0, 1.2, 1.6), Vector3(1.5, -1.2, 1.9)]
const PORTEE_CACA_MIN := 4.0
const PORTEE_CACA_MAX := 18.0
const CHARGE_CACA := 1.2
const HAUTEUR_MORTIER := 1.2
const RAYON_CACA := 4.0
const POUSSEE_CACA := 4.0
const MARRON_CACA := Color("#7a4a1e")
const VISUELS := preload("res://partie/formes_pouvoirs.gd")

@onready var combat := $"../Combat"
@onready var karts := $"../Karts"
var pilotes := {}
var prochain := {}
var recharge := {}
var effets := {}
var immunites_popups := {}
var recharges_popups := {}
var prochain_fahhh := 0
var prochaine_replique := 0
var hasard_voix := RandomNumberGenerator.new()
var hasard_ordres := RandomNumberGenerator.new()
var numero := 0
var formes := VISUELS.new()
var tirage_affiche := ""
var debut_tirage := 0
var indicateur_brouille: CanvasLayer
var appui_googoo_time := false
var visee_arriere := false
var frappe: Node

func _ready() -> void:
	frappe = preload("res://partie/frappe_aerienne.gd").new()
	frappe.name = "FrappeAerienne"
	add_child(frappe)
	if DisplayServer.get_name() != "headless":
		indicateur_brouille = formes.creer_indicateur_brouille()
		add_child(indicateur_brouille)

func kart(id: int) -> Kart:
	return karts.get_node_or_null(str(id)) as Kart

func inscrire(id: int, indice: int) -> void:
	kart(id).replace.connect(interrompre_trajet_carbo.bind(id))
	pilotes[id] = String(Pilotes.id(indice) if Pilotes.valide(indice) else Pilotes.id(0))
	preparer(id)
	if id < 0:
		return
	for n: int in effets:
		var e: Dictionary = effets[n]
		creer.rpc_id(id, n, e.type, e.source, e.cible, e.position, e.restant, e.direction, e.get("pose_sol", {}))
		if e.type == "popups":
			accelerer_popups.rpc_id(id, n, e.age, e.restant, float(e.get("vitesse_popups", 1.0)))
		if e.ordre >= 0:
			ordonner.rpc_id(id, n, e.ordre, false)

func tirer_pouvoir() -> String:
	# Les scénarios réseau seuls forcent le premier et les prochains tirages.
	match get_parent().scenario:
		"aleatoire_vinaigre": return "vinaigre"
		"aleatoire_dj": return "dj_alpinus"
	return TIRAGES.pick_random()

func preparer(id: int) -> void:
	var type: String = pilotes[id]
	prochain[id] = tirer_pouvoir() if type == "aleatoire" else type
	if type == "aleatoire" and get_parent().journal:
		print("Tirage annoncé ", prochain[id])
	if id > 0:
		fiche.rpc_id(id, type, prochain[id], 0)
	recharge[id] = 0


@rpc("authority", "call_local", "reliable")
func fiche(type: String, suivant: String, secondes: int) -> void:
	var id := multiplayer.get_unique_id()
	if type == "aleatoire" and secondes > 0 and prochain.has(id):
		tirage_affiche = prochain[id]
		debut_tirage = Time.get_ticks_msec()
		if kart(id):
			afficher_tirage(kart(id), tirage_affiche)
	if type == "aleatoire" and get_parent().journal:
		if secondes > 0:
			print("Pouvoir activé ", prochain.get(id))
		print("Tirage annoncé ", suivant)
	pilotes[id] = type
	prochain[id] = suivant
	recharge[id] = Time.get_ticks_msec() + secondes * 1000

func secondes_recharge(id: int) -> int:
	return maxi(0, ceili((int(recharge.get(id, 0)) - Time.get_ticks_msec()) / 1000.0))

func adversaires(id: int) -> Array[int]:
	var autres: Array[int] = []
	for autre: int in combat.etats:
		if autre != id and not get_parent().est_fantome(autre) and combat.etats[autre].pv > 0:
			autres.append(autre)
	return autres

@rpc("any_peer", "reliable")
func activer(arriere: bool) -> void:
	activer_pour(multiplayer.get_remote_sender_id(), arriere)

func activer_pour(id: int, arriere: bool) -> void:
	if get_parent().get_node("Venerarbre").est_actif(id):
		return
	if not multiplayer.is_server() or get_parent().phase != "en_cours":
		return
	if get_parent().course and (get_parent().course.speedrun or not get_parent().course.ciblable(id)):
		return
	if not pilotes.has(id) or combat.etats[id].pv <= 0:
		return
	if Time.get_ticks_msec() < recharge[id]:
		if get_parent().journal:
			print("Recharge en cours")
		return
	var type: String = prochain[id]
	if not type in TIRAGES:
		return
	var k := kart(id)
	var dir := k.global_basis.z if arriere else -k.global_basis.z
	var course: Node = get_parent().course
	if course:
		if not course.ultis.activer(type, id, k, dir):
			return
	elif not activer_bataille(type, id, k, dir):
		return
	if get_parent().journal:
		print("Pouvoir activé ", type)
	var perso: String = pilotes[id]
	var secondes: int = Pilotes.fiche_par_id(perso).recharge
	prochain[id] = tirer_pouvoir() if perso == "aleatoire" else perso
	recharge[id] = Time.get_ticks_msec() + secondes * 1000
	if id > 0:
		fiche.rpc_id(id, perso, prochain[id], secondes)

func activer_bataille(type: String, id: int, k: Kart, dir: Vector3) -> bool:
	match type:
		"googoo":
			if not projeter_vomi(id, dir):
				return false
		"hmigo": ajouter("bras", id, id, k.position)
		"carbo": ajouter("carbo", id, id, k.position)
		"vinaigre":
			var origine := k.position + Vector3.UP * HAUTEUR_SBIRE
			for i in NOMBRE_SBIRES:
				var direction := Vector3.FORWARD.rotated(Vector3.UP, k.rotation.y + TAU * i / NOMBRE_SBIRES)
				var depart := origine + direction * RAYON_SBIRE
				var mur := PhysicsRayQueryParameters3D.create(origine, depart, 1)
				if not get_world_3d().direct_space_state.intersect_ray(mur).is_empty():
					depart = origine
				ajouter("sbire", id, 0, depart, direction, -1, {"premiere": i == 0})
		"dj_alpinus": ajouter("onde", id, 0, k.position)
		"remy":
			var cible := 0
			var distance := INF
			for autre in adversaires(id):
				var trajet := position_cible(autre) - k.position
				if trajet.dot(dir) > 0 and trajet.length_squared() < distance:
					distance = trajet.length_squared()
					cible = autre
			ajouter("missile", id, cible, k.position, dir)
		"margeniol":
			if actif(id, "evanoui"):
				return false
			ajouter("frappe", id, id, k.position)
	return true

func depot(k: Kart, type: String, cote := 1.0) -> Dictionary:
	var espace := get_world_3d().direct_space_state
	# Refuser la pose en vol, même si le rayon trouverait un étage plus bas.
	if not pose(k):
		return {}
	var arriere := Vector3(k.global_basis.z.x, 0, k.global_basis.z.z).normalized() * signf(cote)
	for distance in [DEPOT, 1.8, 1.4, 1.3]:
		var point: Vector3 = k.position + arriere * distance
		var resultat := POSE_SOL.plaque(espace, point, RAYON_FLAQUE if type == "flaque" else RAYON_MINE, type == "flaque", 1.15 if type == "flaque" else 1.0)
		if resultat.is_empty():
			continue
		var passage := PhysicsRayQueryParameters3D.create(k.position + Vector3.UP * .65, resultat.position + resultat.normale * .65, 1)
		passage.hit_from_inside = true
		if not espace.intersect_ray(passage).is_empty():
			continue
		return resultat
	return {}

func deposer(type: String, id: int, cote := 1.0) -> bool:
	var surface := depot(kart(id), type, cote)
	if surface.is_empty():
		return false
	ajouter(type, id, id, surface.position, Vector3.ZERO, -1, surface)
	return true

func projeter_vomi(id: int, direction: Vector3, piste: Dictionary = {}) -> bool:
	var k := kart(id)
	var espace := get_world_3d().direct_space_state
	var haut: Vector3 = piste.get("normale", Vector3.UP)
	if piste.is_empty():
		if not pose(k):
			return false
	elif POSE_SOL.sonder(espace, k.position, .3, .45, haut).is_empty():
		return false
	var axe := direction.slide(haut).normalized()
	var touches := {}
	var depots := 0
	var longueur := 0.0
	for distance: float in DEPOTS_VOMI:
		var point := k.position + axe * distance
		var passage := PhysicsRayQueryParameters3D.create(k.position + haut * .65, point + haut * .65, 1)
		passage.hit_from_inside = true
		if not espace.intersect_ray(passage).is_empty():
			break # Le jet ne traverse ni mur ni étage.
		var repere := piste.duplicate()
		if not repere.is_empty():
			get_parent().course.ultis.avancer(repere, point, distance + 2)
		var surface := POSE_SOL.plaque(espace, point, RAYON_FLAQUE, true, 1.15, repere.get("normale", haut))
		if surface.is_empty():
			continue
		surface["debut_jet"] = depots == 0
		surface.merge(repere)
		ajouter("flaque", id, id, surface.position, Vector3.ZERO, -1 if piste.is_empty() else 6.0, surface)
		if not piste.is_empty():
			effets[numero].touches = touches
		depots += 1
		longueur = distance
	if depots > 0:
		jet_vomi.rpc(k.position, axe, longueur, haut)
	return depots > 0

@rpc("authority", "call_local", "reliable")
func jet_vomi(origine: Vector3, direction: Vector3, longueur: float, haut := Vector3.UP) -> void:
	formes.lancer(self, "jet_vomi", origine, {"temporaire": true, "duree": .65,
		"longueur": longueur, "orientation": Basis.looking_at(direction, haut)})

func accepte_popups(id: int) -> bool:
	return float(immunites_popups.get(id, 0.0)) <= 0.0

func objet(id: int, arme: String, cote_mine := 1.0, direction := Vector3.FORWARD, charge := 0.0) -> bool:
	var k := kart(id)
	match arme:
		"Eau gazeuse à prouts": ajouter("boost", id, id, k.position)
		"Bouclier": ajouter("bouclier", id, id, k.position)
		"Mine glitch": return deposer("mine", id, cote_mine)
		"Confiture de fraises": ajouter("pot_fraises", id, 0, k.position + k.haut_effets() * HAUTEUR_POT, direction)
		"Confiture de pommes": ajouter("pot_pommes", id, 0, k.position + k.haut_effets() * HAUTEUR_POT, direction)
		"Crâne FAAAH": ajouter("faaah", id, id, k.position)
		"Sauce Lawin": ajouter("lawin", id, id, k.position)
		"Caca boudin": tirer_mortier(id, direction, charge)
		"Drone de combat":
			var autres := cibles_devant(id)
			if autres.is_empty():
				return false
			var cible: int = autres.pick_random()
			if vulnerable(cible):
				ajouter("drone", id, cible, kart(cible).position, Vector3.ZERO, duree_drone(combat.etats.size()))
		"Salve de pop-ups":
			if float(recharges_popups.get(id, 0.0)) > 0:
				return false
			recharges_popups[id] = RECHARGE_POPUPS
			if get_parent().course and get_parent().journal:
				var ordre := PackedStringArray()
				for ligne: Dictionary in get_parent().course.lignes:
					ordre.append(ligne.pseudo)
				print("Salve course ", k.get_node("Pseudo").text, " ordre ", ",".join(ordre))
			for autre in cibles_devant(id):
				# Les impacts accélèrent la salve ; l’immunité préserve le bouclier.
				if accepte_popups(autre) and vulnerable(autre):
					ajouter("popups", id, autre, position_cible(autre))
	return true

func actif(id: int, type: String) -> bool:
	for n: int in effets:
		var e: Dictionary = effets[n]
		if e.type == type and e.cible == id:
			return true
	return false

func annuler_frappe(id: int) -> void:
	for n: int in effets:
		if effets[n].type == "frappe" and effets[n].cible == id:
			retirer.rpc(n)
			return

func vulnerable(id: int, menace := Menace.COMBAT) -> bool:
	if get_parent().course and not get_parent().course.ciblable(id):
		return false
	if not combat.etats.has(id) or combat.etats[id].pv <= 0 or Time.get_ticks_msec() < combat.etats[id].protection:
		return false
	var en_frappe := actif(id, "frappe")
	if en_frappe and menace == Menace.COMBAT:
		return false
	for n: int in effets:
		if effets[n].type == "bouclier" and effets[n].cible == id:
			if en_frappe and menace == Menace.POMMES:
				return false
			if get_parent().journal:
				print("Coup annulé par le bouclier")
			retirer.rpc(n)
			return false
	return true

func repousser_charges(e: Dictionary) -> void:
	var porteur := kart(e.cible)
	if not porteur or porteur.collision_layer == 0 or (get_parent().course and not get_parent().course.ciblable(e.cible)):
		return
	for autre in adversaires(e.cible):
		var chargeur := kart(autre)
		if not chargeur or chargeur.collision_layer == 0 or chargeur.frappe_immobile or (get_parent().course and not get_parent().course.ciblable(autre)):
			continue
		var ecart := chargeur.position - porteur.position
		var normale := ecart.slide(Vector3.UP).normalized()
		if absf(ecart.y) > 1.0 or ecart.length() > RAYON_REBOND_BOUCLIER:
			# Il faut aussi s'écarter de la bulle avant de pouvoir la heurter à nouveau.
			if ecart.length() > RAYON_REBOND_BOUCLIER + MARGE_REBOND_BOUCLIER and e.age >= e.touches.get(autre, 0.0):
				e.touches.erase(autre)
			continue
		var vitesse := chargeur.vitesse_approche
		var impact := -vitesse.dot(normale)
		if e.touches.has(autre) or not vitesse.is_finite() or impact < VITESSE_CHARGE_BOUCLIER or (porteur.velocity - vitesse).dot(normale) < VITESSE_CHARGE_BOUCLIER:
			continue
		var mur := PhysicsRayQueryParameters3D.create(porteur.position + Vector3.UP * .42, chargeur.position + Vector3.UP * .42, 1)
		if not get_world_3d().direct_space_state.intersect_ray(mur).is_empty():
			continue
		e.touches[autre] = e.age + DELAI_REBOND_BOUCLIER
		combat.rebond_bouclier(autre, normale, clampf(impact * .65, 6.0, 20.0))

# Entre 4 s à deux joueurs et 12 s à huit joueurs, durée figée au lancement.
static func duree_drone(joueurs: int) -> float:
	return clampf(4.0 + (joueurs - 2) * (8.0 / 6.0), 4.0, 12.0)

static func vitesse_popups(joueurs: int) -> float:
	var vitesse := lerpf(1.0, 2.5, clampf((joueurs - 2) / 6.0, 0.0, 1.0))
	# Allonger progressivement l'intervalle de 12,5 % par pilote au-delà de quatre.
	var facteur_delai := lerpf(1.0, 1.5, clampf((joueurs - 4) / 4.0, 0.0, 1.0))
	return vitesse / facteur_delai

func ajouter(type: String, source: int, cible: int, position_effet: Vector3, direction := Vector3.ZERO, duree := -1.0, surface: Dictionary = {}) -> void:
	if type == "popups":
		if not accepte_popups(cible):
			return
		for n: int in effets:
			if effets[n].type == type and effets[n].cible == cible:
				var e: Dictionary = effets[n]
				var vitesse := minf(float(e.get("vitesse_popups", 1.0)) * ACCELERATION_POPUPS, VITESSE_POPUPS_MAX)
				accelerer_popups.rpc(n, e.age, minf(e.restant, (DUREES.popups - e.age) / vitesse), vitesse)
				return
		var vitesse := vitesse_popups(combat.etats.size())
		duree = (minf(DUREES.popups, duree) if duree >= 0 else DUREES.popups) / vitesse
		surface = {"vitesse_popups": vitesse}
	if type not in ["mine", "flaque", "missile", "drone", "sbire", "onde", "caca", "bouteille"] and not POTS.has(type):
		for n: int in effets.keys():
			var effet: Dictionary = effets[n]
			if effet.cible != cible:
				continue
			# L'immobilisation de la frappe empêche les sauts qui réveillent le pilote.
			if type == "evanoui" and effet.type == "frappe":
				retirer.rpc(n)
			elif effet.type == type:
				if type == "brulure":
					return # Le feu continu ne décale ni ne multiplie les trois ticks.
				retirer.rpc(n)
	numero += 1
	# Un seul tirage serveur par activation, même pour les jets et salves multiples.
	# La synchronisation d'un nouvel arrivant omet ces deux arguments.
	var lancement: bool = type in ["bras", "missile", "frappe", "carbo", "onde"] or (
		type == "flaque" and surface.get("debut_jet", true)) or (
		type in ["sbire", "bouteille"] and surface.get("premiere", false))
	var maintenant := Time.get_ticks_msec()
	var fahhh := lancement and maintenant >= prochain_fahhh and hasard_voix.randf() < .18
	if fahhh:
		prochain_fahhh = maintenant + 8000
	creer.rpc(numero, type, source, cible, position_effet, DUREES[type] if duree < 0 else duree,
		direction, surface, lancement or type in ["ordres_remy", "leve_pied"], fahhh)
	if type == "ordres_remy":
		donner_ordre(numero)

func tirer_ordre(id: int, precedent: int) -> int:
	var poids := PackedFloat32Array([1.0, 1.0, 1.0, 0.0, 0.0, 1.0])
	if not combat.etats.get(id, {}).get("arme", "").is_empty():
		poids[Kart.OrdreRemy.ITEM] = 1.0
	if prochain.get(id, "") in TIRAGES and secondes_recharge(id) == 0:
		poids[Kart.OrdreRemy.GOOGOO_TIME] = 0.25
	if precedent >= 0:
		poids[precedent] = 0.0
	return hasard_ordres.rand_weighted(poids)

func donner_ordre(n: int) -> void:
	if not multiplayer.is_server():
		return
	var e: Dictionary = effets[n]
	var id: int = e.cible
	var ordre := tirer_ordre(id, e.ordre)
	ordonner.rpc(n, ordre)
	# Les RPC d'affichage, y compris à l'inscription, ne rejouent jamais l'action.
	match ordre:
		Kart.OrdreRemy.ITEM:
			var cible := kart(id)
			if cible:
				combat._tirer(id, -cible.global_basis.z)
		Kart.OrdreRemy.GOOGOO_TIME:
			activer_pour(id, false)

@rpc("authority", "call_local", "reliable")
func accelerer_popups(n: int, age: float, restant: float, vitesse: float) -> void:
	if effets.has(n) and effets[n].type == "popups":
		effets[n].age = age
		effets[n].restant = restant
		effets[n]["vitesse_popups"] = vitesse

@rpc("authority", "call_local", "reliable")
func creer(n: int, type: String, source: int, cible: int, pos: Vector3, duree: float, direction: Vector3,
		surface: Dictionary = {}, annoncer := false, fahhh := false) -> void:
	if effets.has(n):
		return
	var visuel := formes.lancer(self, type, pos, {"duree": duree, "destination": pos + direction,
		"rayon": surface.get("rayon", {"flaque": RAYON_FLAQUE, "caca": RAYON_CACA}.get(type, 1.0)),
		"orientation": POSE_SOL.orientation(surface.get("normale", Vector3.UP)),
		"marque_course": type == "bouteille" and surface.get("ulti_course", false),
		"cible_visible": type == "caca" and source == multiplayer.get_unique_id()})
	if visuel and type == "mine":
		visuel.hide()
	if visuel and type in ["bouclier", "frappe"]:
		visuel.visible = cible == multiplayer.get_unique_id() or get_parent().get_node("Admin").ciblable(cible)
	effets[n] = {"type":type, "source":source, "cible":cible, "position":pos, "direction":direction,
		"restant":duree, "age":maxf(0, DUREES[type] - duree) if type in ["onde", "bouteille"] else 0.0, "visuel":visuel, "touches":{}, "ordre":-1,
		"prochain_ordre":INTERVALLE_ORDRE, "salve":INTERVALLE_SALVE, "transfert":0.0,
		"ulti_course":surface.get("ulti_course", false), "position_affichee":pos, "sync":INTERVALLE_SYNC_SBIRE, "pose_sol":surface, "vitesse_popups":surface.get("vitesse_popups", 1.0)}
	if type == "frappe" and kart(cible):
		kart(cible).frappe_immobile = true
		frappe.ouvrir(n)
	if type in ["boost","carbo"] and kart(cible) and kart(cible).simule():
		# Le sens se lit avant le turbo, qui modifie la vitesse.
		var sens := kart(cible).sens_turbo()
		kart(cible).turbo(duree)
		if type == "boost":
			kart(cible).pousser(-kart(cible).global_basis.z * IMPULSION_BOISSON * sens)
	if type == "faaah" and kart(cible) and kart(cible).simule():
		var elan := kart(cible).velocity
		kart(cible).propulser(Vector3(elan.x, SAUT_FAAAH, elan.z))
	if type == "evanoui" and kart(cible):
		kart(cible).coups_reveil = 0
	if type == "brouille" and cible == multiplayer.get_unique_id() and indicateur_brouille:
		indicateur_brouille.show()
	if annoncer:
		voix_effet.emit(n, fahhh)
	var debut_jet: bool = type != "flaque" or surface.get("debut_jet", true)
	if debut_jet and (type != "brouille" or cible == multiplayer.get_unique_id()):
		effet_declenche.emit(type, cible)
	var emprunt: String = {"flaque":"googoo", "bras":"hmigo", "missile":"remy",
		"frappe":"margeniol", "carbo":"carbo", "sbire":"vinaigre", "onde":"dj_alpinus"}.get(type, "")
	if type == "bouteille" and surface.get("premiere", false):
		emprunt = "margeniol"
	var lanceur := kart(source)
	if debut_jet and not emprunt.is_empty() and source != multiplayer.get_unique_id() and lanceur and lanceur.skin and lanceur.skin.nom == "Aléatoire":
		# Une seule icône pour les six sbires d'une salve.
		var salve_annoncee := type == "sbire" and effets.keys().any(
			func(cle): return cle != n and effets[cle].type == "sbire" and effets[cle].source == source)
		if not salve_annoncee:
			afficher_tirage(lanceur, emprunt)
	if cible == multiplayer.get_unique_id() and type == "paralyse":
		combat.secouer_camera(kart(cible), .15)
	if get_parent().journal:
		print("Effet ", type, " sur ", kart(cible).get_node("Pseudo").text if kart(cible) else "terrain")

@rpc("authority", "call_local", "reliable")
func retirer(n: int) -> void:
	if not effets.has(n):
		return
	var e: Dictionary = effets[n]
	if e.type == "popups" and multiplayer.is_server():
		immunites_popups[e.cible] = IMMUNITE_POPUPS
	if e.type == "bouclier" and get_parent().journal:
		print("Fin du bouclier")
	# Une brûlure rallumée par le jet est remplacée, pas terminée.
	if e.type == "brulure" and e.restant <= 0 and get_parent().journal:
		print("Fin de la brûlure sur ", kart(e.cible).get_node("Pseudo").text if kart(e.cible) else e.cible)
	if e.visuel:
		if e.type == "bouclier" and e.visuel.visible:
			formes.lancer(self, "eclatement", e.visuel.position + Vector3.UP * .72,
				{"temporaire": true, "duree": .48, "rayon": 2.4 if e.restant > .16 else 1.65, "couleur": Color("#a5ec46")})
		formes.arreter(e.visuel)
	effets.erase(n)
	if e.type == "frappe":
		if kart(e.cible):
			kart(e.cible).frappe_immobile = false
		frappe.fermer(e.cible)
		if get_parent().journal:
			print("Fin de la frappe aérienne")
	if POTS.has(e.type):
		formes.lancer(self, "eclatement", e.position,
			{"temporaire": true, "duree": .48, "rayon": RAYON_ECLABOUSSURE, "couleur": COULEURS_POTS[e.type]})
		pot_casse.emit(e.position)
	if e.type == "brouille":
		if e.cible == multiplayer.get_unique_id() and indicateur_brouille and not actif(e.cible, "brouille"):
			indicateur_brouille.hide()
		if get_parent().journal:
			print("Fin du brouillage sur ", kart(e.cible).get_node("Pseudo").text if kart(e.cible) else e.cible)
	if e.type == "sbire" and get_parent().journal:
		print("Fin du sbire ", n)
	if e.type in ["boost","carbo"] and not e.ulti_course and kart(e.cible) and kart(e.cible).is_multiplayer_authority() and not actif(e.cible, "boost") and not actif(e.cible, "carbo"):
		kart(e.cible).turbo_restant = 0

@rpc("any_peer", "reliable")
func reveiller() -> void:
	if multiplayer.is_server():
		reveiller_pour(multiplayer.get_remote_sender_id())

func reveiller_pour(id: int) -> void:
	for n: int in effets.keys():
		if effets[n].type == "evanoui" and effets[n].cible == id:
			retirer.rpc(n)
			if get_parent().journal:
				print("Réveil de ", kart(id).get_node("Pseudo").text)

@rpc("authority", "call_local", "reliable")
func ordonner(n: int, ordre: int, nouveau := true) -> void:
	if not effets.has(n):
		return
	effets[n].ordre = ordre
	if nouveau:
		ordre_donne.emit(effets[n].cible, ordre)
	if effets[n].cible == multiplayer.get_unique_id():
		combat.secouer_camera(kart(effets[n].cible), .16)
	if get_parent().journal:
		print("Ordre ", ORDRES[ordre])

@rpc("authority", "call_local", "reliable")
func transferer(n: int, cible: int) -> void:
	if not effets.has(n):
		return
	var visuel: Node3D = effets[n].visuel
	if visuel and kart(cible):
		formes.lancer(self, "transfert", visuel.position,
			{"temporaire": true, "duree": .38, "rayon": 1.1, "destination": kart(cible).position + Vector3.UP * 2.7})
	effets[n].cible = cible
	if get_parent().journal and kart(cible):
		print("Drone transféré sur ", kart(cible).get_node("Pseudo").text)

func oublier(id: int) -> void:
	pilotes.erase(id)
	prochain.erase(id)
	recharge.erase(id)
	for e: Dictionary in effets.values():
		if e.type == "bouclier":
			e.touches.erase(id)

func nettoyer(id: int, mort := false) -> void:
	for n: int in effets.keys():
		var e: Dictionary = effets[n]
		var persiste: bool = mort and e.type in ["sbire", "onde", "brouille", "ralenti_sbire", "caca", "bouteille", "brulure"]
		if e.cible == id or (e.source == id and not persiste):
			retirer.rpc(n)

func vider() -> void:
	for n: int in effets.keys():
		retirer.rpc(n)
	immunites_popups.clear()
	recharges_popups.clear()

func _input(evenement: InputEvent) -> void:
	var partie := get_parent()
	if partie.commandes_locales_suspendues or not evenement.is_action_pressed("googoo_time") or partie.phase != "en_cours":
		return
	var joueur := kart(multiplayer.get_unique_id())
	if joueur:
		# Conserve l’appui même si le bouton est relâché avant le prochain tick.
		appui_googoo_time = true
		visee_arriere = joueur.commandes is PlayerKartInput and joueur.commandes.vise_arriere()

func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		for id: int in recharges_popups.keys():
			recharges_popups[id] -= delta
			if recharges_popups[id] <= 0:
				recharges_popups.erase(id)
		for id: int in immunites_popups.keys():
			immunites_popups[id] -= delta
			if immunites_popups[id] <= 0:
				immunites_popups.erase(id)
	var local := multiplayer.get_unique_id()
	var joueur := kart(local)
	if appui_googoo_time:
		appui_googoo_time = false
		if joueur and get_parent().phase == "en_cours":
			if multiplayer.is_server():
				activer_pour(local, visee_arriere)
			else:
				activer.rpc_id(1, visee_arriere)
	for pilote: Kart in karts.get_children():
		if not pilote.simule():
			continue
		var id := int(str(pilote.name))
		var carbo := false
		var facteur := 1.0
		var vomi := false
		pilote.paralyse = false
		pilote.inverse = false
		pilote.evanoui = false
		pilote.traction = Vector3.ZERO
		for n: int in effets:
			var effet: Dictionary = effets[n]
			if effet.cible != id:
				continue
			facteur = minf(facteur, effet.pose_sol.get("facteur", 1.0))
			match effet.type:
				"carbo": carbo = not effet.ulti_course
				"paralyse": pilote.paralyse = true
				"commandes_folles":
					pilote.inverse = true
					vomi = true
				"evanoui": pilote.evanoui = true
				"elastique": pilote.traction = traction_elastique(pilote, kart(effet.source))
		if pilote.evanoui and pilote.coups_reveil == COUPS_REVEIL:
			# Une seule demande par évanouissement.
			pilote.coups_reveil += 1
			if multiplayer.is_server():
				reveiller_pour(id)
			else:
				reveiller.rpc_id(1)
		pilote.facteur_glisse = (VITESSE_CARBO if carbo else 1.0) * minf(facteur, VITESSE_VOMI if vomi else 1.0)
		pilote.ordre = -1
	for n: int in effets.keys():
		if not effets.has(n):
			continue
		var e: Dictionary = effets[n]
		if multiplayer.is_server() and e.pose_sol.get("pont", false) and get_parent().course.variante.pont_fondu and e.type in ["flaque", "bouteille", "onde", "sbire", "missile"]:
			retirer.rpc(n)
			continue
		e.age += delta * float(e.get("vitesse_popups", 1.0))
		e.restant -= delta
		if multiplayer.is_server() and e.restant <= 0:
			if e.type == "onde":
				propager_onde(e)
			if e.type == "faaah":
				# Envol empêché ou atterrissage manqué : le crâne frappe quand même.
				ecraser(n, e)
				continue
			if e.type == "bouteille":
				frappe.exploser(n, e)
				continue
			if e.type == "caca":
				retomber_caca(n, e)
				continue
			if e.type == "brulure" or (e.type == "drone" and e.age >= e.salve):
				simuler(n, e)
			if effets.has(n):
				retirer.rpc(n)
			continue
		# Si le message de retrait s'est perdu, l'effet ne doit pas durer toute la partie.
		if not multiplayer.is_server() and e.restant <= -MARGE_RETRAIT:
			if get_parent().journal:
				print("Effet expiré sans retrait : ", e.type)
			retirer(n)
			continue
		var cible := kart(e.cible)
		if e.type == "missile":
			e["position_precedente"] = e.position
			if e.ulti_course:
				if multiplayer.is_server():
					if not get_parent().course.ultis.deplacer_remy(e, delta):
						retirer.rpc(n)
						continue
					synchroniser_projectile(n, e, delta)
				else:
					e.position_affichee = e.position_affichee.lerp(e.position, 1.0 - exp(-delta / INTERVALLE_SYNC_SBIRE))
			else:
				if cible:
					e.direction = e.position.direction_to(position_cible(int(str(cible.name)), cible.position))
				e.position += e.direction * VITESSE_MISSILE * delta
		elif POTS.has(e.type):
			if multiplayer.is_server():
				deplacer_pot(n, e, delta)
				if not effets.has(n):
					continue
			else:
				e.position += e.direction * VITESSE_POT * delta
		elif cible and e.type not in ["flaque","mine","frappe"]:
			e.position = position_cible(int(str(cible.name)), cible.position)
		if e.type == "sbire":
			if multiplayer.is_server():
				deplacer_sbire(n, e, delta)
				if not effets.has(n):
					continue
			else:
				var affichage: Vector3 = e.position_affichee
				var destination: Vector3 = e.position
				e.position_affichee = affichage.lerp(destination, 1.0 - exp(-delta / INTERVALLE_SYNC_SBIRE))
		if cible and cible.is_multiplayer_authority() and e.type == "ordres_remy":
			cible.ordre = e.ordre
		if e.visuel:
			if e.type in ["bouclier", "frappe"]:
				e.visuel.visible = e.cible == local or get_parent().get_node("Admin").ciblable(e.cible)
			formes.placer(e, cible, joueur, LONGUEUR_BRAS * minf(1, e.age / EXTENSION), DISTANCE_MINE, rayon_onde(e.age, e.pose_sol) if e.type == "onde" else 0.0, kart(e.source))
		if multiplayer.is_server():
			simuler(n, e)

func simuler(n: int, e: Dictionary) -> void:
	match e.type:
		"frappe": frappe.simuler(n, e)
		"bouclier":
			if get_parent().phase == "en_cours":
				repousser_charges(e)
		"onde": propager_onde(e)
		"brouille":
			if e.age >= e.salve:
				e.salve += INTERVALLE_SALVE
				if not combat.etats.get(e.cible, {}).get("arme", "").is_empty():
					# Le serveur seul déclenche l'objet et choisit sa direction et sa portée.
					combat._tirer(e.cible, Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), randf(), true)
		"elastique":
			var lanceur := kart(e.source)
			var victime := kart(e.cible)
			if not lanceur or not victime or lanceur.position.distance_to(victime.position) <= ARRET_ELASTIQUE:
				retirer.rpc(n)
				if lanceur and victime and get_parent().journal:
					print(victime.get_node("Pseudo").text, " ramené près de ", lanceur.get_node("Pseudo").text)
				# Ramené au contact du lanceur : la confiture de fraise inflige un coup puissant.
				if lanceur and victime and vulnerable(e.cible):
					combat.blesser(e.cible, e.source, DEGATS_FRAISES, "confituré")
		"faaah":
			# Le kart doit d'abord quitter le sol : sa position arrive du client avec un peu de retard.
			if kart(e.cible) and not pose(kart(e.cible)):
				e["envol"] = true
			elif e.get("envol", false):
				ecraser(n, e)
		"lawin":
			var cracheur := kart(e.source)
			if not cracheur:
				return
			for autre in adversaires(e.source):
				if e.age < e.touches.get(autre, 0.0) or not dans_le_feu(cracheur, kart(autre)):
					continue
				# Chaque adversaire brûle par à-coups, tant qu'il reste dans le jet.
				e.touches[autre] = e.age + INTERVALLE_LAWIN
				if vulnerable(autre):
					combat.blesser(autre, e.source, DEGATS_LAWIN, "grillé", -cracheur.global_basis.z * POUSSEE_LAWIN)
					# Une brûlure en cours conserve ses trois ticks, même dans le jet.
					if combat.etats[autre].pv > 0:
						ajouter("brulure", e.source, autre, position_cible(autre))
		"brulure":
			while e.get("ticks_brulure", 0) < TICKS_BRULURE and e.age + 0.00001 >= (e.get("ticks_brulure", 0) + 1) * INTERVALLE_BRULURE:
				e["ticks_brulure"] = e.get("ticks_brulure", 0) + 1
				if vulnerable(e.cible):
					if get_parent().journal:
						print("Brûlure sur ", kart(e.cible).get_node("Pseudo").text)
					combat.blesser(e.cible, e.source, DEGATS_BRULURE, "cramé")
		"ordres_remy":
			if e.age >= e.prochain_ordre:
				e.prochain_ordre += INTERVALLE_ORDRE
				donner_ordre(n)
		"drone":
			if e.age >= e.salve:
				e.salve += INTERVALLE_SALVE
				if vulnerable(e.cible):
					salve.rpc(n, e.cible)
					combat.blesser(e.cible, e.source, DEGATS.drone, "mitraillé")
			if effets.has(n) and e.age >= e.transfert:
				for autre in adversaires(e.cible):
					if position_cible(autre).distance_to(e.position) > CONTACT:
						e.touches.erase(autre)
						continue
					if not e.touches.has(autre):
						e.touches[autre] = true
						if not vulnerable(autre):
							continue
						e.touches[e.cible] = true
						transferer.rpc(n, autre)
						e.transfert = e.age + TRANSFERT
						break
		"mine", "flaque", "boost", "bras", "carbo", "missile":
			for autre in adversaires(e.source):
				if not touche(e, kart(autre)):
					if e.type == "flaque" and not e.ulti_course:
						e.touches.erase(autre)
					continue
				if e.touches.has(autre):
					continue
				e.touches[autre] = true
				if e.type == "flaque" and actif(autre, "commandes_folles"):
					continue # Le chevauchement ne cumule ni dégâts ni durée.
				if e.type == "boost" and actif(autre, "bouclier"):
					continue # Une charge est repoussée sans dépenser le bouclier.
				if vulnerable(autre):
					impact(e, autre)
				if e.type in ["mine","missile"]:
					retirer.rpc(n)
					break

## Sauce Lawin : la cible est devant le cracheur, dans le jet qui s'élargit, sans mur entre eux.
func dans_le_feu(cracheur: Kart, cible: Kart) -> bool:
	var ecart := cracheur.to_local(position_cible(int(str(cible.name)), cible.position))
	var devant := -ecart.z
	if devant < 0.3 or devant > PORTEE_LAWIN or absf(ecart.y) > 2.5:
		return false
	if absf(ecart.x) > LARGEUR_LAWIN + devant * OUVERTURE_LAWIN:
		return false
	var mur := PhysicsRayQueryParameters3D.create(cracheur.position + Vector3.UP * .8, position_cible(int(str(cible.name)), cible.position) + Vector3.UP * .8, 1)
	return get_world_3d().direct_space_state.intersect_ray(mur).is_empty()

## Le serveur ne simule pas les karts des clients : il cherche le sol juste sous leur position.
func pose(k: Kart) -> bool:
	var sonde := PhysicsRayQueryParameters3D.create(k.position + Vector3.UP * .3, k.position + Vector3.DOWN * .45, 1)
	return not get_world_3d().direct_space_state.intersect_ray(sonde).is_empty()

## Atterrissage du Crâne FAAAH : dégâts et poussée pour tous les adversaires proches.
func ecraser(n: int, e: Dictionary) -> void:
	var centre: Vector3 = kart(e.cible).position if kart(e.cible) else e.position
	retirer.rpc(n)
	impact_faaah.rpc(centre)
	if get_parent().journal:
		print("Crâne FAAAH retombé après %.2f s" % e.age)
	for autre in adversaires(e.source):
		var ecart := position_cible(autre) - centre
		if ecart.length() > RAYON_FAAAH or not vulnerable(autre):
			continue
		ecart.y = 0
		var dehors := ecart.normalized() if ecart.length() > .1 else Vector3.FORWARD
		combat.blesser(autre, e.source, DEGATS_FAAAH, "écrabouillé", dehors * POUSSEE_FAAAH + Vector3.UP * 5)

@rpc("authority", "call_local", "reliable")
func impact_faaah(centre: Vector3) -> void:
	atterrissage_faaah.emit(centre)
	if get_parent().journal:
		print("Atterrissage FAAAH")
	formes.lancer(self, "explosion", centre,
		{"temporaire": true, "duree": .7, "rayon": RAYON_FAAAH, "couleur": VIOLET_FAAAH})
	var lanceur := kart(multiplayer.get_unique_id())
	if lanceur and lanceur.position.distance_to(centre) <= RAYON_FAAAH:
		combat.secouer_camera(lanceur, .22)

## Caca boudin : trois tirs en cloche, qui tombent devant le kart l'un après l'autre.
## La position d'un tir est son départ ; sa direction mène au point de chute, au sol.
func cibles_mortier(k: Kart, direction: Vector3, charge: float) -> Array[Vector3]:
	var avant := Vector3(direction.x, 0, direction.z).normalized()
	if avant.is_zero_approx():
		avant = -k.global_basis.z
	var cote := avant.cross(Vector3.UP)
	var portee := lerpf(PORTEE_CACA_MIN, PORTEE_CACA_MAX, clampf(charge, 0, 1))
	var destinations: Array[Vector3] = []
	for boule: Vector3 in BOULES_CACA:
		var distance := clampf(portee + boule.x, PORTEE_CACA_MIN, PORTEE_CACA_MAX)
		# Le plafond porte aussi sur les tirs latéraux.
		var devant := sqrt(maxf(0, distance * distance - boule.y * boule.y))
		var chute := k.position + avant * devant + cote * boule.y
		var contact := POSE_SOL.sonder(get_world_3d().direct_space_state, chute, 8, 30)
		if not contact.is_empty():
			chute = contact.position
		destinations.append(chute)
	return destinations

func tirer_mortier(id: int, direction: Vector3, charge := 0.0) -> void:
	var k := kart(id)
	var depart := k.position + Vector3.UP * HAUTEUR_MORTIER
	ajouter("mortier", id, id, k.position)
	var destinations := cibles_mortier(k, direction, charge)
	for i in BOULES_CACA.size():
		ajouter("caca", id, 0, depart, destinations[i] - depart, BOULES_CACA[i].z)

func retomber_caca(n: int, e: Dictionary) -> void:
	var centre: Vector3 = e.position + e.direction
	retirer.rpc(n)
	impact_caca.rpc(centre)
	for autre in adversaires(e.source):
		var ecart := position_cible(autre) - centre
		if ecart.length() > RAYON_CACA or not vulnerable(autre):
			continue
		ecart.y = 0
		var dehors := ecart.normalized() if ecart.length() > .1 else Vector3.FORWARD
		# Une boule reçue sur la tête élimine d'un coup.
		combat.blesser(autre, e.source, DEGATS_CACA, "caca-boudiné", dehors * POUSSEE_CACA + Vector3.UP * 4)

@rpc("authority", "call_local", "reliable")
func impact_caca(centre: Vector3) -> void:
	caca_ecrase.emit(centre)
	if get_parent().journal:
		print("Caca boudin écrasé")
	formes.lancer(self, "explosion", centre,
		{"temporaire": true, "duree": .6, "rayon": RAYON_CACA, "couleur": MARRON_CACA})
	var local := kart(multiplayer.get_unique_id())
	if local and local.position.distance_to(centre) <= RAYON_CACA:
		combat.secouer_camera(local, .15)

func rayon_onde(age: float, surface: Dictionary = {}) -> float:
	return float(surface.get("rayon", RAYON_ONDE)) * clampf(age / DUREES.onde, 0.0, 1.0)

func propager_onde(e: Dictionary) -> void:
	var rayon := rayon_onde(e.age, e.get("pose_sol", {}))
	for autre in adversaires(e.source):
		var pos := position_cible(autre)
		if e.touches.has(autre):
			continue
		if e.get("ulti_course", false):
			if pos.distance_to(e.position) <= rayon and get_parent().course.ultis.meme_branche(e.pose_sol, autre, e.position):
				e.touches[autre] = true
				if vulnerable(autre):
					get_parent().course.ultis.impact(e, autre)
			continue
		if Vector2(pos.x - e.position.x, pos.z - e.position.z).length() > rayon:
			continue
		e.touches[autre] = true
		if vulnerable(autre):
			var dehors := Vector3(pos.x - e.position.x, 0, pos.z - e.position.z).normalized()
			combat.blesser(autre, e.source, DEGATS_ONDE, "sonorisé", dehors * POUSSEE_ONDE + Vector3.UP)
			if combat.etats[autre].pv > 0:
				ajouter("brouille", e.source, autre, pos)

func deplacer_sbire(n: int, e: Dictionary, delta: float) -> void:
	var depart: Vector3 = e.position
	var direction: Vector3 = e.direction
	var haut: Vector3 = e.pose_sol.get("normale", Vector3.UP)
	var trajet := VITESSE_SBIRE * delta
	var fin := depart + direction * trajet
	var espace := get_world_3d().direct_space_state
	var collision := espace.intersect_ray(PhysicsRayQueryParameters3D.create(depart, fin, 1))
	if not collision.is_empty():
		var normale: Vector3 = collision.normal
		normale = normale.slide(haut).normalized()
		if normale != Vector3.ZERO:
			e.direction = direction.bounce(normale)
			var point: Vector3 = collision.position
			var reste := maxf(0.0, trajet - depart.distance_to(point))
			fin = point + normale * 0.02 + e.direction * reste
			son_impact_sbire.rpc(point)
			if get_parent().journal:
				print("Rebond du sbire")
	# Suivre les petites variations du terrain et laisser les murs au rayon horizontal.
	if e.ulti_course:
		get_parent().course.ultis.avancer(e.pose_sol, fin, 2.0)
		var sol := POSE_SOL.sonder(espace, fin, .2, 1.6, e.pose_sol.normale)
		if sol.is_empty():
			retirer.rpc(n)
			return
		haut = sol.normal
		e.pose_sol.normale = haut
		e.direction = e.direction.slide(haut).normalized()
		fin = sol.position + haut * HAUTEUR_SBIRE
	else:
		var sol := espace.intersect_ray(PhysicsRayQueryParameters3D.create(fin, fin - Vector3.UP * 1.6, 1))
		if not sol.is_empty() and sol.normal.y > 0.5:
			fin.y = sol.position.y + HAUTEUR_SBIRE
	e.position = fin
	synchroniser_projectile(n, e, delta)
	for autre in adversaires(e.source):
		var point := position_cible(autre) + haut * HAUTEUR_SBIRE
		if Geometry3D.get_closest_point_to_segment(point, depart, fin).distance_to(point) > RAYON_SBIRE:
			continue
		if e.ulti_course and not get_parent().course.ultis.meme_branche(e.pose_sol, autre, fin):
			continue
		if e.age < e.touches.get(autre, 0.0):
			continue
		e.touches[autre] = e.age + INTERVALLE_CONTACT_SBIRE
		var maintenant := Time.get_ticks_msec()
		var replique := maintenant >= prochaine_replique
		if replique:
			prochaine_replique = maintenant + 5000
		son_impact_sbire.rpc(point, e.source if replique else 0)
		if not vulnerable(autre):
			continue
		if e.ulti_course:
			get_parent().course.ultis.impact(e, autre)
		else:
			combat.blesser(autre, e.source, DEGATS.sbire, "heurté", e.direction * POUSSEE_SBIRE)

func deplacer_pot(n: int, e: Dictionary, delta: float) -> void:
	var venerarbre := get_parent().get_node("Venerarbre")
	var depart: Vector3 = e.position
	var fin: Vector3 = depart + e.direction * VITESSE_POT * delta
	var mur := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(depart, fin, 1))
	if not mur.is_empty():
		fin = mur.position
	e.position = fin
	for autre in adversaires(e.source):
		var point: Vector3 = venerarbre.cible_a_hauteur(autre, HAUTEUR_POT)
		if venerarbre.distance_projectile(autre, depart, fin, HAUTEUR_POT) > RAYON_POT:
			continue
		e.position = Geometry3D.get_closest_point_to_segment(point, depart, fin)
		eclabousser(n, e)
		return
	if not mur.is_empty():
		eclabousser(n, e)

func eclabousser(n: int, e: Dictionary) -> void:
	var venerarbre := get_parent().get_node("Venerarbre")
	# Les pommes endorment sans infliger de dégâts. Leur impact peut interrompre la visée.
	var menace := Menace.POMMES if e.type == "pot_pommes" else Menace.COMBAT
	for autre in adversaires(e.source):
		var point: Vector3 = venerarbre.cible_a_hauteur(autre, HAUTEUR_POT)
		if venerarbre.distance_projectile(autre, e.position, e.position, HAUTEUR_POT) <= RAYON_ECLABOUSSURE and vulnerable(autre, menace):
			ajouter(POTS[e.type], e.source, autre, point)
	retirer.rpc(n)

## Vitesse imposée au kart tiré vers son lanceur : elle faiblit à l'arrivée pour éviter le choc.
func traction_elastique(victime: Kart, lanceur: Kart) -> Vector3:
	if not lanceur:
		return Vector3.ZERO
	var ecart := lanceur.position - victime.position
	if ecart.length() <= ARRET_ELASTIQUE:
		return Vector3.ZERO
	ecart.y = 0
	return ecart.normalized() * minf(VITESSE_ELASTIQUE, ecart.length() * 4.0)

func synchroniser_projectile(n: int, e: Dictionary, delta: float) -> void:
	e.position_affichee = e.position
	e.sync -= delta
	if e.sync <= 0.0:
		e.sync += INTERVALLE_SYNC_SBIRE
		position_projectile.rpc(n, e.position, e.direction, e.pose_sol.get("normale", Vector3.UP))

@rpc("authority", "unreliable_ordered")
func position_projectile(n: int, pos: Vector3, direction: Vector3, haut: Vector3) -> void:
	if effets.has(n):
		effets[n].position = pos
		effets[n].direction = direction
		if effets[n].ulti_course:
			effets[n].pose_sol.normale = haut

@rpc("authority", "call_local", "reliable")
func son_impact_sbire(pos: Vector3, source := 0) -> void:
	impact_sbire.emit(pos)
	if source != 0:
		replique_sbire.emit(source)

## Les bots peuvent aussi se replacer directement, sans Combat.teleporter.
func interrompre_trajet_carbo(id: int) -> void:
	for e: Dictionary in effets.values():
		if e.type == "carbo" and e.has("trajets"):
			if e.source == id:
				e.trajets.clear()
			else:
				e.trajets.erase(id)

func trajet_interrompu(k: Kart, avant: Vector3, apres: Vector3) -> bool:
	var distance := avant.distance_to(apres)
	# Le retour manuel distant remet la vitesse à zéro sans RPC de téléportation.
	return distance > 8.0 or (distance > CONTACT and not k.is_multiplayer_authority() and k.velocity.is_zero_approx())

## Conserver les deux poses par adversaire pendant cette glissade seulement.
func touche_carbo(e: Dictionary, cible: Kart) -> bool:
	var id := int(str(cible.name))
	if e.touches.has(id):
		return false
	var source := kart(e.source)
	var fin: Vector3 = e.position
	var apres := position_cible(id, cible.position)
	var trajets: Dictionary = e.get_or_add("trajets", {})
	var precedent: Dictionary = trajets.get(id, {})
	var depart: Vector3 = precedent.get("source", fin)
	var avant: Vector3 = precedent.get("cible", apres)
	if trajet_interrompu(source, depart, fin) or trajet_interrompu(cible, avant, apres):
		depart = fin
		avant = apres
		precedent = {}
	var trajet := {"source": fin, "cible": apres, "debut": precedent.get("debut", e.age)}
	trajets[id] = trajet
	var contact := Balayage.croise(depart, fin, avant, apres, CONTACT)
	var haut := cible.haut_effets() * .42
	if not contact and not source.is_multiplayer_authority() and e.age - trajet.debut >= combat.RETARD_VISEE:
		# Combat enregistre les centres avant ce pas. Ne jamais remonter avant
		# le début de la glissade ou le dernier replacement de l'un des karts.
		var vue: Vector3 = combat.position_visee(cible.name, apres + haut) - haut
		trajet["vue"] = vue
		contact = Balayage.croise(depart, fin, precedent.get("vue", vue), vue, CONTACT)
	if not contact:
		return false
	# Même à portée sur deux niveaux voisins, le décor sépare les karts.
	var passage := PhysicsRayQueryParameters3D.create(fin + source.haut_effets() * .42, apres + haut, 1)
	passage.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(passage).is_empty()

func touche(e: Dictionary, cible: Kart) -> bool:
	if e.type == "carbo":
		return touche_carbo(e, cible)
	var id := int(str(cible.name))
	if e.type == "bras":
		var point := kart(e.source).to_local(position_cible(id, cible.position))
		if absf(point.z) >= CONTACT or absf(point.y) >= CONTACT or absf(point.x) > LONGUEUR_BRAS * minf(1, e.age / EXTENSION):
			return false
	elif e.type == "missile":
		if get_parent().get_node("Venerarbre").distance_projectile(id,
				e.get("position_precedente", e.position), e.position, 0.0) > CONTACT:
			return false
	else:
		var rayon: float = e.get("pose_sol", {}).get("rayon", RAYON_FLAQUE) if e.type == "flaque" else CONTACT
		if position_cible(id, cible.position).distance_to(e.position) > rayon:
			return false
	# Ne projeter sur la courbe que les contacts à portée.
	if not e.get("ulti_course", false):
		return true
	var ultis: RefCounted = get_parent().course.ultis
	var surface: Dictionary = ultis.surface_kart(kart(e.source)) if e.type == "bras" else e.pose_sol
	if not ultis.meme_branche(surface, id, e.position):
		return false
	return e.type != "missile" or ultis.libre(e.position + surface.normale * .48, cible.position + cible.haut_effets() * .48)

func impact(e: Dictionary, id: int) -> void:
	if e.ulti_course:
		get_parent().course.ultis.impact(e, id)
		return
	var pos := position_cible(id)
	match e.type:
		"mine":
			ajouter("ecran_pixelise", e.source, id, pos)
			combat.blesser(id, e.source, DEGATS.mine, "glitché")
		"boost":
			# Foncer sur un kart pendant le turbo l'élimine d'un coup.
			combat.blesser(id, e.source, combat.etats[id].pv, "gazé")
		"carbo", "bras":
			ajouter("paralyse", e.source, id, pos, Vector3.ZERO, PARALYSIE[e.type])
			combat.blesser(id, e.source, DEGATS[e.type], "renversé" if e.type == "carbo" else "frappé")
		"flaque":
			ajouter("commandes_folles", e.source, id, pos)
			combat.blesser(id, e.source, DEGATS_VOMI, "barbouillé")
		"missile": ajouter("ordres_remy", e.source, id, pos)


@rpc("authority", "call_local", "reliable")
func salve(n: int, id: int) -> void:
	if not effets.has(n):
		return
	var drone: Node3D = effets[n].visuel
	if drone:
		formes.flash_salve(drone)
	effet_declenche.emit("salve", id)
	if get_parent().journal and kart(id):
		print("Le drone mitraille ", kart(id).get_node("Pseudo").text)

func afficher_tirage(k: Kart, emprunt: String) -> void:
	formes.lancer(k, "aleatoire", Vector3.ZERO,
		{"temporaire": true, "duree": 1.75, "texte": emprunt})

func cibles_devant(id: int) -> Array[int]:
	var autres := adversaires(id)
	if get_parent().course:
		autres = autres.filter(func(autre): return get_parent().course.devant(id, autre))
	return autres

func position_cible(id: int, position_defaut := Vector3.ZERO) -> Vector3:
	# Les essais de géométrie utilisent également Pouvoirs sans scène de partie.
	var gestionnaire := get_parent().get_node_or_null("Venerarbre") if get_parent() else null
	return gestionnaire.cible(id) if gestionnaire else position_defaut
