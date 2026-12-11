extends Node3D

signal effet_declenche(type: String, joueur: int) # Accroche audio. « brouille » est émis chez la victime pour le son à l’écran.
signal impact_sbire(position_impact: Vector3) # Accroche audio spatiale pour chaque rebond ou contact.
signal pot_casse(position_impact: Vector3) # Accroche audio spatiale.
signal atterrissage_faaah(position_impact: Vector3) # Accroche audio spatiale.

const Pilotes := preload("res://karts/pilotes.gd")
const TIRAGES := ["googoo", "hmigo", "remy", "margeniol", "carbo", "vinaigre", "dj_alpinus"]
const DUREES := {"boost":2.0, "popups":2.5, "bouclier":6.0, "mine":30.0, "ecran_pixelise":3.0,
	"flaque":10.0, "commandes_folles":3.0, "bras":1.2, "missile":5.0, "ordres_remy":6.0,
	"drone":12.0, "carbo":4.0, "sbire":6.0, "onde":0.6, "brouille":6.0, "ralenti_sbire":1.0,
	"pot_fraises":1.5, "pot_pommes":1.5, "elastique":2.0, "evanoui":5.0,
	"faaah":3.0, "lawin":5.0}
# Délai laissé au message de retrait du serveur avant qu'un client retire seul un effet expiré.
const MARGE_RETRAIT := 0.5
const NOMBRE_SBIRES := 4
const VITESSE_SBIRE := 14.0
const HAUTEUR_SBIRE := 0.65
const RAYON_SBIRE := 1.35
const INTERVALLE_CONTACT_SBIRE := 1.0
const INTERVALLE_SYNC_SBIRE := 0.1
const POUSSEE_SBIRE := 3.0
const VITESSE_RALENTIE := 0.55
const RAYON_ONDE := 14.0
const ORDRES := ["À GAUCHE !", "FREINE !", "SAUTE !", "TOUT DROIT !"]
const INTERVALLE_ORDRE := 1.5
const INTERVALLE_SALVE := 2.0
const TRANSFERT := 0.8
const CONTACT := 2.1
const RAYON_FLAQUE := 2.5
const DISTANCE_MINE := 8.0
const DEPOT := 2.2
const LONGUEUR_BRAS := 7.0
const EXTENSION := 0.5
const VITESSE_MISSILE := 18.0
const DEGATS := {"mine":25, "carbo":35, "drone":12, "sbire":15}
const PARALYSIE := {"bras":2.5, "carbo":2.0}
const HAUTEUR_DEPOT := 12.0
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
const DEGATS_FAAAH := 40
const POUSSEE_FAAAH := 6.0
const VIOLET_FAAAH := Color("#9b3dff")
# Sauce Lawin : le pilote crache du feu devant lui. Le jet s'élargit avec la distance.
const PORTEE_LAWIN := 8.0
const LARGEUR_LAWIN := 0.9
const OUVERTURE_LAWIN := 0.27 # Élargissement par mètre, de chaque côté.
const DEGATS_LAWIN := 8
const INTERVALLE_LAWIN := 0.4
const POUSSEE_LAWIN := 2.0
const VISUELS := preload("res://partie/formes_pouvoirs.gd")

@onready var combat := $"../Combat"
@onready var karts := $"../Karts"
var pilotes := {}
var prochain := {}
var recharge := {}
var effets := {}
var numero := 0
var formes := VISUELS.new()
var tirage_affiche := ""
var debut_tirage := 0
var indicateur_brouille: CanvasLayer
var appui_googoo_time := false
var visee_arriere := false

func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		indicateur_brouille = formes.creer_indicateur_brouille()
		add_child(indicateur_brouille)
		prechauffer_visuels()

func prechauffer_visuels() -> void:
	await formes.prechauffer(self)

func kart(id: int) -> Kart:
	return karts.get_node_or_null(str(id)) as Kart

