extends Control

@export var type: String
var teinte := Color("#af75f8")
var titre := ""
var age := 0.0
const ICONES := preload("res://effets/effet_mvp.gd").ICONES

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if type == "popup":
		titre = "ALERTE !"
	elif type == "ordre":
		titre = "TOUT DROIT !"
	else:
		titre = "◉"
	resized.connect(queue_redraw)

func jouer(contenu: String, couleur: Color) -> void:
	titre = contenu
	teinte = couleur
	age = 0
	show()
	queue_redraw()

func _process(delta: float) -> void:
	var duree_animation := .50 if type == "tirage" else .23
	if not visible or age > duree_animation:
		return
	age += delta
	queue_redraw()

func _draw() -> void:
	var impact := 1.0 - clampf(age * 5,0,1)
	var secousse := Vector2(sin(age * 75) * impact * 6, cos(age * 57) * impact * 4)
	var fond := Rect2(secousse, size)
	var police := ThemeDB.fallback_font
	if type == "popup":
		var hauteur := clampf(size.y * .24, 16, 29)
		draw_rect(Rect2(secousse + Vector2(4,5), size), Color(0.06,.04,.16,.52))
		draw_rect(fond, teinte)
		draw_rect(fond, Color("#211b38"), false, 2)
		draw_rect(Rect2(secousse, Vector2(size.x, hauteur)), teinte.darkened(.64))
		draw_string(police, secousse + Vector2(8,hauteur - 5), titre, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
		draw_string(police, secousse + Vector2(size.x-19,hauteur - 4), "×", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
		draw_rect(Rect2(secousse + Vector2(size.x*.14,size.y*.61), Vector2(size.x*.5,4)), teinte.lightened(.47))
		draw_rect(Rect2(secousse + Vector2(size.x*.14,size.y*.75), Vector2(size.x*.32,3)), teinte.darkened(.25))
		return
	var bulle := StyleBoxFlat.new()
	bulle.bg_color = Color("#fff3d4") if type == "ordre" else Color("#452b71")
	bulle.border_color = Color("#251a35") if type == "ordre" else teinte
	bulle.set_border_width_all(3)
	bulle.set_corner_radius_all(17)
	draw_style_box(bulle, fond)
	var contenu := titre
	if type == "tirage":
		var cles := ICONES.keys()
		var choix: String = cles[int(age * 17) % cles.size()] if age < .48 else titre
		contenu = ICONES.get(choix, "◉")
	else:
		draw_colored_polygon(PackedVector2Array([secousse + Vector2(size.x*.72,size.y-3),
			secousse + Vector2(size.x*.8,size.y-3), secousse + Vector2(size.x*.78,size.y+14)]), bulle.border_color)
	var taille := clampi(int(size.y * .58), 16, 37)
	var mesure := police.get_string_size(contenu, HORIZONTAL_ALIGNMENT_LEFT, -1, taille)
	draw_string(police, secousse + Vector2((size.x - mesure.x) / 2, size.y / 2 + taille * .34),
		contenu, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Color("#21192c") if type == "ordre" else Color.WHITE)
