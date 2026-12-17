extends RefCounted

## Fond commun autonome, sous le cadre des menus. Aucun changement demandé aux pages.
static func installer(menu: Control, accueil: bool) -> void:
	var fond = menu.get_node_or_null("FondRefonte")
	if fond == null:
		fond = TextureRect.new()
		fond.name = "FondRefonte"
		fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fond.texture = load("res://ui/refonte/depart/fond-base.webp")
		fond.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var mat = ShaderMaterial.new()
		mat.shader = load("res://ui/refonte/depart/fond.gdshader")
		mat.set_shader_parameter("motif", load("res://ui/refonte/depart/fond-motif.png"))
		fond.material = mat
		menu.add_child(fond)
		menu.move_child(fond, menu.cadre.get_index())
		fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fond.visible = not accueil