func inscrire(id: int, indice: int) -> void:
	pilotes[id] = String(Pilotes.id(indice) if Pilotes.valide(indice) else Pilotes.id(0))
	preparer(id)
	if id < 0:
		return
	for n: int in effets:
		var e: Dictionary = effets[n]
		creer.rpc_id(id, n, e.type, e.source, e.cible, e.position, e.restant, e.direction)
		if e.ordre >= 0:
			ordonner.rpc_id(id, n, e.ordre)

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
		if autre != id and combat.etats[autre].pv > 0:
			autres.append(autre)
	return autres

@rpc("any_peer", "reliable")
func activer(arriere: bool) -> void:
	activer_pour(multiplayer.get_remote_sender_id(), arriere)

func activer_pour(id: int, arriere: bool) -> void:
	if not multiplayer.is_server() or get_parent().phase != "en_cours":
		return
	if get_parent().course and not get_parent().course.actif(id):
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
	match type:
		"googoo": ajouter("flaque", id, id, point_depot(k))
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
				ajouter("sbire", id, 0, depart, direction)
		"dj_alpinus": ajouter("onde", id, 0, k.position)
		"remy":
			var cible := 0
			var distance := INF
			for autre in adversaires(id):
				var trajet := kart(autre).position - k.position
				if trajet.dot(dir) > 0 and trajet.length_squared() < distance:
					distance = trajet.length_squared()
					cible = autre
			ajouter("missile", id, cible, k.position, dir)
		"margeniol":
			var autres := cibles_devant(id)
			if autres.is_empty():
				return
			var cible: int = autres.pick_random()
			if vulnerable(cible):
				ajouter("drone", id, cible, kart(cible).position)
	if get_parent().journal:
		print("Pouvoir activé ", type)
	var perso: String = pilotes[id]
	var secondes: int = Pilotes.fiche_par_id(perso).recharge
	prochain[id] = tirer_pouvoir() if perso == "aleatoire" else perso
	recharge[id] = Time.get_ticks_msec() + secondes * 1000
	if id > 0:
		fiche.rpc_id(id, perso, prochain[id], secondes)

func point_depot(k: Kart, cote := 1.0) -> Vector3:
	var origine := k.position + k.basis.z * DEPOT * cote + Vector3.UP
	var sol := PhysicsRayQueryParameters3D.create(origine, origine + Vector3.DOWN * HAUTEUR_DEPOT, 1)
	var impact := get_world_3d().direct_space_state.intersect_ray(sol)
	return impact.get("position", k.position)

func objet(id: int, arme: String, cote_mine := 1.0, direction := Vector3.FORWARD) -> void:
	var k := kart(id)
	match arme:
		"Eau gazeuse à prouts": ajouter("boost", id, id, k.position)
		"Bouclier": ajouter("bouclier", id, id, k.position)
		"Mine glitch": ajouter("mine", id, id, point_depot(k, cote_mine))
		"Confiture de fraises": ajouter("pot_fraises", id, 0, k.position + Vector3.UP * HAUTEUR_POT, direction)
		"Confiture de pommes": ajouter("pot_pommes", id, 0, k.position + Vector3.UP * HAUTEUR_POT, direction)
		"Crâne FAAAH": ajouter("faaah", id, id, k.position)
		"Sauce Lawin": ajouter("lawin", id, id, k.position)
		"Salve de pop-ups":
			if get_parent().course and get_parent().journal:
				var ordre := PackedStringArray()
				for ligne: Dictionary in get_parent().course.lignes:
					ordre.append(ligne.pseudo)
				print("Salve course ", k.get_node("Pseudo").text, " ordre ", ",".join(ordre))
			for autre in cibles_devant(id):
				# Une salve ne prolonge pas celle déjà à l'écran, et n'use pas le bouclier pour rien.
				if not actif(autre, "popups") and vulnerable(autre):
					ajouter("popups", id, autre, kart(autre).position)

