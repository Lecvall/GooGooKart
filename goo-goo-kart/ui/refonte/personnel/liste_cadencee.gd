extends Control
## Une fenêtre contient un nombre entier de rangées, y compris au défilement.
var liste := VBoxContainer.new()
var defilement := ScrollContainer.new()
var lignes_visibles := 10
var espacement := 3
var hauteur_ligne := 0
var derniere_taille := Vector2.ZERO
var dernier_nombre := -1
var ajustement := false

func _init(nombre := 10, separation := 3) -> void:
	lignes_visibles = nombre
	espacement = separation
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(defilement)
	defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defilement.follow_focus = true
	var marge := MarginContainer.new()
	marge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marge.add_theme_constant_override("margin_right", 18)
	defilement.add_child(marge)
	marge.add_child(liste)
	liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	liste.add_theme_constant_override("separation", espacement)
	defilement.get_v_scroll_bar().value_changed.connect(_aligner)

func _process(_delta: float) -> void:
	if size != derniere_taille or liste.get_child_count() != dernier_nombre:
		calibrer()

func calibrer() -> void:
	derniere_taille = size
	dernier_nombre = liste.get_child_count()
	hauteur_ligne = maxi(1, floori((size.y - espacement * (lignes_visibles - 1)) / lignes_visibles))
	for ligne: Control in liste.get_children():
		ligne.custom_minimum_size.y = hauteur_ligne
	defilement.size = Vector2(size.x, hauteur_ligne * lignes_visibles + espacement * (lignes_visibles - 1))
	var barre := defilement.get_v_scroll_bar()
	barre.step = hauteur_ligne + espacement
	_aligner(barre.value)

func _aligner(valeur: float) -> void:
	if ajustement or hauteur_ligne < 1:
		return
	ajustement = true
	defilement.scroll_vertical = roundi(valeur / (hauteur_ligne + espacement)) * (hauteur_ligne + espacement)
	ajustement = false
