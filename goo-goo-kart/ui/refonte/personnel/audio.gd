extends Control
var bus: String

func _init(nom: String) -> void:
	bus = nom
	custom_minimum_size = Vector2(26, 26)
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	var c := Color.WHITE
	match bus:
		"Master":
			draw_polyline(PackedVector2Array([Vector2(2, 10), Vector2(6, 10), Vector2(12, 4), Vector2(12, 22), Vector2(6, 16), Vector2(2, 16), Vector2(2, 10)]), c, 2, true)
			for r in [6, 11]:
				draw_arc(Vector2(12, 13), r, -.83, .83, 16, c, 2, true)
		"Sons":
			for i in 7:
				var h: int = [2, 5, 9, 6, 10, 4, 2][i]
				draw_line(Vector2(1 + i * 4, 13 - h), Vector2(1 + i * 4, 13 + h), c, 2, true)
		"Musique":
			draw_polyline(PackedVector2Array([Vector2(8, 19), Vector2(8, 6), Vector2(22, 3), Vector2(22, 16)]), c, 2.5, true)
			for centre in [Vector2(5, 20), Vector2(19, 17)]:
				draw_circle(centre, 3.5, c, false, 2, true)
		"Voix":
			draw_arc(Vector2(13, 12), 9, 0, PI, 24, c, 2, true)
			draw_line(Vector2(13, 6), Vector2(13, 12), c, 9, true)
			for y in [6, 12]:
				draw_circle(Vector2(13, y), 4.5, c, true, -1, true)
			draw_line(Vector2(13, 21), Vector2(13, 25), c, 2, true)
			draw_line(Vector2(8, 25), Vector2(18, 25), c, 2, true)