func actif(id: int, type: String) -> bool:
	for n: int in effets:
		var e: Dictionary = effets[n]
		if e.type == type and e.cible == id:
			return true
	return false

func vulnerable(id: int) -> bool:
	if get_parent().course and not get_parent().course.actif(id):
		return false
	if not combat.etats.has(id) or combat.etats[id].pv <= 0 or Time.get_ticks_msec() < combat.etats[id].protection:
		return false
	for n: int in effets:
		if effets[n].type == "bouclier" and effets[n].cible == id:
			if get_parent().journal:
				print("Coup annulé par le bouclier")
			retirer.rpc(n)
			return false
	return true

func ajouter(type: String, source: int, cible: int, position_effet: Vector3, direction := Vector3.ZERO, duree := -1.0) -> void:
	if type not in ["mine", "flaque", "missile", "drone", "sbire", "onde"] and not POTS.has(type):
		for n: int in effets.keys():
			if effets[n].type == type and effets[n].cible == cible:
				retirer.rpc(n)
	numero += 1
	creer.rpc(numero, type, source, cible, position_effet, DUREES[type] if duree < 0 else duree, direction)
	if type == "ordres_remy":
		ordonner.rpc(numero, randi_range(0, ORDRES.size()-1))

@rpc("authority", "call_local", "reliable")
func creer(n: int, type: String, source: int, cible: int, pos: Vector3, duree: float, direction: Vector3) -> void:
	if effets.has(n):
		return
	var visuel := formes.lancer(self, type, pos, {"duree": duree, "rayon": RAYON_FLAQUE if type == "flaque" else 1.0})
	if visuel and type == "mine":
		visuel.hide()
	effets[n] = {"type":type, "source":source, "cible":cible, "position":pos, "direction":direction,
		"restant":duree, "age":DUREES.onde - duree if type == "onde" else 0.0, "visuel":visuel, "touches":{}, "ordre":-1,
		"prochain_ordre":INTERVALLE_ORDRE, "salve":INTERVALLE_SALVE, "transfert":0.0,
		"position_affichee":pos, "sync":INTERVALLE_SYNC_SBIRE}
	if type in ["boost","carbo"] and kart(cible) and kart(cible).is_multiplayer_authority():
		# Le sens se lit avant le turbo, qui modifie la vitesse.
		var sens := kart(cible).sens_turbo()
		kart(cible).turbo(duree)
		if type == "boost":
			kart(cible).pousser(-kart(cible).global_basis.z * IMPULSION_BOISSON * sens)
	if type == "faaah" and kart(cible) and kart(cible).is_multiplayer_authority():
		var elan := kart(cible).velocity
		kart(cible).propulser(Vector3(elan.x, SAUT_FAAAH, elan.z))
	if type == "evanoui" and kart(cible):
		kart(cible).coups_reveil = 0
	if type == "brouille" and cible == multiplayer.get_unique_id() and indicateur_brouille:
		indicateur_brouille.show()
	if type != "brouille" or cible == multiplayer.get_unique_id():
		effet_declenche.emit(type, cible)
	var emprunt: String = {"flaque":"googoo", "bras":"hmigo", "missile":"remy",
		"drone":"margeniol", "carbo":"carbo", "sbire":"vinaigre", "onde":"dj_alpinus"}.get(type, "")
	var lanceur := kart(source)
	if not emprunt.is_empty() and source != multiplayer.get_unique_id() and lanceur and lanceur.skin and lanceur.skin.nom == "Aléatoire":
		# Une seule icône pour les quatre sbires d'une salve.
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
	if e.type == "bouclier" and get_parent().journal:
		print("Fin du bouclier")
	if e.visuel:
		if e.type == "bouclier":
			formes.lancer(self, "eclatement", e.visuel.position + Vector3.UP * .72,
				{"temporaire": true, "duree": .48, "rayon": 2.4 if e.restant > .16 else 1.65})
		formes.arreter(e.visuel)
	effets.erase(n)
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
	if e.type in ["boost","carbo"] and kart(e.cible) and kart(e.cible).is_multiplayer_authority() and not actif(e.cible, "boost") and not actif(e.cible, "carbo"):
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
func ordonner(n: int, ordre: int) -> void:
	if not effets.has(n):
		return
	effets[n].ordre = ordre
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

