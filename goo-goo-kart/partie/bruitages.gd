## Bruitages d'une partie : regarde l'état du jeu et joue les sons, sans jamais le modifier.
## Les karts des autres joueurs n'émettent aucun signal chez nous : on compare donc leur état
## d'une image à l'autre. Créé chez les joueurs seulement, avec le HUD.
extends Node

const MOTEUR_DB := -17.0
const CRISSEMENT_DB := -15.0
const ADVERSAIRE_DB := -9.0
## Sons joués à la création d'un effet de pouvoirs.gd.
const EFFETS := {"boost": "prouteur", "popups": "popups", "bouclier": "bouclier", "mine": "mine",
	"ecran_pixelise": "glitch", "flaque": "flaque", "commandes_folles": "fou", "bras": "bras",
	"paralyse": "paralyse", "missile": "missile", "drone": "drone", "salve": "salve",
	"carbo": "carbo", "sbire": "sbire", "onde": "onde", "brouille": "brouille", "ralenti_sbire": "couic",
	"pot_fraises": "pot", "pot_pommes": "pot", "elastique": "elastique", "evanoui": "ronfle",
	"faaah": "faaah", "lawin": "lawin", "mortier": "mortier"}

var partie: Node
var karts := {}  # kart -> état à l'image précédente
var vies := {}  # id -> {pv, arme}
var roquettes := {}
var boucliers := {}  # numéro d'effet -> durée restante
var phase := ""
var seconde := 0
var pret_a := 0
var recharge_en_cours := false
var ordre := -1
var recul := 0.0
var alerte_remy := 0.0
var course_vue := {}
var temps_moteur := 0.0
@onready var concurrents := partie.get_node("Karts")
@onready var moi := multiplayer.get_unique_id()
@onready var pouvoirs := partie.get_node("Pouvoirs")
@onready var combat := partie.get_node("Combat")

func _ready() -> void:
	concurrents.child_exiting_tree.connect(func(kart: Node): karts.erase(kart))
	pouvoirs.effet_declenche.connect(_effet)
	pouvoirs.impact_sbire.connect(func(point: Vector3): Sons.jouer_en("rebond", point))
	pouvoirs.pot_casse.connect(func(point: Vector3): Sons.jouer_en("splatch", point))
	pouvoirs.atterrissage_faaah.connect(func(point: Vector3): Sons.jouer_en("explosion", point, 4.0))
	pouvoirs.caca_ecrase.connect(func(point: Vector3): Sons.jouer_en("splotch", point, 3.0))
	combat.explosion.connect(func(centre: Vector3): Sons.jouer_en("explosion", centre, 4.0))
	combat.elimination.connect(_elimination)

func _process(delta: float) -> void:
	temps_moteur += delta
	var intervalle := 0.0
	if temps_moteur >= 0.05:
		intervalle = temps_moteur
		temps_moteur = 0.0
	for i in concurrents.get_child_count():
		var kart := concurrents.get_child(i) as Kart
		# En revue des bots, le kart local caché sur la grille reste muet.
		if kart.is_node_ready() and not (_local(kart) and not partie.revue.is_empty() and partie.revue_trace.is_empty()):
			_kart(kart, delta, intervalle)
	_vies()
	_armes()
	_deroule()
	_mon_kart(delta)

func _local(kart: Kart) -> bool:
	return str(kart.name) == str(moi)

func _ecoute_palier(kart: Kart) -> bool:
	if partie.revue.is_empty():
		return _local(kart) and not kart.fantome
	if partie.revue_medaille == "humain":
		return _local(kart)
	return str(kart.name) == str(partie.ids_bots_medailles.get(partie.revue_medaille, 0))

## Au casque pour notre kart, dans l'arène (et un peu moins fort) pour les autres.
func _sur(kart: Kart, nom: String, volume := 0.0, hauteur := 1.0) -> void:
	if kart.fantome:
		return
	if _local(kart):
		Sons.jouer(nom, volume, hauteur)
	else:
		Sons.jouer_en(nom, kart.global_position, volume + ADVERSAIRE_DB, hauteur)

# --------------------------------------------------------------------- karts

