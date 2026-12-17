extends Control
## Lecture seule des vraies commandes, y compris les poses rembobinées.
const S := preload("res://ui/refonte/en_jeu/style.gd")
const LARGEUR := 300.0
const DUREE_APPUI := .18
var kart: Kart
var couleur := S.CREME
var appui := 0.0
var volant: ProgressBar
var gaz: ProgressBar
var frein: ProgressBar
var saut: Label
var figure: Label
var titre: Label
var direction := ColorRect.new()
func _ready() -> void:
	custom_minimum_size = Vector2(LARGEUR, 172)
	mouse_filter = MOUSE_FILTER_IGNORE
	titre = S.texte(self, 22, S.CITRON)
	titre.text = "Commandes"
	S.placer(titre, 0, 0, LARGEUR, 30)
	var index := 0
	for nom in ["Volant", "Gaz", "Frein"]:
		var l := S.texte(self, 18)
		l.text = nom
		S.placer(l, 0, 35 + index * 30, 80, 28)
		var b := ProgressBar.new()
		b.show_percentage = false
		b.max_value = 1
		b.add_theme_stylebox_override("background", S.boite(Color("#44625b"), 5))
		b.add_theme_stylebox_override("fill", S.boite(Color("#ff7f87") if index == 2 else S.CITRON, 5))
		add_child(b)
		S.placer(b, 90, 43 + index * 30, LARGEUR - 90, 12)
		if index == 0: volant = b
		elif index == 1: gaz = b
		else: frein = b
		index += 1
	volant.add_theme_stylebox_override("fill", S.boite(Color.TRANSPARENT, 0))
	direction.color = S.CITRON
	direction.mouse_filter = MOUSE_FILTER_IGNORE
	volant.add_child(direction)
	var centre := ColorRect.new()
	centre.color = S.CREME
	centre.mouse_filter = MOUSE_FILTER_IGNORE
	volant.add_child(centre)
	S.placer(centre, (LARGEUR - 90) / 2, 0, 2, 12)
	saut = S.texte(self, 18)
	saut.text = "Saut / dérapage"
	S.placer(saut, 0, 135, 205, 30)
	figure = S.texte(self, 18)
	figure.text = "Figure"
	S.placer(figure, 215, 135, 85, 30)
func _physics_process(_delta: float) -> void:
	if is_instance_valid(kart) and kart.commandes and kart.commandes.derapage_appui: appui = DUREE_APPUI
func _process(delta: float) -> void:
	if not is_node_ready(): return
	appui = maxf(0, appui - delta)
	var c: KartInput = kart.commandes if is_instance_valid(kart) else null
	volant.value = (c.direction + 1) / 2 if c else .5
	var milieu := (LARGEUR - 90) / 2
	var bout := milieu + (clampf(c.direction, -1, 1) if c else 0.0) * milieu
	S.placer(direction, minf(milieu, bout), 0, absf(bout - milieu), 12)
	gaz.value = c.gaz if c else 0
	frein.value = c.frein if c else 0
	titre.add_theme_color_override("font_color", couleur)
	saut.add_theme_color_override("font_color", S.CITRON if c and (c.derapage or appui > 0) else S.PALE)
	figure.add_theme_color_override("font_color", S.CITRON if is_instance_valid(kart) and kart.aura.en_vol and kart.aura.figure else S.PALE)
