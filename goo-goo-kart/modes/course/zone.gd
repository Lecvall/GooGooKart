extends Area3D

@export_enum("Turbo", "Chute", "Hors piste") var effet := 0

func _ready() -> void:
	body_entered.connect(_entrer)
	body_exited.connect(_sortir)

func _entrer(corps: Node3D) -> void:
	if not corps is Kart:
		return
	if effet == 2:
		if corps.is_multiplayer_authority():
			corps.zones_lentes += 1
		return
	var course := get_tree().get_first_node_in_group("gestion_course")
	var id := int(str(corps.name))
	if not multiplayer.is_server() or not course or not course.actif(id):
		return
	if effet == 0:
		if corps.is_multiplayer_authority():
			course.turbo_pour(corps)
		else:
			course.turbo.rpc_id(id)
	else:
		course.replacer(course.pilotes[id])

func _sortir(corps: Node3D) -> void:
	if effet == 2 and corps is Kart and corps.is_multiplayer_authority():
		corps.zones_lentes = maxi(0, corps.zones_lentes - 1)
