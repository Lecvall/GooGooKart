## Les humains en Course envoient uniquement leurs commandes. Le serveur
## simule un pas par tick, quel que soit le débit de messages du pilote.
extends "res://karts/synchronisation.gd"

class CommandesDistantes extends KartInput:
	var axes := Vector3.ZERO
	var maintenu := false
	var saut := false
	var reception_ms := 0
	var numero := 0
	var applique := 0

	func lire(_delta: float) -> void:
		remettre_a_zero()
		if Time.get_ticks_msec() - reception_ms < 300:
			gaz = axes.x
			frein = axes.y
			direction = axes.z
			derapage = maintenu
			derapage_appui = saut
			applique = numero
		saut = false

class CommandesLocales extends PlayerKartInput:
	var synchro: MultiplayerSynchronizer

	func lire(delta: float) -> void:
		super(delta)
		synchro.conduire.rpc_id(1, Engine.get_physics_frames(), synchro.generation_attendue,
			Vector3(gaz, frein, direction), derapage, derapage_appui, retour_appui)
		# Attendre le replacement commun avec sa nouvelle génération.
		retour_appui = false

var commandes: CommandesDistantes
var historique := {}
var correction := Vector3.ZERO
var translation_appliquee := Vector3.ZERO
var rotation := Quaternion.IDENTITY
var dernier_acquitte := 0
var etat: Array:
	get:
		if not commandes or not kart:
			return etat
		return [horodatage, generation, commandes.applique, kart.transform, kart.velocity,
			kart.vitesse_avant, kart.volant, kart.au_sol, kart.derape, kart.sens_derapage,
			kart.palier, kart.turbo_restant, kart.vitesse_approche, kart.aura.instantane()]

func configurer(pilote: Kart, serveur: bool, local: bool) -> void:
	# Réception atomique : ne jamais écraser la vitesse prédite entre deux pas.
	var config := SceneReplicationConfig.new()
	var chemin := NodePath("Synchronisation:etat")
	config.add_property(chemin)
	config.property_set_spawn(chemin, false)
	config.property_set_replication_mode(chemin, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	replication_config = config
	if serveur:
		commandes = CommandesDistantes.new()
		pilote.commandes = commandes
		pilote.add_child(commandes)
	elif local:
		var entree := CommandesLocales.new()
		entree.synchro = self
		pilote.commandes = entree

@rpc("any_peer", "unreliable_ordered")
func conduire(numero: int, place: int, axes: Vector3, maintenu: bool, saut: bool, retour: bool) -> void:
	if not commandes or multiplayer.get_remote_sender_id() != int(str(kart.name)):
		return
	if kart.course_bloquee or place != generation or not axes.is_finite() or numero <= commandes.numero:
		return
	if retour:
		var partie := kart.get_parent().get_parent()
		var id := int(str(kart.name))
		if partie.course.actif(id):
			partie.course.replacer(partie.course.pilotes[id])
		elif partie.phase == "balade":
			partie.get_node("Combat").teleporter.rpc(id, partie.course.piste.grille[partie.places[id]].global_transform)
		return
	commandes.numero = numero
	commandes.axes = axes.clamp(Vector3(0, 0, -1), Vector3.ONE)
	commandes.maintenu = maintenu
	commandes.saut = commandes.saut or saut
	commandes.reception_ms = Time.get_ticks_msec()

func reinitialiser(point: Transform3D) -> void:
	super(point)
	historique.clear()
	correction = Vector3.ZERO
	translation_appliquee = Vector3.ZERO
	rotation = Quaternion.IDENTITY
	if commandes:
		commandes.axes = Vector3.ZERO
		commandes.maintenu = false
		commandes.saut = false
		commandes.applique = 0

func _recevoir() -> void:
	horodatage = etat[0]
	generation = etat[1]
	if generation < generation_attendue:
		return
	if etat.size() > 13:
		kart.aura.appliquer(etat[13], kart.commandes != null)
	cible = etat[3]
	if not kart.commandes:
		kart.velocity = etat[4]
		kart.vitesse_avant = etat[5]
		kart.volant = etat[6]
		kart.au_sol = etat[7]
		kart.derape = etat[8]
		kart.sens_derapage = etat[9]
		kart.palier = etat[10]
		kart.turbo_restant = etat[11]
		kart.vitesse_approche = etat[12]
		super()
		return
	reception = Time.get_ticks_usec()
	var numero: int = etat[2]
	if numero <= dernier_acquitte or not historique.has(numero) or kart.course_bloquee:
		return
	dernier_acquitte = numero
	# Comparer au pas acquitté, jamais à la position courante qui a déjà
	# parcouru plusieurs mètres pendant l'aller-retour réseau.
	var predit: Transform3D = historique[numero][0]
	# Soustraire les corrections déjà appliquées depuis ce pas pour éviter
	# de les rejouer à chaque paquet quand la latence augmente.
	correction = cible.origin - predit.origin - (translation_appliquee - historique[numero][3])
	rotation = (cible.basis * predit.basis.inverse()).orthonormalized().get_rotation_quaternion()
	var ecart_vitesse: Vector3 = etat[4] - historique[numero][1]
	var delai := maxi(1, Engine.get_physics_frames() - numero)
	kart.velocity += ecart_vitesse * minf(0.25, 0.8 / delai)
	if etat[11] > kart.turbo_restant and historique[numero][2] <= 0.0:
		kart.turbo(etat[11])

func _physics_process(delta: float) -> void:
	if not kart.commandes or commandes:
		super(delta)
		return
	if kart.course_bloquee:
		return
	historique[Engine.get_physics_frames()] = [kart.transform, kart.velocity, kart.turbo_restant, translation_appliquee]
	if historique.size() > 120:
		historique.erase(historique.keys()[0])
	var poids := 1.0 - exp(-10.0 * delta)
	var pas := (correction * poids).limit_length(15.0 * delta)
	kart.position += pas
	translation_appliquee += pas
	correction -= pas
	var angle := Quaternion.IDENTITY.slerp(rotation, poids)
	kart.basis = (Basis(angle) * kart.basis).orthonormalized()
	rotation = angle.inverse() * rotation
