extends HSlider
## Jauge dessinée sur un curseur natif : souris, toucher, clavier et manette.
func _ready() -> void:
	for nom in ["focus", "slider", "grabber_area", "grabber_area_highlight"]:
		add_theme_stylebox_override(nom, StyleBoxEmpty.new())
	var vide := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	vide.fill(Color.TRANSPARENT)
	var icone := ImageTexture.create_from_image(vide)
	for nom in ["grabber", "grabber_highlight", "grabber_disabled"]:
		add_theme_icon_override(nom, icone)
	value_changed.connect(func(_valeur): queue_redraw())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	resized.connect(queue_redraw)

func _draw() -> void:
	var pas := size.x / 10.0
	var cote := minf(pas - 3, size.y - 4)
	for i in 10:
		var plein := i < roundi(ratio * 10)
		var couleur := Color("d6ff4b") if plein else Color("56796b")
		if has_focus():
			couleur = Color("103632") if plein else Color("b0cd46")
		draw_set_transform_matrix(Transform2D(Vector2.RIGHT, Vector2(-.105, 1), Vector2(i*pas+cote*.5+1, size.y*.5)))
		var segment := StyleBoxFlat.new()
		segment.bg_color = couleur
		segment.set_corner_radius_all(3)
		draw_style_box(segment, Rect2(-cote*.5, -cote*.5, cote, cote))
