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
var termine := false
var reussi := false
var age_fin := 0.0

func _ready() -> void:
	visibility_changed.connect(func(): age = 0.0)

func terminer(succes: bool) -> void:
	termine = true
	reussi = succes
	age_fin = 0.0

func _process(delta: float) -> void:
	if visible:
		age += delta
		if termine:
			age_fin += delta
			if age_fin > .7:
				hide()
		queue_redraw()

func _draw() -> void:
	var clignement := .05 * absf(sin(age * 2.6))
	var ouverture := 1.0 if termine else lerpf(1.0, .10 + .6 * clampf(reveil, 0, 1) + clignement, smoothstep(0.0, FERMETURE, age))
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
	var largeur := minf(size.x - 32, 620 * echelle)
	var cadre := Rect2((size.x - largeur) / 2, size.y * .67, largeur, 210 * echelle)
	if termine:
		cadre.position.y -= 12 * echelle * sin(minf(age_fin / .7, 1.0) * PI)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#173934f2")
	style.border_color = CILS if not termine or reussi else Color("#ff8b79")
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	draw_style_box(style, cadre)
	var titre := "RÉVEILLE-TOI !"
	if termine:
		titre = "BIEN JOUÉ !" if reussi else "TEMPS ÉCOULÉ"
	ligne(TITRE, titre, cadre.position.y + 42 * echelle, roundi(30 * echelle), style.border_color)
	var touche: String = "DÉRAPER" if preload("res://ui/hud/commandes_tactiles.gd").disponible() else get_node("/root/Commandes").texte("deraper")
	ligne(GRAS, touche, cadre.position.y + 87 * echelle, roundi(30 * echelle), Color.WHITE)
	ligne(GRAS, "Appuie plusieurs fois pour te réveiller", cadre.position.y + 119 * echelle, roundi(21 * echelle), Color("#fff4d7"))
	var jauge := Rect2(cadre.position + Vector2(26, 142) * echelle, Vector2(largeur - 52 * echelle, 18 * echelle))
	draw_rect(jauge, Color("#09251f"))
	draw_rect(Rect2(jauge.position, Vector2(jauge.size.x * clampf(reveil, 0, 1), jauge.size.y)), style.border_color)
	ligne(GRAS, "%d / 10 appuis" % mini(10, roundi(reveil * 10)), cadre.position.y + 189 * echelle, roundi(20 * echelle), Color.WHITE)

func ligne(police: Font, contenu: String, y: float, taille: int, couleur: Color) -> void:
	draw_string(police, Vector2(0, y), contenu, HORIZONTAL_ALIGNMENT_CENTER, size.x, maxi(taille, 12), couleur)
