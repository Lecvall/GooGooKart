## Klaxon : pour rire en Bataille. En Course, klaxonner juste après une figure ou
## un vol d'aura (près de sa victime) rapporte une fois +5 d'aura.
## Le joueur ne fait que demander ; le serveur décide et fait jouer le son partout.
extends Node

## Un klaxon par seconde au plus : à huit, le spam deviendrait vite pénible.
const ATTENTE_MS := 1000
## Après un vol, la récompense exige de klaxonner à cette distance de la victime.
const PORTEE_VOL := 20.0
const DUREE_TEXTE := 0.72
## Chaque pilote a son klaxon, plus ou moins aigu.
const HAUTEURS := {&"googoo": 1.0, &"hmigo": 1.12, &"remy": 0.9, &"margeniol": 0.8,
	&"vinaigre": 1.06, &"carbo": 0.72, &"dj_alpinus": 1.26}
const JAUNE := Color("#ffd451")

var _prochain := {}

@onready var partie: Node = get_parent()

func _process(_delta: float) -> void:
	# En revue, le kart local est caché sur la grille : il ne klaxonne pas.
	if partie.commandes_locales_suspendues or not partie.revue.is_empty() or not Input.is_action_just_pressed("p1_klaxon"):
		return
	if not partie.has_node("Karts/" + str(multiplayer.get_unique_id())):
		return
	if multiplayer.is_server():
		klaxonner(multiplayer.get_unique_id())
	else:
		demander.rpc_id(1)

@rpc("any_peer", "reliable")
func demander() -> void:
	if multiplayer.is_server():
		klaxonner(multiplayer.get_remote_sender_id())

## Serveur. Renvoie vrai si le klaxon a sonné (hors attente).
func klaxonner(id: int) -> bool:
	var kart := partie.get_node_or_null("Karts/" + str(id)) as Kart
	if not kart or not kart.visible or partie.est_fantome(id):
		return false
	var maintenant := Time.get_ticks_msec()
	if maintenant < int(_prochain.get(id, 0)):
		return false
	_prochain[id] = maintenant + ATTENTE_MS
	if partie.course and partie.course.actif(id) and _assez_pres(kart):
		kart.aura.klaxonner()
	jouer.rpc(id)
	return true

func _assez_pres(kart: Kart) -> bool:
	var cible: int = kart.aura.klaxon_cible
	if cible == 0:
		return true
	var victime := partie.get_node_or_null("Karts/" + str(cible)) as Node3D
	return victime != null and victime.global_position.distance_to(kart.global_position) <= PORTEE_VOL

@rpc("authority", "call_local", "reliable")
func jouer(id: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var kart := partie.get_node_or_null("Karts/" + str(id)) as Kart
	if not kart:
		return
	var hauteur: float = HAUTEURS.get(kart.get_meta("pilote", &""), 1.0)
	if id == multiplayer.get_unique_id():
		Sons.jouer("klaxon", -2.0, hauteur)
	else:
		Sons.jouer_en("klaxon", kart.global_position, -2.0, hauteur)
	var combat: Node = partie.get_node("Combat")
	var visuel: Node3D = combat.pouvoirs.formes.lancer(combat, "degats", kart.position,
		{"temporaire": true, "duree": DUREE_TEXTE, "texte": "POUET !"})
	var texte = visuel.get("texte") if visuel else null
	if texte is Label3D:
		texte.modulate = JAUNE
