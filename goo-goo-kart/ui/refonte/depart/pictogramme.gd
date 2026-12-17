## Dessins vectoriels indépendants des glyphes disponibles sur le navigateur.
extends Control

var symbole: String

func _init(type: String) -> void:
	symbole = type
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var e := minf(size.x, size.y) / 40.0
	draw_set_transform(size / 2, 0, Vector2.ONE * e)
	var c := Color.WHITE
	match symbole:
		"droite", "gauche":
			var d := 1 if symbole == "droite" else -1
			draw_polyline(PackedVector2Array([Vector2(-6*d,-13), Vector2(7*d,0), Vector2(-6*d,13)]), c, 5, true)
		"prive", "public":
			draw_arc(Vector2(0,-5), 10, PI, TAU, 22, c, 4, true)
			draw_line(Vector2(-10,-5),Vector2(-10,1),c,4,true)
			if symbole == "prive":
				draw_line(Vector2(10,-5),Vector2(10,1),c,4,true)
			var bloc := StyleBoxFlat.new()
			bloc.set_corner_radius_all(4)
			bloc.set_border_width_all(3)
			bloc.border_color = c
			bloc.bg_color = c if symbole == "prive" else Color.TRANSPARENT
			draw_style_box(bloc, Rect2(-15,0,30,17))
		"Multijoueur":
			for x in [-13,13]:
				draw_circle(Vector2(x,-7),5,c,true,-1,true)
				draw_arc(Vector2(x,9),6,PI,TAU,15,c,5,true)
			draw_circle(Vector2(0,-10),6,c,true,-1,true)
			draw_arc(Vector2(0,12),9,PI,TAU,20,c,7,true)
			draw_rect(Rect2(-9,8,18,6),c)
		"Solo avec bots":
			draw_arc(Vector2.ZERO,16,0,TAU,40,c,5,true)
			draw_circle(Vector2.ZERO,5,c,true,-1,true)
			for angle in [PI/2,-.26,PI+.26]:
				draw_line(Vector2.ZERO,Vector2.from_angle(angle)*16,c,5,true)
		"Classements":
			draw_rect(Rect2(-10,-14,20,10),c)
			draw_circle(Vector2(0,-4),10,c,true,-1,true)
			for x in [-11,11]:
				draw_arc(Vector2(x,-6),7,0,TAU,22,c,3,true)
			draw_line(Vector2.ZERO,Vector2(0,13),c,5,true)
			draw_rect(Rect2(-10,12,20,5),c)
		"Options":
			draw_arc(Vector2.ZERO,10,0,TAU,36,c,9,true)
			for i in 8:
				var v := Vector2.from_angle(i*PI/4)
				draw_line(v*12,v*18,c,7,true)
		"oeil", "masque":
			var contour := PackedVector2Array()
			for i in 33:
				var a := TAU * i / 32
				contour.append(Vector2(17 * cos(a), 11 * sin(a) * (.7 + .3 * absf(sin(a)))))
			draw_polyline(contour, c, 3, true)
			draw_circle(Vector2.ZERO, 5, c, false, 3, true)
			if symbole == "masque":
				draw_line(Vector2(-14, -15), Vector2(14, 15), c, 3, true)
		"annulation":
			draw_arc(Vector2.ZERO, 14, -PI * .66, PI * .96, 42, c, 3.5, true)
			draw_polyline(PackedVector2Array([Vector2(-5,-19),Vector2(-11,-11),Vector2(-2,-6)]), c, 3.5, true)
		"alerte":
			draw_polyline(PackedVector2Array([Vector2(0,-16), Vector2(17,14), Vector2(-17,14), Vector2(0,-16)]), c, 3, true)
			draw_line(Vector2(0,-5),Vector2(0,4),c,3,true)
			draw_circle(Vector2(0,9),1.8,c,true,-1,true)
		"pret", "attente":
			draw_circle(Vector2.ZERO, 16, c, false, 3, true)
			if symbole == "pret":
				draw_polyline(PackedVector2Array([Vector2(-9,0), Vector2(-3,6), Vector2(9,-7)]),c,3.8,true)
			else:
				draw_polyline(PackedVector2Array([Vector2(0,-11),Vector2.ZERO,Vector2(7,6)]),c,3,true)
