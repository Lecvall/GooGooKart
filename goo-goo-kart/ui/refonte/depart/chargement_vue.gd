extends Control

func _ready() -> void:
	resized.connect(_adapter)
	_adapter()

func _adapter() -> void:
	var unite := maxf(size.x / 1152.0, .1)
	var mobile := size.x / maxf(size.y, 1) > 1.95
	var logo: TextureRect = $Logo
	logo.position = Vector2(size.x * .05, size.y * .07)
	logo.size = Vector2(size.x * (.22 if mobile else .26), size.y * .27)
	$Mode.position = Vector2(size.x * .056, size.y * .59)
	$Mode.size = Vector2(size.x * .85, size.y * .07)
	$CarteNom.position = Vector2(size.x * .056, size.y * .43)
	$CarteNom.size = Vector2(size.x * .87, size.y * .14)
	$Etape.position = Vector2(size.x * .056, size.y * .82)
	$Etape.size = Vector2(size.x * .75, size.y * .075)
	$Pourcentage.position = Vector2(size.x * .83, size.y * .82)
	$Pourcentage.size = Vector2(size.x * .114, size.y * .075)
	$Progression.position = Vector2(size.x * .056, size.y * .905)
	$Progression.size = Vector2(size.x * .888, 14 * unite)
	$Annuler.position = Vector2(size.x * .77, size.y * .065)
	$Annuler.size = Vector2(size.x * .174, maxf(44, 52 * unite))
	for nom in ["Etape", "Pourcentage", "Mode", "Annuler"]:
		get_node(nom).add_theme_font_size_override("font_size", roundi((24 if mobile else 22) * unite))
	$CarteNom.add_theme_font_size_override("font_size", roundi(54 * unite))
	$CarteNom.add_theme_constant_override("outline_size", roundi(7 * unite))
	for nom in ["Mode", "Pourcentage"]:
		get_node(nom).add_theme_color_override("font_color", Color("e5ff78"))
	for nom in ["CarteNom", "Etape"]:
		get_node(nom).add_theme_color_override("font_shadow_color", Color("05201dd9"))
		get_node(nom).add_theme_constant_override("shadow_offset_y", maxi(2, roundi(4 * unite)))
