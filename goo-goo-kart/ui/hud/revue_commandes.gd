## Commandes du bot suivi dans la revue : volant, gaz, frein, saut/dérapage et figure.
## Lit seulement le KartInput du kart, que le pilote remplit à chaque pas physique.
extends Control

const CREME := Color("#fff4d7")
const CITRON := Color("#d6ff4b")
const FOND := Color("#0b2420")
const ROUGE := Color("#ff5969")
const TEXTE := preload("res://ui/polices/texte.tres")
const GRAS := preload("res://ui/polices/titre.tres")
const LARGEUR := 236.0
## Un appui ne dure qu'un pas physique : le garder visible un instant.
const DUREE_APPUI := 0.18

var kart: Kart
var couleur := CREME
var appui := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(LARGEUR, 128)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _physics_process(_delta: float) -> void:
	if is_instance_valid(kart) and kart.commandes and kart.commandes.derapage_appui:
		appui = DUREE_APPUI

func _process(delta: float) -> void:
	appui = maxf(0.0, appui - delta)
	queue_redraw()

func _draw() -> void:
	draw_string(GRAS, Vector2(0, 16), "Commandes", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, couleur)
	var c: KartInput = kart.commandes if is_instance_valid(kart) else null
	var direction := c.direction if c else 0.0
	var gaz := c.gaz if c else 0.0
	var frein := c.frein if c else 0.0
	# Volant : la barre part du centre vers la gauche ou la droite.
	_titre("Volant", 40)
	var volant := Rect2(64, 29, LARGEUR - 64, 14)
	draw_rect(volant, FOND)
	var milieu := volant.position.x + volant.size.x / 2
	var bout := milieu + clampf(direction, -1, 1) * volant.size.x / 2
	draw_rect(Rect2(minf(milieu, bout), volant.position.y, absf(bout - milieu), volant.size.y), CITRON)
	draw_line(Vector2(milieu, volant.position.y - 2), Vector2(milieu, volant.end.y + 2), CREME, 2)
	_jauge("Gaz", 62, gaz, CITRON)
	_jauge("Frein", 84, frein, ROUGE)
	var en_vol := is_instance_valid(kart) and kart.aura.en_vol
	_pastille("Saut / dérapage", Rect2(0, 100, 144, 24), c != null and c.derapage, appui > 0.0)
	_pastille("Figure", Rect2(150, 100, LARGEUR - 150, 24), en_vol and kart.aura.figure, false)

func _titre(texte: String, y: float) -> void:
	draw_string(TEXTE, Vector2(0, y), texte, HORIZONTAL_ALIGNMENT_LEFT, 60, 15, CREME)

func _jauge(nom: String, y: float, valeur: float, teinte: Color) -> void:
	_titre(nom, y)
	var cadre := Rect2(64, y - 11, LARGEUR - 64, 14)
	draw_rect(cadre, FOND)
	draw_rect(Rect2(cadre.position, Vector2(cadre.size.x * clampf(valeur, 0, 1), cadre.size.y)), teinte)

func _pastille(texte: String, cadre: Rect2, actif: bool, flash: bool) -> void:
	var fond := CREME if flash else (CITRON if actif else FOND)
	var style := StyleBoxFlat.new()
	style.bg_color = fond
	style.set_corner_radius_all(8)
	draw_style_box(style, cadre)
	var encre := FOND if actif or flash else Color(CREME, 0.55)
	draw_string(TEXTE, Vector2(cadre.position.x, cadre.position.y + 17), texte, HORIZONTAL_ALIGNMENT_CENTER, cadre.size.x, 14, encre)
