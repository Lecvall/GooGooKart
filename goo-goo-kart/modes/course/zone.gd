extends Area3D

@export_enum("Turbo", "Chute", "Hors piste") var effet := 0

func _ready() -> void:
	collision_mask |= Kart.CALQUE_FANTOME
	body_entered.connect(_entrer)
	body_exited.connect(_sortir)

func _entrer(corps: Node3D) -> void:
	if not corps is Kart:
		return
	if effet == 2:
		if corps.simule():
			corps.zones_lentes += 1
		return
	var course := get_tree().get_first_node_in_group("gestion_course")
	var id := int(str(corps.name))
	if not course:
		return
	if effet == 0:
		if corps.simule() and course.partie.phase == "en_cours" and not corps.course_bloquee:
			course.turbo_pour(corps)
	elif multiplayer.is_server() and course.actif(id):
		course.replacer(course.pilotes[id])

func _sortir(corps: Node3D) -> void:
	if effet == 2 and corps is Kart and corps.simule():
		corps.zones_lentes = maxi(0, corps.zones_lentes - 1)