func nettoyer(id: int, mort := false) -> void:
	for n: int in effets.keys():
		var e: Dictionary = effets[n]
		var persiste: bool = mort and e.type in ["sbire", "onde", "brouille", "ralenti_sbire"]
		if e.cible == id or (e.source == id and not persiste):
			retirer.rpc(n)

func vider() -> void:
	for n: int in effets.keys():
		retirer.rpc(n)

func _input(evenement: InputEvent) -> void:
	if not evenement.is_action_pressed("googoo_time") or get_parent().phase != "en_cours":
		return
	var joueur := kart(multiplayer.get_unique_id())
	if joueur:
		# Conserve l’appui même si le bouton est relâché avant le prochain tick.
		appui_googoo_time = true
		visee_arriere = joueur.vitesse_avant < -0.5 or Input.is_action_pressed("p1_freiner")

func _physics_process(delta: float) -> void:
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
		if not pilote.is_multiplayer_authority():
			continue
		var id := int(str(pilote.name))
		var carbo := false
		var ralenti := false
		pilote.paralyse = false
		pilote.inverse = false
		pilote.evanoui = false
		pilote.traction = Vector3.ZERO
		for n: int in effets:
			var effet: Dictionary = effets[n]
			if effet.cible != id:
				continue
			match effet.type:
				"carbo": carbo = true
				"ralenti_sbire": ralenti = true
				"paralyse": pilote.paralyse = true
				"commandes_folles": pilote.inverse = true
				"evanoui": pilote.evanoui = true
				"elastique": pilote.traction = traction_elastique(pilote, kart(effet.source))
		if pilote.evanoui and pilote.coups_reveil == COUPS_REVEIL:
			# Une seule demande par évanouissement.
			pilote.coups_reveil += 1
			if multiplayer.is_server():
				reveiller_pour(id)
			else:
				reveiller.rpc_id(1)
		pilote.facteur_glisse = (VITESSE_CARBO if carbo else 1.0) * (VITESSE_RALENTIE if ralenti else 1.0)
		pilote.ordre = -1
	for n: int in effets.keys():
		if not effets.has(n):
			continue
		var e: Dictionary = effets[n]
		e.age += delta
		e.restant -= delta
		if multiplayer.is_server() and e.restant <= 0:
			if e.type == "onde":
				propager_onde(e)
			if e.type == "faaah":
				# Envol empêché ou atterrissage manqué : le crâne frappe quand même.
				ecraser(n, e)
				continue
			if e.type == "drone" and e.age >= e.salve:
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
			if cible:
				e.direction = e.position.direction_to(cible.position)
			e.position += e.direction * VITESSE_MISSILE * delta
		elif POTS.has(e.type):
			if multiplayer.is_server():
				deplacer_pot(n, e, delta)
				if not effets.has(n):
					continue
			else:
				e.position += e.direction * VITESSE_POT * delta
		elif cible and e.type not in ["flaque","mine"]:
			e.position = cible.position
		if e.type == "sbire":
			if multiplayer.is_server():
				deplacer_sbire(n, e, delta)
			else:
				var affichage: Vector3 = e.position_affichee
				var destination: Vector3 = e.position
				e.position_affichee = affichage.lerp(destination, 1.0 - exp(-delta / INTERVALLE_SYNC_SBIRE))
		if cible and cible.is_multiplayer_authority() and e.type == "ordres_remy":
			cible.ordre = e.ordre
		if e.visuel:
			formes.placer(e, cible, joueur, LONGUEUR_BRAS * minf(1, e.age / EXTENSION), DISTANCE_MINE, rayon_onde(e.age) if e.type == "onde" else 0.0, kart(e.source))
		if multiplayer.is_server():
			simuler(n, e)

