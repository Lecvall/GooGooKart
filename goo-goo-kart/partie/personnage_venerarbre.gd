extends CharacterBody3D

var lacet := 0.0
var tangage := 0.0
var hauteur_vue := 1.55
var visuel: Node3D
var fusil: Node3D

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var forme := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.75
	forme.shape = capsule
	forme.position.y = 0.875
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

func avancer(marche: Vector2, delta: float) -> void:
	rotation.y = lacet
	var direction := Basis(Vector3.UP, lacet) * Vector3(marche.x, 0, marche.y)
	velocity.x = direction.x * 6.0
	velocity.z = direction.z * 6.0
	velocity.y = -0.5 if is_on_floor() else velocity.y - 20.0 * delta
	move_and_slide()
