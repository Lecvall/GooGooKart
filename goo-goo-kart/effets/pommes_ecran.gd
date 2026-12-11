## Paupières du pilote tombé dans les pommes. Chaque appui sur le saut les rouvre un peu.
extends Control

const TITRE := preload("res://ui/polices/gras_italique.tres")
const GRAS := preload("res://ui/polices/gras.tres")
const PAUPIERE := Color("#24131f")
const CILS := Color("#b9d63c")
const FERMETURE := 0.45
const PAS := 32

## Avancement du réveil, de 0 à 1.
var reveil := 0.0
var age := 0.0

func _ready() -> void:
	visibility_changed.connect(func(): age = 0.0)

func _process(delta: float) -> void:
	if visible:
		age += delta
		queue_redraw()

func _draw() -> void:
	var clignement := .05 * absf(sin(age * 2.6))
	var ouverture := lerpf(1.0, .10 + .6 * clampf(reveil, 0, 1) + clignement, smoothstep(0.0, FERMETURE, age))
	var milieu := size.y * .5
	var haut := PackedVector2Array()
	var bas := PackedVector2Array()
	for i in PAS + 1:
		var u := i / float(PAS)
		var ecart := milieu * ouverture * sqrt(maxf(0.0, 1.0 - pow(2.0 * u - 1.0, 2) * .9 * (1.0 - ouverture)))
		haut.append(Vector2(u * size.x, milieu - ecart))
		bas.append(Vector2(u * size.x, milieu + ecart))
	if ouverture < .995:
		draw_colored_polygon(haut + PackedVector2Array([Vector2(size.x, -1), Vector2(0, -1)]), PAUPIERE)
		draw_colored_polygon(bas + PackedVector2Array([Vector2(size.x, size.y + 1), Vector2(0, size.y + 1)]), PAUPIERE)
		var epaisseur := maxf(2.0, size.y * .008)
		draw_polyline(haut, CILS, epaisseur, true)
		draw_polyline(bas, CILS, epaisseur, true)
	if age < FERMETURE:
		return
	var echelle := size.y / 1080.0
	ligne(TITRE, "TU ES TOMBÉ DANS LES POMMES !", size.y * .30, roundi(52 * echelle), CILS)
	ligne(GRAS, "Martèle SAUT / DÉRAPAGE pour te réveiller !", size.y * .74, roundi(32 * echelle), Color.WHITE)
	var jauge := Rect2(size.x * .5 - 220 * echelle, size.y * .77, 440 * echelle, 22 * echelle)
	draw_rect(jauge, Color("#4a2f40"))
	draw_rect(Rect2(jauge.position, Vector2(jauge.size.x * clampf(reveil, 0, 1), jauge.size.y)), CILS)

func ligne(police: Font, contenu: String, y: float, taille: int, couleur: Color) -> void:
	draw_string(police, Vector2(0, y), contenu, HORIZONTAL_ALIGNMENT_CENTER, size.x, maxi(taille, 12), couleur)