func simuler(n: int, e: Dictionary) -> void:
	match e.type:
		"onde": propager_onde(e)
		"elastique":
			var lanceur := kart(e.source)
			var victime := kart(e.cible)
			if not lanceur or not victime or lanceur.position.distance_to(victime.position) <= ARRET_ELASTIQUE:
				retirer.rpc(n)
				if lanceur and victime and get_parent().journal:
					print(victime.get_node("Pseudo").text, " ramené près de ", lanceur.get_node("Pseudo").text)
				# Ramené au contact du lanceur : la confiture de fraise est mortelle.
				if lanceur and victime and vulnerable(e.cible):
					combat.blesser(e.cible, e.source, combat.etats[e.cible].pv, "confituré")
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
		"ordres_remy":
			if e.age >= e.prochain_ordre:
				e.prochain_ordre += INTERVALLE_ORDRE
				ordonner.rpc(n, (e.ordre + randi_range(1, ORDRES.size()-1)) % ORDRES.size())
		"drone":
			if e.age >= e.salve:
				e.salve += INTERVALLE_SALVE
				if vulnerable(e.cible):
					salve.rpc(n, e.cible)
					combat.blesser(e.cible, e.source, DEGATS.drone, "mitraillé")
			if effets.has(n) and e.age >= e.transfert:
				for autre in adversaires(e.cible):
					if kart(autre).position.distance_to(e.position) > CONTACT:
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
					if e.type == "flaque":
						e.touches.erase(autre)
					continue
				if e.touches.has(autre):
					continue
				e.touches[autre] = true
				if vulnerable(autre):
					impact(e, autre)
				if e.type in ["mine","missile"]:
					retirer.rpc(n)
					break

## Sauce Lawin : la cible est devant le cracheur, dans le jet qui s'élargit, sans mur entre eux.
func dans_le_feu(cracheur: Kart, cible: Kart) -> bool:
	var ecart := cracheur.to_local(cible.position)
	var devant := -ecart.z
	if devant < 0.3 or devant > PORTEE_LAWIN or absf(ecart.y) > 2.5:
		return false
	if absf(ecart.x) > LARGEUR_LAWIN + devant * OUVERTURE_LAWIN:
		return false
	var mur := PhysicsRayQueryParameters3D.create(cracheur.position + Vector3.UP * .8, cible.position + Vector3.UP * .8, 1)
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
		var ecart := kart(autre).position - centre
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

func rayon_onde(age: float) -> float:
	return RAYON_ONDE * clampf(age / DUREES.onde, 0.0, 1.0)

func propager_onde(e: Dictionary) -> void:
	var rayon := rayon_onde(e.age)
	for autre in adversaires(e.source):
		var pos := kart(autre).position
		if e.touches.has(autre) or Vector2(pos.x - e.position.x, pos.z - e.position.z).length() > rayon:
			continue
		e.touches[autre] = true
		if vulnerable(autre):
			ajouter("brouille", e.source, autre, pos)

