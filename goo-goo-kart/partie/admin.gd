## Commandes de diagnostic : aucune décision de gameplay côté client.
extends Node

signal reponse(texte: String, autorise: bool)
const COMMANDES := {"arbre": "Donner le pouvoir du Vénérarbre", "bouclier": "Donner un bouclier", "recharge": "Recharger le Googoo time", "ajouter_bot": "Ajouter un bot", "retirer_bot": "Retirer un bot", "invincible": "Invincible", "invisible": "Invisible"}
var invincibles := {}
var invisibles := {}

func protege(id: int) -> bool:
	return invincibles.has(id)

func ciblable(id: int) -> bool:
	return not invisibles.has(id)

func raison_bot(commande: String) -> String:
	var p := get_parent()
	if commande == "ajouter_bot" and p.effectif() >= mini(p.maximum, 8):
		return "Salon complet"
	if commande == "retirer_bot" and p._bots().is_empty():
		return "Aucun bot"
	return ""

func oublier(id: int) -> void:
	invincibles.erase(id)
	invisibles.erase(id)
	if multiplayer.is_server():
		publier_modes()

func reinitialiser() -> void:
	invincibles.clear()
	invisibles.clear()
	if multiplayer.is_server():
		publier_modes()

func publier_modes() -> void:
	modes.rpc(invincibles, invisibles)

@rpc("authority", "call_local", "reliable")
func modes(proteges: Dictionary, caches: Dictionary) -> void:
	invincibles = proteges.duplicate()
	invisibles = caches.duplicate()
	afficher()

func afficher() -> void:
	var p := get_parent()
	for kart in p.get_node("Karts").get_children():
		var id := int(str(kart.name))
		# Masquer seulement le rendu conserve physique, classement et simulation.
		var montre := ciblable(id) or id == multiplayer.get_unique_id()
		# En revue des bots, le kart local reste sur la grille sans être dessiné.
		if id == multiplayer.get_unique_id() and not p.revue.is_empty() and p.revue_trace.is_empty():
			montre = false
		for enfant in kart.get_children():
			if enfant is Node3D and enfant is not Camera3D:
				if not montre:
					if not enfant.has_meta("admin_visible"):
						enfant.set_meta("admin_visible", enfant.visible)
					enfant.visible = false
				elif enfant.has_meta("admin_visible"):
					enfant.visible = enfant.get_meta("admin_visible")
					enfant.remove_meta("admin_visible")
		var pieton: Node3D = p.get_node("Venerarbre").personnages.get(id)
		if pieton:
			pieton.visible = montre

func _process(_delta: float) -> void:
	afficher()
var autorises := {}
var essais := {}
var derniers := {}
var total_essais := 0
var valide := false
var disponible := false

func _ready() -> void:
	multiplayer.peer_disconnected.connect(func(id: int):
		autorises.erase(id)
		derniers.erase(id))

func authentifier(id: int, code: String) -> bool:
	# Seul le joueur local bénéficie de l'accès sans secret.
	if id == 1 and not get_parent().serveur:
		return true
	if autorises.has(id):
		return true
	var secret := OS.get_environment("GOOGOOKART_ADMIN")
	if secret.is_empty() or code.is_empty() or code.length() > 256 or essais.get(id, 0) >= 5 or total_essais >= 100:
		return false
	essais[id] = essais.get(id, 0) + 1
	total_essais += 1
	if code == secret:
		autorises[id] = true
		return true
	return false

## Consultation sans tentative d'authentification ni consommation du quota.
func consulter() -> void:
	if multiplayer.is_server():
		publier_statut(multiplayer.get_unique_id())
	else:
		demander_statut.rpc_id(1)

@rpc("any_peer", "reliable")
func demander_statut() -> void:
	if multiplayer.is_server():
		publier_statut(multiplayer.get_remote_sender_id())

func publier_statut(id: int) -> void:
	var actif: bool = (id == 1 and not get_parent().serveur) or not OS.get_environment("GOOGOOKART_ADMIN").is_empty()
	var accepte: bool = (id == 1 and not get_parent().serveur) or autorises.has(id)
	if id == multiplayer.get_unique_id():
		statut(actif, accepte)
	else:
		statut.rpc_id(id, actif, accepte)