func _suivre(kart: Kart) -> Dictionary:
	var e := {"sol": true, "air": 0.0, "derape": false, "palier": 0, "turbo": false,
		"moteur": _boucle(kart, "moteur", MOTEUR_DB), "crissement": _boucle(kart, "crissement", CRISSEMENT_DB)}
	e.moteur.play()
	karts[kart] = e
	kart.saut.connect(func(): _sur(kart, "boip", -3.0))
	kart.replace.connect(func(): _sur(kart, "plop", -2.0))
	kart.choc.connect(func(force: float, _normale: Vector3): _choc(kart, force))
	return e

func _boucle(kart: Kart, nom: String, volume: float) -> AudioStreamPlayer3D:
	var lecteur := AudioStreamPlayer3D.new()
	lecteur.bus = "Sons"
	lecteur.stream = Sons.flux(nom)
	lecteur.stream.loop = true
	lecteur.volume_db = volume if _local(kart) else volume + ADVERSAIRE_DB
	lecteur.unit_size = 6.0
	lecteur.max_distance = 40.0
	# Aucune Area3D ne détourne le son : inutile de les chercher à chaque tick physique.
	lecteur.area_mask = 0
	kart.add_child(lecteur)
	return lecteur

func _kart(kart: Kart, delta: float, intervalle: float) -> void:
	var ancien_palier: int = karts.get(kart, {}).get("palier", 0)
	if kart.visible and kart.palier > ancien_palier and _ecoute_palier(kart):
		Sons.jouer("palier", -2.0, 0.85 + 0.2 * kart.palier)
	if kart.fantome:
		karts[kart] = {"palier": kart.palier}
		return
	var e: Dictionary = karts[kart] if karts.has(kart) else _suivre(kart)
	var vivant := kart.visible
	var turbo := kart.turbo_actif()
	var derape := kart.derape and kart.au_sol and vivant
	if e.moteur.playing != vivant:
		e.moteur.playing = vivant
	if intervalle > 0.0:
		var regime := 0.75 + 0.85 * clampf(absf(kart.ratio_vitesse()), 0.0, 1.6) + (0.25 if turbo else 0.0)
		e.moteur.pitch_scale = lerpf(e.moteur.pitch_scale, regime, 1.0 - exp(-8.0 * intervalle))
	if e.crissement.playing != derape:
		e.crissement.playing = derape
	if derape:
		e.crissement.pitch_scale = 0.9 + 0.12 * kart.palier
	if turbo and not e.turbo and vivant:
		_sur(kart, "turbo")
	if kart.au_sol and not e.sol and e.air > 0.3 and vivant:
		_sur(kart, "atterrissage", -4.0)
	e.air = 0.0 if kart.au_sol else e.air + delta
	e.sol = kart.au_sol
	e.palier = kart.palier
	e.turbo = turbo

func _choc(kart: Kart, force: float) -> void:
	if force < 3.0:
		return
	_sur(kart, "bonk", clampf(force - 10.0, -8.0, 0.0))

func _mon_kart(delta: float) -> void:
	var kart := pouvoirs.kart(moi) as Kart
	if not kart:
		return
	if kart.ordre >= 0 and kart.ordre != ordre:
		Sons.jouer("ordre", -10.0)
	ordre = kart.ordre
	recul = recul - delta if kart.vitesse_avant < -1.5 and kart.au_sol else 0.0
	if recul < 0.0:
		Sons.jouer("recul", -8.0)
		recul = 0.55
	_alerte_remy(kart, delta)

## Un Rémy à tête chercheuse nous vise : bip-bip de plus en plus rapide et aigu à son approche.
func _alerte_remy(kart: Kart, delta: float) -> void:
	var distance := INF
	for e: Dictionary in pouvoirs.effets.values():
		if e.type == "missile" and e.cible == moi:
			distance = minf(distance, e.position.distance_to(kart.global_position))
	if distance == INF or not kart.visible:
		alerte_remy = 0.0
		return
	alerte_remy -= delta
	if alerte_remy <= 0.0:
		var proche := clampf(1.0 - distance / 40.0, 0.0, 1.0)
		Sons.jouer("alerte_remy", -2.0 + 3.0 * proche, 1.0 + 0.25 * proche)
		alerte_remy = lerpf(0.55, 0.18, proche)

# -------------------------------------------------------------------- combat

