## Essai ciblé du vrai chemin serveur : frappe, refus, dégâts, bots et objet drone.
extends SceneTree

const COMBAT := preload("res://partie/combat.gd")
const POUVOIRS := preload("res://partie/pouvoirs.gd")
const FRAPPE := preload("res://partie/frappe_aerienne.gd")
var partie: Node3D
var combat: Node3D
var pouvoirs: Node3D
var karts: Node3D
var valide := true

class PartieEssai extends Node3D:
	var phase := "en_cours"
	var course = null
	var hud = null
	var journal := false
	var scenario := ""

func _initialize() -> void:
	verifier.call_deferred()

func exiger(condition: bool, texte: String) -> void:
	if not condition:
		push_error(texte)
		valide = false

func pilote(id: int, pos: Vector3) -> Kart:
	var k := preload("res://karts/kart_reseau.tscn").instantiate() as Kart
	k.name = str(id)
	karts.add_child(k)
	k.position = pos
	k.get_node("Pseudo").text = "Essai" + str(id)
	k.set_physics_process(false)
	combat.etats[id] = combat._etat_initial()
	return k

func sol_ou_mur(pos: Vector3, taille: Vector3) -> void:
	var corps := StaticBody3D.new()
	var forme := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = taille
	forme.shape = boite
	corps.add_child(forme)
	partie.add_child(corps)
	corps.position = pos

func effets(type: String) -> Array:
	return pouvoirs.effets.values().filter(func(e): return e.type == type)

func debut(id: int, avec_bouclier := false) -> Dictionary:
	pouvoirs.vider()
	pouvoirs.pilotes[id] = "margeniol"
	pouvoirs.prochain[id] = "margeniol"
	pouvoirs.recharge[id] = 0
	if avec_bouclier:
		pouvoirs.ajouter("bouclier", id, id, pouvoirs.kart(id).position)
	pouvoirs.activer_pour(id, false)
	return effets("frappe")[0]

func exploser_bouteilles() -> void:
	for n: int in pouvoirs.effets.keys():
		if pouvoirs.effets.has(n) and pouvoirs.effets[n].type == "bouteille":
			pouvoirs.frappe.exploser(n, pouvoirs.effets[n])

