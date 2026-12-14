extends Node3D

## Les repères frères SourcesJetons et CasesJetons donnent le pied des piles.
## Le Marker3D frère ArbreCroupier permet de placer et d'orienter le tronc côté piste.
## Arene délègue reinitialiser_decor() et synchroniser_decor(id) à ce nœud.

const RAYON := 1.15
const HAUTEUR := 1.45
const DECOR := 1
const JOUEURS := 2
const SOURCE := -1
const EN_VOL := -2
const ALTITUDE_VOL := 5.2
const INTERVALLE := 3.8
const PREMIERE_ATTENTE := 5.0
const VISUEL := preload("res://arenes/casino/visuel_croupier.gd")

enum Etape { ATTENTE, APPROCHE, PRISE, LEVAGE, TRAJET, SURVOL, DESCENTE,
	RELACHE, RETRAIT }

const DUREES := [INTERVALLE, 0.95, 0.36, 0.72, 1.75, 0.65, 0.76, 0.32, 0.85]

var _sources := PackedVector3Array()
var _cases := PackedVector3Array()
var _emplacements := PackedInt32Array()
var _corps: Array[StaticBody3D] = []
var _pairs_decor: Dictionary[int, bool] = {}
var _partie: Node
var _visuel: VISUEL
var _ancrage_son: Node3D
var _requete_decor: PhysicsShapeQueryParameters3D
var _requete_joueurs: PhysicsShapeQueryParameters3D
var _tirage := RandomNumberGenerator.new()

var _etape := Etape.ATTENTE
var _temps := 0.0
var _duree := PREMIERE_ATTENTE
var _pile := -1
var _case := -1
var _emplacement_origine := SOURCE
var _origine := Vector3.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_meta("fusion_exclue", true)
	if multiplayer.is_server():
		_tirage.randomize()
	_partie = get_parent().get_parent()
	_sources = _lire_marqueurs("SourcesJetons")
	_cases = _lire_marqueurs("CasesJetons")
	_emplacements.resize(_sources.size())
	_emplacements.fill(SOURCE)
	_installer_collisions()
	if DisplayServer.get_name() != "headless" and not OS.has_feature("dedicated_server"):
		_visuel = VISUEL.new()
		add_child(_visuel)
		var ancrage := get_parent().get_node_or_null("ArbreCroupier") as Marker3D
		var pose_arbre := Transform3D(Basis.IDENTITY, Vector3(13.5, 0.0, -25.0))
		if ancrage:
			pose_arbre = global_transform.affine_inverse() * ancrage.global_transform
		_visuel.installer(_sources.size(), pose_arbre, RAYON, HAUTEUR)
	_appliquer_piles()
	set_process(_visuel != null)
	set_physics_process(_partie != null and "phase" in _partie and not _sources.is_empty()
		and not _cases.is_empty())
	multiplayer.peer_disconnected.connect(func(id: int) -> void: _pairs_decor.erase(id))


func _lire_marqueurs(conteneur: String) -> PackedVector3Array:
	var points := PackedVector3Array()
	var groupe := get_parent().get_node_or_null(conteneur)
	if groupe:
		var marqueurs := groupe.get_children()
		marqueurs.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
		for enfant in marqueurs:
			if enfant is Marker3D:
				points.append(to_local(enfant.global_position))
	if points.is_empty():
		push_warning("MainCroupier : aucun Marker3D dans " + conteneur)
	return points


func _installer_collisions() -> void:
	var forme := _cylindre(RAYON, HAUTEUR)
	for i in _sources.size():
		var corps := StaticBody3D.new()
		corps.name = "Pile%d" % i
		corps.collision_layer = DECOR
		corps.collision_mask = 0
		var collision := CollisionShape3D.new()
		collision.shape = forme
		collision.position.y = HAUTEUR * 0.5
		corps.add_child(collision)
		add_child(corps)
		_corps.append(corps)
	# La requête décor commence au-dessus du tapis.
	_requete_decor = _requete(DECOR, _cylindre(RAYON + 0.08, HAUTEUR - 0.08))
	_requete_joueurs = _requete(JOUEURS, forme)


func _cylindre(rayon: float, hauteur: float) -> CylinderShape3D:
	var forme := CylinderShape3D.new()
	forme.radius = rayon
	forme.height = hauteur
	return forme


func _requete(masque: int, forme: Shape3D) -> PhysicsShapeQueryParameters3D:
	var requete := PhysicsShapeQueryParameters3D.new()
	requete.shape = forme
	requete.collision_mask = masque
	requete.margin = 0.0
	return requete


