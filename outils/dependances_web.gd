extends SceneTree
## Les dépendances de scènes et de ressources proviennent de Godot. Les
## scripts et les shaders déclarent aussi des chemins littéraux dans leur code.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var sources: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var litteral := RegEx.create_from_string("\\b(?:preload|load|extends|include)\\s*\\(?\\s*[\"'](res://[^\"'%]+)[\"']")
	var classe := RegEx.create_from_string("(?m)^class_name\\s")
	var dependances := {}
	var classes := []
	for source: String in sources:
		var chemin := "res://" + source
		var deps := PackedStringArray()
		if ResourceLoader.exists(chemin):
			for reference in ResourceLoader.get_dependencies(chemin):
				var cible: String = reference.get_slice("::", reference.get_slice_count("::") - 1)
				if cible.begins_with("uid://"):
					cible = ResourceUID.get_id_path(ResourceUID.text_to_id(cible))
				deps.append(cible.trim_prefix("res://"))
		if source.get_extension() in ["gd", "gdshader", "gdshaderinc"]:
			var texte := FileAccess.get_file_as_string(chemin)
			for correspondance in litteral.search_all(texte):
				deps.append(correspondance.get_string(1).trim_prefix("res://"))
			if source.ends_with(".gd") and classe.search(texte):
				classes.append(source)
		dependances[source] = deps
	var sortie := FileAccess.open(args[1], FileAccess.WRITE)
	sortie.store_string(JSON.stringify({"dependances": dependances, "classes": classes}))
	sortie.close()
	quit()