func verifier() -> void:
	partie = PartieEssai.new()
	karts = Node3D.new()
	karts.name = "Karts"
	partie.add_child(karts)
	combat = COMBAT.new()
	combat.name = "Combat"
	partie.add_child(combat)
	pouvoirs = POUVOIRS.new()
	pouvoirs.name = "Pouvoirs"
	partie.add_child(pouvoirs)
	# Le combat et les pouvoirs consultent désormais les transformations actives.
	var venerarbre := preload("res://partie/venerarbre.gd").new()
	venerarbre.name = "Venerarbre"
	partie.add_child(venerarbre)
	var admin := preload("res://partie/admin.gd").new()
	admin.name = "Admin"
	partie.add_child(admin)
	admin.set_process(false)
	root.add_child(partie)
	venerarbre.set_physics_process(false)
	combat.set_physics_process(false)
	pouvoirs.set_physics_process(false)
	pouvoirs.frappe.set_physics_process(false)
	var arene := Node3D.new()
	arene.name = "Arene"
	arene.set_meta("audit_contour", PackedVector2Array([Vector2(-48,-39), Vector2(48,-39), Vector2(48,39), Vector2(-48,39)]))
	partie.add_child(arene)
	sol_ou_mur(Vector3(0,-.5,0), Vector3(90,1,70))
	var a := pilote(1, Vector3(-10,.08,0))
	var b := pilote(2, Vector3(0,.08,0))
	var c := pilote(3, Vector3(2,.08,0))
	pilote(4, Vector3(7,.08,0))
	await physics_frame
	await physics_frame

	exiger(FRAPPE.degats(0) == 40 and FRAPPE.degats(2) == 20 and FRAPPE.degats(4) == 0, "Dégâts de 40 à 0 sur 4 m.")
	var e := debut(1, true)
	var bouclier_initial: Dictionary = effets("bouclier")[0]
	combat.exploser(a.position + Vector3.UP * .42, 2)
	combat.blesser(1, 2, 120, "caca-boudiné")
	exiger(combat.etats[1].pv == 100 and effets("bouclier") == [bouclier_initial],
		"La frappe bloque projectile et coup létal dès l'activation, en préservant l'objet.")
	exiger(not pouvoirs.vulnerable(1, POUVOIRS.Menace.POMMES) and effets("bouclier") == [bouclier_initial],
		"Pendant la frappe, le bouclier existant empêche l'évanouissement et reste actif.")
	exiger(a.frappe_immobile and effets("drone").is_empty(), "Margeniol immobilise son kart sans créer de drone.")
	a.velocity = Vector3(5,0,9)
	a._physics_process(.1)
	exiger(a.velocity == Vector3.ZERO and a.position.is_equal_approx(e.position), "La visée arrête le kart.")
	a.set_multiplayer_authority(2)
	var sync: MultiplayerSynchronizer = a.get_node("Synchronisation")
	sync.cible = Transform3D(Basis.IDENTITY, Vector3(30,0,20))
	sync._recevoir()
	exiger(a.position.is_equal_approx(e.position) and sync.cible.origin.is_equal_approx(e.position), "Le serveur ignore les positions envoyées pendant la visée.")
	a.set_multiplayer_authority(1)
	combat.etats[1].arme = "Knacki froide"
	combat._tirer(1, Vector3.FORWARD)
	exiger(combat.etats[1].arme == "Knacki froide" and combat.roquettes.is_empty(), "Impossible de tirer un objet pendant la visée.")
	pouvoirs.frappe.tirer_pour(2, Vector3.ZERO)
	pouvoirs.frappe.tirer_pour(1, Vector3(NAN,0,0))
	pouvoirs.frappe.tirer_pour(1, Vector3(10000,0,0))
	pouvoirs.frappe.tirer_pour(1, Vector3(46,0,0))
	exiger(effets("bouteille").is_empty(), "Refuser un autre joueur, NaN, le hors arène et le vide sans consommer de munition.")
	pouvoirs.frappe.tirer_pour(1, Vector3(0,10000,0))
	pouvoirs.frappe.tirer_pour(1, Vector3.ZERO)
	exiger(effets("bouteille").size() == 1 and e.pose_sol.missiles == 2, "La cadence refuse les doublons.")
	var bouteille: Dictionary = effets("bouteille")[0]
	exiger((bouteille.position + bouteille.direction).is_equal_approx(Vector3.ZERO), "L'altitude d'impact vient du serveur.")
	pouvoirs.ajouter("bouclier", 3, 3, c.position)
	exploser_bouteilles()
	exiger(combat.etats[2].pv == 60 and combat.etats[3].pv == 100 and not pouvoirs.actif(3,"bouclier"), "40 dégâts au centre, bouclier absorbé.")
	exiger(combat.etats[1].pv == 100 and combat.etats[4].pv == 100, "Préserver le lanceur et les joueurs hors rayon.")
	e.age = .49
	pouvoirs.frappe.tirer_pour(1, Vector3.ZERO)
	exiger(effets("bouteille").is_empty(), "La cadence reste à 0,5 s.")
	e.age = .5
	pouvoirs.frappe.tirer_pour(1, Vector3.ZERO)
	exploser_bouteilles()
	exiger(combat.etats[3].pv == 80, "Dégâts dégressifs à 2 m.")
	e.age = 1.0
	pouvoirs.frappe.tirer_pour(1, Vector3.ZERO)
	exiger(not a.frappe_immobile and not pouvoirs.actif(1,"frappe"), "Le troisième tir rend immédiatement la conduite.")
	exiger(effets("bouclier") == [bouclier_initial], "Le même objet survit à la fin de la frappe.")
	combat.exploser(a.position + Vector3.UP * .42, 2)
	exiger(combat.etats[1].pv == 100 and effets("bouclier").is_empty(), "Après la frappe, le projectile consomme l'objet.")
	pouvoirs.frappe.tirer_pour(1, Vector3.ZERO)
	exiger(effets("bouteille").size() == 1, "Aucun quatrième missile.")
	pouvoirs.vider()

	debut(1)
	pouvoirs._physics_process(8.01)
	exiger(not a.frappe_immobile and effets("frappe").is_empty(), "La visée expire après 8 s sans tir.")
	debut(1)
	pouvoirs.nettoyer(1, true)
	exiger(not a.frappe_immobile and effets("frappe").is_empty(), "Une mort restaure la conduite et la caméra.")

	a.commandes = KartInput.new()
	a.add_child(a.commandes)
	debut(1)
	exiger(pouvoirs.objet(2, "Confiture de pommes", 1.0, Vector3.LEFT), "Le pilote adverse lance le pot de pommes.")
	pouvoirs._physics_process(.35)
	exiger(pouvoirs.actif(1, "evanoui") and not pouvoirs.actif(1, "frappe") and not a.frappe_immobile,
		"Un impact de pommes interrompt la visée aérienne et libère le kart.")
	exiger(pouvoirs.frappe.numero_local == 0 and not is_instance_valid(pouvoirs.frappe.camera),
		"La caméra aérienne est rendue au pilote dès l’impact.")
	pouvoirs.recharge[1] = 0
	pouvoirs.activer_pour(1, false)
	exiger(not pouvoirs.actif(1, "frappe") and pouvoirs.recharge[1] == 0,
		"Margeniol endormi ne peut pas retrouver une visée immobile.")
	for appui in POUVOIRS.COUPS_REVEIL:
		pouvoirs._physics_process(1.0 / 60)
		a.commandes.derapage_appui = true
		a._physics_process(1.0 / 60)
	pouvoirs._physics_process(1.0 / 60)
	exiger(not pouvoirs.actif(1, "evanoui"), "Les dix appuis de saut réveillent Margeniol avant le délai.")
	pouvoirs.activer_pour(1, false)
	exiger(pouvoirs.actif(1, "frappe"), "La frappe est de nouveau accessible après le réveil.")
	pouvoirs.vider()

	sol_ou_mur(Vector3(1,1,0), Vector3(.2,2,5))
	await physics_frame
	await physics_frame
	debut(1)
	pouvoirs.frappe.tirer_pour(1, Vector3.ZERO)
	var pv: int = combat.etats[3].pv
	exploser_bouteilles()
	exiger(combat.etats[3].pv == pv, "Un mur arrête les dégâts de zone.")
	pouvoirs.vider()

	var bot := pilote(-1, Vector3(-20,.08,0))
	e = debut(-1)
	for i in 3:
		e.age = .5 + i * .5
		pouvoirs.frappe.simuler(0, e)
	exiger(effets("bouteille").size() == 3 and not bot.frappe_immobile, "Les bots choisissent trois cibles adverses.")
	pouvoirs.vider()
	combat.etats[1].arme = ""
	combat.objets.assign(["drone"])
	exiger(combat.donner_arme(1) and combat.etats[1].arme == "Drone de combat", "Un cube limité au drone donne le nouvel objet.")
	combat._tirer(1, Vector3.FORWARD)
	exiger(combat.etats[1].arme.is_empty() and effets("drone").size() == 1, "L'objet drone est consommé et crée le drone existant.")
	var drone: Dictionary = effets("drone")[0]
	exiger(is_equal_approx(drone.restant, POUVOIRS.duree_drone(5)), "Le drone conserve sa durée selon le nombre de joueurs.")
	pouvoirs.vider()
	verifier_rebond(a, b)

	debut(1, true)
	var point_sur := Transform3D(Basis.IDENTITY, Vector3(-25, .08, 0))
	a.set_meta("apparition_sure", point_sur)
	admin.invincibles[1] = true
	combat.tuer_par_decor(a, "jeté dans le vide")
	await process_frame
	await process_frame
	exiger(combat.etats[1].pv == 100 and not a.frappe_immobile and a.position.distance_to(point_sur.origin) < .35 and pouvoirs.actif(1, "bouclier"),
		"Le décor téléporte l'admin invincible et libère la conduite en préservant l'objet. PV=%s position=%s frappe=%s objet=%s" %
		[combat.etats[1].pv, a.position, a.frappe_immobile, pouvoirs.actif(1, "bouclier")])
	admin.invincibles.erase(1)
	debut(1)
	combat.tuer_par_decor(a, "jeté dans le vide")
	await process_frame
	await process_frame
	exiger(combat.etats[1].pv == 0 and not a.frappe_immobile and not pouvoirs.actif(1, "frappe"),
		"Le décor tue et termine la frappe comme hors visée.")
	partie.free()
	print("Margeniol : frappe serveur, cadence, protections, bots, arrêt et objet drone validés")
	quit(0 if valide else 1)