func deplacer_sbire(n: int, e: Dictionary, delta: float) -> void:
	var depart: Vector3 = e.position
	var direction: Vector3 = e.direction
	var trajet := VITESSE_SBIRE * delta
	var fin := depart + direction * trajet
	var espace := get_world_3d().direct_space_state
	var collision := espace.intersect_ray(PhysicsRayQueryParameters3D.create(depart, fin, 1))
	if not collision.is_empty():
		var normale: Vector3 = collision.normal
		normale.y = 0
		normale = normale.normalized()
		if normale != Vector3.ZERO:
			e.direction = direction.bounce(normale)
			var point: Vector3 = collision.position
			var reste := maxf(0.0, trajet - depart.distance_to(point))
			fin = point + normale * 0.02 + e.direction * reste
			son_impact_sbire.rpc(point)
			if get_parent().journal:
				print("Rebond du sbire")
	# Suivre les petites variations du terrain et laisser les murs au rayon horizontal.
	var sol := espace.intersect_ray(PhysicsRayQueryParameters3D.create(fin, fin - Vector3.UP * 1.6, 1))
	if not sol.is_empty() and sol.normal.y > 0.5:
		fin.y = sol.position.y + HAUTEUR_SBIRE
	e.position = fin
	e.position_affichee = fin
	e.sync -= delta
	if e.sync <= 0.0:
		e.sync += INTERVALLE_SYNC_SBIRE
		position_sbire.rpc(n, fin, e.direction)
	for autre in adversaires(e.source):
		var point := kart(autre).position + Vector3.UP * HAUTEUR_SBIRE
		if Geometry3D.get_closest_point_to_segment(point, depart, fin).distance_to(point) > RAYON_SBIRE:
			continue
		if e.age < e.touches.get(autre, 0.0):
			continue
		e.touches[autre] = e.age + INTERVALLE_CONTACT_SBIRE
		son_impact_sbire.rpc(point)
		if not vulnerable(autre):
			continue
		if get_parent().course:
			ajouter("ralenti_sbire", e.source, autre, point)
		else:
			combat.blesser(autre, e.source, DEGATS.sbire, "heurté", e.direction * POUSSEE_SBIRE)

func deplacer_pot(n: int, e: Dictionary, delta: float) -> void:
	var depart: Vector3 = e.position
	var fin: Vector3 = depart + e.direction * VITESSE_POT * delta
	var mur := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(depart, fin, 1))
	if not mur.is_empty():
		fin = mur.position
	e.position = fin
	for autre in adversaires(e.source):
		var point := kart(autre).position + Vector3.UP * HAUTEUR_POT
		if Geometry3D.get_closest_point_to_segment(point, depart, fin).distance_to(point) > RAYON_POT:
			continue
		e.position = point
		eclabousser(n, e)
		return
	if not mur.is_empty():
		eclabousser(n, e)

func eclabousser(n: int, e: Dictionary) -> void:
	for autre in adversaires(e.source):
		var point := kart(autre).position + Vector3.UP * HAUTEUR_POT
		if point.distance_to(e.position) <= RAYON_ECLABOUSSURE and vulnerable(autre):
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

@rpc("authority", "unreliable_ordered")
func position_sbire(n: int, pos: Vector3, direction: Vector3) -> void:
	if effets.has(n):
		effets[n].position = pos
		effets[n].direction = direction

@rpc("authority", "call_local", "reliable")
func son_impact_sbire(pos: Vector3) -> void:
	impact_sbire.emit(pos)

func touche(e: Dictionary, cible: Kart) -> bool:
	if e.type == "bras":
		var point := kart(e.source).to_local(cible.position)
		return absf(point.z) < CONTACT and absf(point.y) < CONTACT and absf(point.x) <= LONGUEUR_BRAS * minf(1, e.age / EXTENSION)
	return cible.position.distance_to(e.position) <= (RAYON_FLAQUE if e.type == "flaque" else CONTACT)

func impact(e: Dictionary, id: int) -> void:
	var pos := kart(id).position
	match e.type:
		"mine":
			ajouter("ecran_pixelise", e.source, id, pos)
			combat.blesser(id, e.source, DEGATS.mine, "glitché")
		"boost":
			# Foncer sur un kart pendant le turbo l'élimine d'un coup.
			combat.blesser(id, e.source, combat.etats[id].pv, "gazé")
		"carbo", "bras":
			ajouter("paralyse", e.source, id, pos, Vector3.ZERO, PARALYSIE[e.type])
			if e.type == "carbo":
				combat.blesser(id, e.source, DEGATS.carbo, "renversé")
		"flaque": ajouter("commandes_folles", e.source, id, pos)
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
