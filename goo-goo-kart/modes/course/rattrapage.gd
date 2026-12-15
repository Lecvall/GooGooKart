## Le serveur choisit les objets et le verrouillage. L'état de Combat transporte
## aussi la cible pour les spectateurs, la prédiction et les arrivées en cours.
extends RefCounted

const TURBO := "Turbo"
const TRIPLE := "Triple turbo"
const AIMANT := "Aspiration"
const OBJETS := [TURBO, TRIPLE, AIMANT]
# Lignes par retard croissant, colonnes dans l'ordre d'OBJETS, en %.
const POIDS := [[85, 0, 15], [45, 20, 35], [15, 50, 35], [0, 75, 25]]
const DUREE := 3.2
const ATTENTE := 5.0
var course: Node
var combat: Node
var flux := {}

func _init(gestion: Node) -> void:
	course = gestion
	combat = course.partie.get_node("Combat")

static func palier(rang: int, total: int, retard: float) -> int:
	if rang <= 1:
		return -1
	var relatif := float(rang - 1) / (total - 1)
	if retard >= 3.0:
		return 3
	if relatif >= 0.75 or retard >= 1.5:
		return 2
	return 1 if relatif >= 0.4 or retard >= 0.75 else 0

func progression(e: Dictionary) -> float:
	var longueur: float = course.piste.curve.get_baked_length()
	return course.tours * longueur if e.temps else (e.tour - 1) * longueur + e.distance

func donner(id: int, e: Dictionary) -> bool:
	if course.partie.est_fantome(id) or not course.actif(id) or e.get("cible", 0):
		return false
	var distance := progression(course.pilotes[id])
	var tete := distance
	var rang := 1
	var total := 0
	for pilote: Dictionary in course.pilotes.values():
		if pilote.abandon or course.partie.est_fantome(pilote.id):
			continue
		total += 1
		var d := progression(pilote)
		tete = maxf(tete, d)
		if d > distance:
			rang += 1
	var k: Kart = combat.karts.get_node(str(id))
	var p := palier(rang, total, (tete - distance) / k.stats.vitesse_max)
	if p < 0:
		return false # Le premier laisse le cube aux poursuivants.
	e.arme = OBJETS[combat.hasard.rand_weighted(PackedFloat32Array(POIDS[p]))]
	e.fort = p >= 2
	e.attente = ATTENTE
	if e.arme == AIMANT and cible(k) == 0:
		# Pas de sillage accessible, en particulier après l'arrivée du leader.
		e.arme = TRIPLE if e.fort else TURBO
	e.charges = 3 if e.arme == TRIPLE else 1
	return true

func visible_depuis(k: Kart, autre: Kart) -> bool:
	var vers := autre.global_position - k.global_position
	var distance := vers.length()
	if distance < 1.0 or distance > 24.0 * sqrt(course.facteur):
		return false
	# Regarder devant et dans le sillage de l'autre, même en plafond.
	if -k.global_basis.z.dot(vers) < 0.82 * distance or -autre.global_basis.z.dot(vers) < 0.7 * distance:
		return false
	return course.ultis.libre(k.global_position + k.haut_effets() * 0.65,
		autre.global_position + autre.haut_effets() * 0.65)

func cible(k: Kart) -> int:
	var meilleur := 0
	var distance := INF
	var surface: Dictionary = course.ultis.surface_kart(k)
	for id: int in course.pilotes:
		if course.partie.est_fantome(id) or not course.actif(id):
			continue
		var autre: Kart = combat.karts.get_node(str(id))
		if autre == k:
			continue
		var d := k.position.distance_squared_to(autre.position)
		if d < distance and visible_depuis(k, autre) and course.ultis.meme_branche(surface, id, k.position):
			meilleur = id
			distance = d
	return meilleur

func utiliser(id: int, k: Kart, e: Dictionary) -> void:
	if k.paralyse or k.evanoui or k.vitesse_avant < 0 or not course.dans_le_sens(k):
		return
	match e.arme:
		TURBO, TRIPLE:
			if k.turbo_actif():
				return
			k.turbo(1.45 / sqrt(course.facteur))
		AIMANT:
			var verrou := cible(k)
			if not verrou:
				return
			e.cible = verrou
			e.restant = DUREE
		_:
			return
	e.charges -= 1
	if not e.charges:
		e.arme = ""
	combat.publier(id)

func avancer(delta: float) -> void:
	for id: int in combat.etats:
		var e: Dictionary = combat.etats[id]
		var k := combat.karts.get_node_or_null(str(id)) as Kart
		if not k:
			continue
		k.aspiration = Vector3.ZERO
		if course.partie.serveur and e.arme == AIMANT and course.actif(id):
			e.attente -= delta
			if e.attente <= 0 and not cible(k):
				e.arme = TURBO
				combat.publier(id)
		var verrou: int = e.get("cible", 0)
		if not verrou:
			continue
		var autre := combat.karts.get_node_or_null(str(verrou)) as Kart
		if course.partie.serveur:
			e.restant -= delta
			if (e.restant <= 0 or not course.actif(id) or not course.actif(verrou)
					or not autre or k.paralyse or k.evanoui or not visible_depuis(k, autre)
					or not course.ultis.meme_branche(course.ultis.surface_kart(k), verrou, k.position)):
				e.cible = 0
				combat.publier(id)
				continue
		if autre and course.partie.phase == "en_cours":
			k.aspiration = (autre.position - k.position).normalized() * (0.42 if e.fort else 0.30)

func animer() -> void:
	for id: int in flux.keys():
		if not combat.etats.get(id, {}).get("cible", 0) or course.partie.phase != "en_cours":
			flux[id].queue_free()
			flux.erase(id)
	if course.partie.phase != "en_cours":
		return
	for id: int in combat.etats:
		var verrou: int = combat.etats[id].get("cible", 0)
		if not verrou:
			continue
		var k := combat.karts.get_node_or_null(str(id)) as Kart
		var autre := combat.karts.get_node_or_null(str(verrou)) as Kart
		if not k or not autre:
			continue
		if not flux.has(id):
			flux[id] = preload("res://effets/aspiration.gd").new()
			course.add_child(flux[id])
			if course.multiplayer.get_unique_id() in [id, verrou]:
				flux[id].souffler()
		flux[id].dessiner(k.global_position, autre.global_position, k.haut_effets())
