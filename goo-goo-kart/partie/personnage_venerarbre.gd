extends CharacterBody3D

const TamponPositions := preload("res://karts/tampon_positions.gd")
const RAYON := 0.35
const HAUTEUR := 1.75
const VITESSE_MARCHE := 6.0
const VITESSE_COURSE := 10.0
const HISTORIQUE_MAX := 128
const SEUIL_TELEPORTATION := 3.0
const CORRECTION_MAX := 1.5

var recul := Vector3.ZERO
var saut_maintenu := false
var lacet := 0.0
var tangage := 0.0
var hauteur_vue := 1.55
var visuel: Node3D
var fusil: Node3D
var numero_local := 0
var acquitte := 0
var historique: Array[Dictionary] = []
var pose_recue: Dictionary = {}
var tampon = TamponPositions.new()
var precedente_position := Vector3.ZERO
var decalage_vue := Vector3.ZERO
var vue_initialisee := false

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var forme := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = RAYON
	capsule.height = HAUTEUR
	forme.shape = capsule
	forme.position.y = HAUTEUR / 2.0
	add_child(forme)
	if DisplayServer.get_name() == "headless" or OS.has_feature("dedicated_server"):
		visuel = Node3D.new()
	elif ResourceLoader.exists("res://effets/pilote_a_pied.gd"):
		visuel = load("res://effets/pilote_a_pied.gd").new()
	else:
		var silhouette := MeshInstance3D.new()
		silhouette.mesh = CapsuleMesh.new()
		silhouette.position.y = 0.9
		visuel = silhouette
	add_child(visuel)
	# Le visuel complet porte déjà son fusil. Seule la silhouette de secours
	# a besoin d'une arme séparée.
	if DisplayServer.get_name() != "headless" and not OS.has_feature("dedicated_server") and not visuel.has_method("configurer") and ResourceLoader.exists("res://effets/fusil_venerarbre.gd"):
		fusil = load("res://effets/fusil_venerarbre.gd").new()
		fusil.position = Vector3(0.3, 1.2, -0.4)
		add_child(fusil)
		if fusil.has_method("configurer"):
			fusil.configurer(false)

func avancer(marche: Vector2, delta: float, course := false, saut := false) -> void:
	precedente_position = position
	vue_initialisee = true
	rotation.y = lacet
	marche = marche.limit_length()
	var direction := Basis(Vector3.UP, lacet) * Vector3(marche.x, 0, marche.y)
	var vitesse := VITESSE_COURSE if course else VITESSE_MARCHE
	velocity.x = direction.x * vitesse + recul.x
	velocity.z = direction.z * vitesse + recul.z
	if is_on_floor() and velocity.y <= 0.0:
		velocity.y = 7.0 if saut and not saut_maintenu else -0.5
	else:
		velocity.y -= 20.0 * delta
	saut_maintenu = saut
	recul = recul.move_toward(Vector3.ZERO, 16.0 * delta)
	move_and_slide()

func recevoir_pose(etat: Dictionary, local: bool, maintenant := 0.0) -> void:
	if local:
		if int(etat.get("numero", 0)) > maxi(acquitte, int(pose_recue.get("numero", 0))):
			pose_recue = etat.duplicate()
	else:
		var pose := Transform3D(Basis(Vector3.UP, etat.lacet), etat.position)
		tampon.ajouter(etat.get("instant", 0.0), pose, etat.get("vitesse", Vector3.ZERO), maintenant)
		tangage = etat.tangage

func interpoler(delta: float, maintenant: float) -> void:
	if tampon.etats.is_empty():
		return
	transform = tampon.avancer(delta, maintenant)
	lacet = rotation.y

func predire(marche: Vector2, cap: float, angle_vertical: float, tir: bool, vise: bool, delta: float, course := false, saut := false) -> void:
	if not pose_recue.is_empty():
		_reconcilier(delta)
	numero_local += 1
	lacet = cap
	tangage = angle_vertical
	avancer(marche, delta, course, saut)
	historique.append({"numero": numero_local, "marche": marche.limit_length(), "lacet": cap, "tangage": angle_vertical, "tir": tir, "vise": vise, "course": course, "saut": saut})
	if historique.size() > HISTORIQUE_MAX:
		historique.pop_front()

func _reconcilier(delta: float) -> void:
	var avant := position
	acquitte = int(pose_recue.numero)
	while not historique.is_empty() and int(historique[0].numero) <= acquitte:
		historique.pop_front()
	position = pose_recue.position
	velocity = pose_recue.get("vitesse", Vector3.ZERO)
	recul = pose_recue.get("recul", Vector3.ZERO)
	saut_maintenu = pose_recue.get("saut_maintenu", false)
	# Rejouer uniquement les pas que le serveur n'a pas encore simulés.
	for commande: Dictionary in historique:
		lacet = commande.lacet
		avancer(commande.marche, delta, commande.course, commande.saut)
	pose_recue.clear()
	var correction := avant - position
	if correction.length() > SEUIL_TELEPORTATION or (decalage_vue + correction).length() > SEUIL_TELEPORTATION:
		decalage_vue = Vector3.ZERO
		reset_physics_interpolation()
	else:
		# Le corps est corrigé tout de suite, la vue absorbe l'écart sans saut.
		decalage_vue += correction

func position_vue(delta: float, fraction := -1.0) -> Vector3:
	if fraction < 0:
		fraction = Engine.get_physics_interpolation_fraction()
	decalage_vue = decalage_vue.move_toward(Vector3.ZERO, minf(CORRECTION_MAX * delta, decalage_vue.length() * (1.0 - exp(-12.0 * delta))))
	var origine := precedente_position.lerp(position, fraction) if vue_initialisee else position
	return get_parent_node_3d().to_global(origine + decalage_vue + Vector3.UP * hauteur_vue)
