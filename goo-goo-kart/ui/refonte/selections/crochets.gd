## Réemploie les quatre coins du PNG validé sans étirer la glu sur le texte.
extends Control

const TEXTURE := preload("res://ui/refonte/selections/cadre-gluant.png")

var carre := false
var carte := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var cote := minf(size.x, size.y)
	var zone := Vector2.ONE * cote if carre else size
	var origine := (size - zone) * .5
	var debord := 15.0 if carte else 9.0 if carre else 7.0
	var coin := cote * (0.41 if carre else 0.275 if carte else 0.43)
	for x in 2:
		for y in 2:
			var source := Rect2(Vector2(x, y) * 404.0, Vector2.ONE * 204.0)
			var destination := Rect2(origine + Vector2(-debord if x == 0 else zone.x - coin + debord, -debord if y == 0 else zone.y - coin + debord), Vector2.ONE * coin)
			draw_texture_rect_region(TEXTURE, destination, source)
