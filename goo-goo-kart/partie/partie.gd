extends Node3D

signal refus(message: String)

const KART := preload("res://karts/kart_reseau.tscn")
const COULEURS := [Color.CRIMSON, Color.DODGER_BLUE, Color.GOLD, Color.LIME_GREEN,
	Color.DARK_ORANGE, Color.MEDIUM_PURPLE, Color.HOT_PINK, Color.TURQUOISE]
var places := {}
var journal := "--journal" in OS.get_cmdline_user_args()
var delai := 0.0

func _ready() -> void:
	$Apparitions.spawn_function = _creer_kart
	multiplayer.peer_disconnected.connect(_depart)
	$Karts.child_entered_tree.connect(_apparition)
	$Karts.child_exiting_tree.connect(_disparition)
	set_process(journal)

@rpc("any_peer", "reliable")
func inscrire(pseudo: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if places.has(id):
		return
	for couleur in COULEURS.size():
		if couleur in places.values():
			continue
		for point: Marker3D in get_tree().get_nodes_in_group("points_reapparition"):
			if not _depart_libre(point):
				continue
			places[id] = couleur
			var depart := point.global_transform
			if "--face-a-face" in OS.get_cmdline_user_args() and couleur == 1:
				depart = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.08, 0))
			$Apparitions.spawn([id, pseudo.strip_edges().left(24), couleur, depart])
			$Combat.inscrire(id)
			$Cubes.synchroniser(id)
			return
		break
	refuser.rpc_id(id)

func _depart_libre(point: Marker3D) -> bool:
	for kart: Kart in $Karts.get_children():
		if $Combat.etats.get(int(str(kart.name)), {}).get("pv", 100) > 0 and kart.global_position.distance_to(point.global_position) < 2.0:
			return false
	return true

@rpc("authority", "reliable")
func refuser() -> void:
	refus.emit("Partie complète ou aucun départ libre.")

func _creer_kart(donnees: Array) -> Node:
	var kart := KART.instantiate() as Kart
	var id := int(donnees[0])
	kart.name = str(id)
	kart.set_multiplayer_authority(id)
	kart.transform = donnees[3]
	kart.couleur = COULEURS[donnees[2]]
	kart.get_node("Pseudo").text = donnees[1]
	if id == multiplayer.get_unique_id():
		kart.tir_demande.connect($Combat.demander_tir.bind(kart))
		kart.commandes = PlayerKartInput.new()
		kart.add_child(kart.commandes)
		var camera := KartCamera.new()
		camera.cible = kart
		kart.add_child(camera)
		camera.current = true
		if "--auto-avance" in OS.get_cmdline_user_args():
			Input.action_press("p1_accelerer")
	else:
		kart.set_physics_process(false)
	return kart

func _depart(id: int) -> void:
	$Combat.etats.erase(id)
	if multiplayer.is_server() and places.erase(id):
		$Karts.get_node(str(id)).queue_free()

func _apparition(kart: Node) -> void:
	print("Arrivée %s, karts=%d" % [kart.get_node("Pseudo").text, $Karts.get_child_count()])

func _disparition(kart: Node) -> void:
	print("Départ %s, karts=%d" % [kart.get_node("Pseudo").text, $Karts.get_child_count() - 1])

func _process(delta: float) -> void:
	delai -= delta
	if delai > 0.0:
		return
	delai = 0.1
	for kart in $Karts.get_children():
		print("POSITION %s %.3f %.3f %.3f %.3f" % [kart.get_node("Pseudo").text,
			Time.get_unix_time_from_system(), kart.position.x, kart.position.y, kart.position.z])