func _case_libre(indice: int) -> bool:
	var espace := get_world_3d().direct_space_state
	var base := _cases[indice]
	_requete_decor.transform = global_transform.translated_local(base + Vector3.UP * ((HAUTEUR + 0.08) * 0.5))
	return espace.intersect_shape(_requete_decor, 1).is_empty()


func _choisir_case() -> int:
	var libres: Array[int] = []
	for i in _cases.size():
		if not _emplacements.has(i):
			libres.append(i)
	while not libres.is_empty():
		var indice: int = libres.pop_at(_tirage.randi_range(0, libres.size() - 1))
		if _case_libre(indice):
			return indice
	return -1


func _commencer_transfert() -> void:
	var arrivee := _choisir_case()
	if arrivee == -1:
		_temps = 0.0
		return
	var prises: Array[int] = []
	var posees: Array[int] = []
	for i in _emplacements.size():
		if _emplacements[i] == SOURCE:
			prises.append(i)
		else:
			posees.append(i)
	# Garder une case libre pour continuer à redistribuer les piles lorsque
	# la grille contient moins de cases que les murs ne contiennent de piles.
	if (_cases.size() > 1 and posees.size() >= _cases.size() - 1) or prises.is_empty():
		prises = posees
	if prises.is_empty():
		_temps = 0.0
		return
	_pile = prises[_tirage.randi_range(0, prises.size() - 1)]
	_emplacement_origine = _emplacements[_pile]
	_origine = _position_posee(_pile)
	_case = arrivee
	_transition(Etape.APPROCHE)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		_temps = minf(_temps + delta, _duree)
		return
	if _partie.phase != "en_cours":
		if _pile >= 0:
			if _emplacements[_pile] == EN_VOL:
				_emplacements[_pile] = _emplacement_origine
			_pile = -1
			_case = -1
			_transition(Etape.ATTENTE, PREMIERE_ATTENTE)
		return
	_temps += delta
	if _temps < _duree:
		return
	match _etape:
		Etape.ATTENTE:
			_commencer_transfert()
		Etape.APPROCHE:
			_transition(Etape.PRISE)
		Etape.PRISE:
			_emplacements[_pile] = EN_VOL
			_transition(Etape.LEVAGE)
		Etape.LEVAGE:
			_transition(Etape.TRAJET)
		Etape.TRAJET:
			_transition(Etape.SURVOL)
		Etape.SURVOL:
			_transition(Etape.DESCENTE)
		Etape.DESCENTE:
			_ecraser_joueurs(_cases[_case])
			_emplacements[_pile] = _case
			_transition(Etape.RELACHE)
		Etape.RELACHE:
			_transition(Etape.RETRAIT)
		Etape.RETRAIT:
			_pile = -1
			_case = -1
			_transition(Etape.ATTENTE)


func _ecraser_joueurs(pied: Vector3) -> void:
	var karts := _partie.get_node("Karts")
	var arbre := _partie.get_node("Venerarbre")
	var combat := _partie.get_node("Combat")
	# Seul le corps piloté compte, même si le kart garé est sous la pile.
	var pilotes: Dictionary[Node3D, Kart] = {}
	for kart: Kart in karts.get_children():
		var id := int(str(kart.name))
		var corps: Node3D = arbre.personnages.get(id) if arbre.est_actif(id) else kart
		if corps:
			pilotes[corps] = kart
	if pilotes.is_empty():
		return
	_requete_joueurs.transform = global_transform.translated_local(pied + Vector3.UP * (HAUTEUR * 0.5))
	var espace := get_world_3d().direct_space_state
	# Compter aussi les personnages en attente de suppression dans ce pas physique.
	var maximum := karts.get_child_count() + arbre.get_child_count()
	for contact in espace.intersect_shape(_requete_joueurs, maximum):
		var kart: Kart = pilotes.get(contact.collider)
		if kart:
			combat.tuer_par_decor(kart, "fait écraser par le croupier")


func _transition(etape: Etape, duree := -1.0) -> void:
	_etape = etape
	_temps = 0.0
	_duree = DUREES[etape] if duree < 0.0 else duree
	_appliquer_piles()
	for id in _pairs_decor:
		_envoyer_etat(id)


