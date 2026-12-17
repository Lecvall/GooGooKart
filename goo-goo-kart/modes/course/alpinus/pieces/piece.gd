@tool
extends MeshInstance3D
## La bibliothèque contient les modèles locaux. Seule la scène place les pièces.
static var bibliotheque: MeshLibrary
@export_storage var modele := ""

func _ready() -> void:
	mesh = modele_local(modele)
	collision_autonome()

func collision_autonome() -> void:
	# Alpinus soude les murs au chargement pour éviter les arêtes internes.
	if Engine.is_editor_hint() or find_parent("Bifurcation"):
		return
	var faces := faces_collision()
	if faces.is_empty():
		return
	var corps := StaticBody3D.new()
	add_child(corps)
	var volume := CollisionShape3D.new()
	var forme := ConcavePolygonShape3D.new()
	forme.backface_collision = true
	forme.set_faces(faces)
	volume.shape = forme
	corps.add_child(volume)

# Conserver la bibliothèque pendant le chargement, puis libérer les sources fusionnées.
static func modele_local(nom: String) -> Mesh:
	if not bibliotheque:
		bibliotheque = load("res://modes/course/alpinus/pieces/modeles.res")
		_liberer.call_deferred()
	return bibliotheque.get_item_mesh(bibliotheque.find_item_by_name(nom))

static func _liberer() -> void:
	bibliotheque = null

func _validate_property(propriete: Dictionary) -> void:
	if propriete.name == "mesh":
		propriete.usage = PROPERTY_USAGE_NONE

func faces_collision() -> PackedVector3Array:
	if modele.begins_with("Pilier"):
		return mesh.get_faces()
	if not modele.begins_with("Sol "):
		return PackedVector3Array()
	# Les marquages lumineux occupent la deuxième surface.
	var tableaux := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = tableaux[Mesh.ARRAY_VERTEX]
	var faces := PackedVector3Array()
	for indice in tableaux[Mesh.ARRAY_INDEX]:
		faces.append(points[indice])
	return faces