func _vies() -> void:
	for id: int in combat.etats:
		var etat: Dictionary = combat.etats[id]
		var avant: Dictionary = vies.get(id, etat)
		if vies.has(id) and etat.pv == avant.pv and etat.arme == avant.arme:
			continue
		vies[id] = {"pv": etat.pv, "arme": etat.arme}
		var kart := pouvoirs.kart(id) as Kart
		if not kart:
			continue
		if etat.pv <= 0 and avant.pv > 0:
			_sur(kart, "mort_moi" if id == moi else "mort")
		elif etat.pv < avant.pv:
			_sur(kart, ["ouille", "aie"].pick_random())
		# Seulement pour nous : le son veut dire « tu as un objet ».
		if id == moi and avant.arme.is_empty() and not etat.arme.is_empty():
			Sons.jouer("ramassage", -3.0)

func _armes() -> void:
	for n: int in combat.roquettes:
		if not roquettes.has(n):
			var r: Dictionary = combat.roquettes[n]
			if r.tireur == moi:
				Sons.jouer("tir")
			else:
				Sons.jouer_en("tir", r.visuel.global_position)
	roquettes = combat.roquettes.duplicate()
	# Un bouclier qui disparaît avant l'heure vient d'encaisser un coup.
	for n: int in boucliers:
		var b: Dictionary = boucliers[n]
		if not pouvoirs.effets.has(n) and b.restant > 0.2 and partie.phase == "en_cours":
			_sur_effet("bouclier_casse", b)
	boucliers.clear()
	for n: int in pouvoirs.effets:
		var e: Dictionary = pouvoirs.effets[n]
		if e.type == "bouclier":
			boucliers[n] = {"restant": e.restant, "cible": e.cible, "source": e.source, "position": e.position}

func _effet(type: String, cible: int) -> void:
	if not EFFETS.has(type):
		return
	if type == "salve":
		var kart := pouvoirs.kart(cible) as Kart
		if kart:
			_sur(kart, EFFETS.salve)
		return
	# pouvoirs.gd range l'effet juste avant de l'annoncer.
	var avec_voix := type in ["flaque", "carbo", "onde", "sbire", "missile"]
	_sur_effet(EFFETS[type], pouvoirs.effets.values().back(), -5.0 if avec_voix else 0.0)

func _sur_effet(nom: String, e: Dictionary, volume := 0.0) -> void:
	if moi in [e.source, e.cible]:
		Sons.jouer(nom, volume)
	else:
		Sons.jouer_en(nom, e.position, volume - 3.0)

func _elimination(tireur: int, victime: int, _verbe: String) -> void:
	if tireur == moi and victime != moi:
		Sons.jouer("elimination")

# ---------------------------------------------------------- déroulé de partie

func _deroule() -> void:
	if partie.phase != phase:
		# Rien à la première image : on vient d'arriver dans une partie déjà lancée.
		if not phase.is_empty():
			if partie.phase == "en_cours":
				Sons.jouer("depart")
			elif partie.phase == "scores":
				Sons.jouer("victoire" if _gagne() else "defaite", 2.0)
		phase = partie.phase
	var restant := ceili(partie._temps_restant_ms() / 1000.0)
	if restant != seconde and restant > 0:
		if phase == "depart":
			Sons.jouer("compte")
		elif phase == "en_cours" and not partie.course and restant <= 10:
			Sons.jouer("tic", 0.0, 1.3 if restant <= 3 else 1.0)
	seconde = restant
	var fin_recharge: int = pouvoirs.recharge.get(moi, 0)
	if fin_recharge > pret_a and pouvoirs.secondes_recharge(moi) > 1:
		Sons.jouer("gougou", -4.0)
		recharge_en_cours = true
	elif recharge_en_cours and pouvoirs.secondes_recharge(moi) == 0:
		Sons.jouer("pret")
		recharge_en_cours = false
	pret_a = fin_recharge
	if partie.course:
		_course()

func _gagne() -> bool:
	for ligne: Dictionary in partie.resultat.get("lignes", []):
		if ligne.get("id") == moi:
			return ligne.get("gagnant", ligne.get("temps", 0) > 0 and ligne == partie.resultat.lignes[0])
	return false

func _course() -> void:
	for ligne: Dictionary in partie.course.lignes:
		if ligne.id != moi:
			continue
		if phase == "en_cours" and not course_vue.is_empty():
			if ligne.temps and not course_vue.temps:
				Sons.jouer("elimination")
			elif ligne.tour > course_vue.tour:
				Sons.jouer("tour")
			elif ligne.inverse and not course_vue.inverse:
				Sons.jouer("recul", 0.0, 0.7)
		course_vue = ligne