## Appelé côté serveur au démarrage de la manche par Arene.reinitialiser_decor().
func reinitialiser_decor() -> void:
	if not multiplayer.is_server():
		return
	_emplacements.fill(SOURCE)
	_pile = -1
	_case = -1
	_transition(Etape.ATTENTE, PREMIERE_ATTENTE)


## Appelé côté serveur par Arene.synchroniser_decor(id), après charger_arene.rpc_id.
## Les transitions suivantes utilisent le même canal fiable que charger_arene :
## le pair peut les recevoir avant l'inscription de son kart, scène déjà chargée.
func synchroniser_decor(id: int) -> void:
	if not multiplayer.is_server() or not multiplayer.get_peers().has(id):
		return
	_pairs_decor[id] = true
	_envoyer_etat(id)


func _envoyer_etat(id: int) -> void:
	_recevoir_etat.rpc_id(id, _emplacements, _etape, _pile, _case,
		_origine, _temps, _duree)


@rpc("authority", "reliable")
func _recevoir_etat(emplacements: PackedInt32Array, etape: Etape, pile: int, case_cible: int,
		origine: Vector3, temps: float, duree: float) -> void:
	if emplacements.size() != _corps.size():
		push_error("MainCroupier : les repères SourcesJetons diffèrent du serveur")
		return
	_emplacements = emplacements
	_etape = etape
	_pile = pile
	_case = case_cible
	_origine = origine
	_temps = temps
	_duree = duree
	_appliquer_piles()


func _position_posee(i: int) -> Vector3:
	var indice := _emplacements[i]
	return _sources[i] if indice == SOURCE else _cases[indice]


func _appliquer_piles() -> void:
	for i in _corps.size():
		var posee := _emplacements[i] != EN_VOL
		var corps := _corps[i]
		corps.collision_layer = DECOR if posee else 0
		if posee:
			corps.position = _position_posee(i)
		if _visuel:
			_visuel.poser_pile(i, corps.position, posee or i == _pile)
	# Transition serveur et RPC client. Ne pas rejouer le levage à la connexion.
	if _etape == Etape.LEVAGE and _temps == 0.0:
		var voix := _partie.get_node_or_null("Voix")
		if voix:
			if not _ancrage_son:
				_ancrage_son = Node3D.new()
				add_child(_ancrage_son)
				set_process(true)
			_ancrage_son.position = _origine + Vector3.UP * HAUTEUR
			voix.jetons(_ancrage_son)
	_actualiser_visuel(0.0)


func _process(_delta: float) -> void:
	_actualiser_visuel(Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second)


func _hauteur_descente(progression: float) -> float:
	return ALTITUDE_VOL * (1.0 - smoothstep(0.0, 1.0, progression))


func _actualiser_visuel(interpolation: float) -> void:
	if not _visuel and not _ancrage_son:
		return
	if _pile == -1:
		if _visuel:
			_visuel.masquer_main()
		return
	var t := minf((_temps + interpolation) / _duree, 1.0)
	var mouvement := smoothstep(0.0, 1.0, t)
	var cible := _cases[_case]
	var ancrage := cible
	var hauteur := 0.0
	var prise := 1.0
	match _etape:
		Etape.APPROCHE:
			ancrage = _origine - Vector3.BACK * (1.0 - mouvement) * 2.5
			hauteur = ALTITUDE_VOL * (1.0 - mouvement)
			prise = 0.0
		Etape.PRISE:
			ancrage = _origine
			prise = mouvement
		Etape.LEVAGE:
			ancrage = _origine
			hauteur = ALTITUDE_VOL * mouvement
		Etape.TRAJET:
			ancrage = _origine.lerp(cible, mouvement)
			hauteur = ALTITUDE_VOL + 0.9 * sin(t * PI)
		Etape.SURVOL:
			hauteur = ALTITUDE_VOL
		Etape.DESCENTE:
			hauteur = _hauteur_descente(t)
		Etape.RELACHE:
			prise = 1.0 - mouvement
		Etape.RETRAIT:
			ancrage += Vector3.BACK * mouvement * 2.5
			hauteur = ALTITUDE_VOL * mouvement
			prise = 0.0
	var pose := ancrage + Vector3.UP * hauteur
	if _ancrage_son:
		_ancrage_son.position = pose + Vector3.UP * HAUTEUR
	if not _visuel:
		return
	_visuel.animer_main(pose, prise, cible, _etape < Etape.RELACHE, _temps + interpolation)
	if _emplacements[_pile] == EN_VOL:
		_visuel.poser_pile(_pile, pose, true)