@rpc("authority", "reliable")
func statut(actif: bool, accepte: bool) -> void:
	disponible = actif
	valide = accepte
	reponse.emit("Accès admin autorisé." if accepte else ("Saisissez le code admin." if actif else "Admin désactivé sur ce serveur"), accepte)

func envoyer(commande: String, code := "") -> void:
	if multiplayer.is_server():
		traiter(multiplayer.get_unique_id(), commande, code)
	else:
		demander.rpc_id(1, commande, code)

@rpc("any_peer", "reliable")
func demander(commande: String, code: String) -> void:
	if multiplayer.is_server():
		traiter(multiplayer.get_remote_sender_id(), commande, code)

func traiter(id: int, commande: String, code: String) -> void:
	if not multiplayer.is_server() or not get_parent().places.has(id):
		return
	var maintenant := Time.get_ticks_msec()
	if maintenant - int(derniers.get(id, -1000)) < 500:
		return
	derniers[id] = maintenant
	if not authentifier(id, code):
		repondre(id, "Accès refusé (5 essais maximum).", false)
		return
	if commande.is_empty():
		repondre(id, "Accès admin autorisé.", true)
		return
	if not executer(id, commande):
		repondre(id, "Commande indisponible dans cet état de jeu.", true)
		return
	var libelle: String = COMMANDES[commande]
	if commande in ["invincible", "invisible"]:
		var actif := protege(id) if commande == "invincible" else not ciblable(id)
		libelle += " activé" if actif else " désactivé"
	annonce.rpc("Admin %s : %s" % [str(id), libelle])
	repondre(id, "Commande exécutée.", true)

func executer(id: int, commande: String) -> bool:
	if get_parent().course and get_parent().course.speedrun:
		return false
	var partie := get_parent()
	var combat := partie.get_node("Combat")
	if not multiplayer.is_server() or not partie.places.has(id):
		return false
	if commande in ["ajouter_bot", "retirer_bot"]:
		if not raison_bot(commande).is_empty():
			return false
		var cible: int = partie._bots().size() + (1 if commande == "ajouter_bot" else -1)
		# Le même remplissage sert au solo ; il est déjà réservé au serveur.
		var serveur_avant: bool = partie.serveur
		partie.serveur = true
		partie.remplir_bots(cible)
		partie.serveur = serveur_avant
		return partie._bots().size() == cible
	if not multiplayer.is_server() or not combat.etats.has(id) or combat.etats[id].pv <= 0:
		return false
	match commande:
		"invincible", "invisible":
			var modes_actifs: Dictionary = invincibles if commande == "invincible" else invisibles
			if modes_actifs.has(id):
				modes_actifs.erase(id)
			else:
				modes_actifs[id] = true
			publier_modes()
		"arbre":
			var arbre := partie.get_node("Venerarbre")
			if arbre.est_actif(id):
				return false
			arbre.charges[id] = true
			arbre.publier()
		"bouclier":
			combat.etats[id].arme = "Bouclier"
			combat.publier(id)
		"recharge":
			var pouvoirs := partie.get_node("Pouvoirs")
			if not pouvoirs.pilotes.has(id):
				return false
			pouvoirs.recharge[id] = 0
			pouvoirs.fiche.rpc_id(id, pouvoirs.pilotes[id], pouvoirs.prochain[id], 0)
		_:
			return false
	return true

func repondre(id: int, texte: String, accepte: bool) -> void:
	if id == multiplayer.get_unique_id():
		resultat(texte, accepte)
	else:
		resultat.rpc_id(id, texte, accepte)

@rpc("authority", "reliable")
func resultat(texte: String, accepte: bool) -> void:
	valide = accepte
	reponse.emit(texte, accepte)

@rpc("authority", "call_local", "reliable")
func annonce(texte: String) -> void:
	if get_parent().hud:
		get_parent().hud.ajouter_elimination(texte)
