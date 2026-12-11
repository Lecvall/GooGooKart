extends Control

@export var type: String
@export var teinte := Color("#af75f8")
var titre := ""
var age := 0.0
# Réduites à 512 px et chargées avec la scène, avant la partie : afficher une fenêtre ne lit aucun fichier.
const MEMES: Array[Texture2D] = [
	preload("res://effets/memes/burning_house.webp"),
	preload("res://effets/memes/lol_troll.webp"),
	preload("res://effets/memes/nice.webp"),
	preload("res://effets/memes/troll_face.webp"),
	preload("res://effets/memes/unnamed.webp"),
	preload("res://effets/memes/yes_kids.webp"),
	preload("res://effets/memes/are_U_sure.webp"),
	preload("res://effets/memes/chill_guy.webp"),
	preload("res://effets/memes/choc.webp"),
	preload("res://effets/memes/wait.webp"),
]
const BANDEAU := 24.0
var image: Texture2D = MEMES[0]
const ICONES := preload("res://effets/effet_mvp.gd").ICONES

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if type == "popup":
		titre = "ALERTE !"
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
	var police := get_theme_font("font", "Label")
	if type == "popup":
		draw_rect(Rect2(secousse + Vector2(4,5), size), Color(0.06,.04,.16,.52))
		draw_texture_rect(image, Rect2(secousse + Vector2(0,BANDEAU), size - Vector2(0,BANDEAU)), false)
		draw_rect(Rect2(secousse, Vector2(size.x, BANDEAU)), teinte.darkened(.64))
		draw_rect(fond, Color("#211b38"), false, 2)
		draw_string(police, secousse + Vector2(8,BANDEAU - 7), titre, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
		draw_string(police, secousse + Vector2(size.x-19,BANDEAU - 6), "×", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
		return
	var bulle := StyleBoxFlat.new()
	bulle.bg_color = teinte.darkened(.82)
	bulle.border_color = teinte
	bulle.set_border_width_all(3)
	bulle.set_corner_radius_all(17)
	draw_style_box(bulle, fond)
	var cles := ICONES.keys()
	var choix: String = cles[int(age * 17) % cles.size()] if age < .48 else titre
	var contenu: String = ICONES.get(choix, "◉")
	var taille := clampi(int(size.y * .58), 16, 37)
	var mesure := police.get_string_size(contenu, HORIZONTAL_ALIGNMENT_LEFT, -1, taille)
	draw_string(police, secousse + Vector2((size.x - mesure.x) / 2, size.y / 2 + taille * .34),
		contenu, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Color.WHITE)