func verifier_rebond(porteur: Kart, chargeur: Kart) -> void:
	combat.etats[2] = combat._etat_initial()
	combat.publier(2)
	chargeur.set_physics_process(false)
	porteur.position = Vector3(15, .08, 0)
	porteur.velocity = Vector3.ZERO
	chargeur.position = Vector3(16.8, .08, 0)
	pouvoirs.ajouter("bouclier", 1, 1, porteur.position)
	var bouclier: Dictionary = effets("bouclier")[0]
	chargeur.velocity = Vector3.LEFT * 5
	chargeur.vitesse_approche = chargeur.velocity
	pouvoirs.repousser_charges(bouclier)
	exiger(chargeur.velocity.x == -5, "Un contact lent ne déclenche pas de rebond.")
	chargeur.velocity = Vector3.LEFT * 16
	chargeur.vitesse_approche = chargeur.velocity
	pouvoirs.repousser_charges(bouclier)
	exiger(chargeur.velocity.x > 9 and porteur.velocity == Vector3.ZERO,
		"La charge renvoie le kart entrant en arrière et ne pousse pas le porteur.")
	chargeur.velocity = Vector3.LEFT * 16
	chargeur.vitesse_approche = chargeur.velocity
	bouclier.age = 1.0
	pouvoirs.repousser_charges(bouclier)
	exiger(chargeur.velocity.x == -16, "Un chevauchement continu ne rebondit qu'une fois.")
	chargeur.position.x += 2.0
	pouvoirs.repousser_charges(bouclier)
	chargeur.position.x -= 2.0
	pouvoirs.repousser_charges(bouclier)
	exiger(chargeur.velocity.x > 9, "Une nouvelle charge rebondit après séparation.")
	pouvoirs.ajouter("boost", 2, 2, chargeur.position)
	var boost: Dictionary = effets("boost")[0]
	pouvoirs.simuler(pouvoirs.numero, boost)
	exiger(combat.etats[1].pv == 100 and effets("bouclier") == [bouclier],
		"Une charge turbo ne tue pas et ne consomme pas le bouclier.")
	pouvoirs.vider()
