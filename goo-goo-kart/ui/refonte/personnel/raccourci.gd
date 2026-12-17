## Le bouton conserve son texte natif pour la capture et les lecteurs d’écran.
extends Button

const UI := preload("res://ui/refonte/depart/ecrans.gd")
const LETTRES := {"Ⓐ":"A", "Ⓑ":"B", "Ⓧ":"X", "Ⓨ":"Y"}

func _ready() -> void:
	for etat in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
		add_theme_color_override(etat, Color.TRANSPARENT)
	for etat in ["normal", "hover", "pressed"]:
		add_theme_stylebox_override(etat, UI.style(Color("082c2a"), 24))
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _draw() -> void:
	var police := UI.POLICE
	var parties := text.replace(" / ", "   ·   ").split("   ·   ")
	var taille := 18
	var total := 0.0
	for corps in range(18, 10, -1):
		taille = corps
		total = 18.0 * (parties.size() - 1)
		for partie in parties:
			total += 23.0 if partie in LETTRES else police.get_string_size(partie, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
		if total <= size.x - 12:
			break
	var x := (size.x - total) * .5
	var y := (size.y + police.get_ascent(taille) - police.get_descent(taille)) * .5
	for i in parties.size():
		if i:
			draw_circle(Vector2(x + 9, size.y * .5), 2, UI.CITRON, true, -1, true)
			x += 18
		var partie := parties[i]
		if partie in LETTRES:
			draw_circle(Vector2(x + 11.5, size.y * .5), 11, UI.CITRON, true, -1, true)
			draw_string(police, Vector2(x, y), LETTRES[partie], HORIZONTAL_ALIGNMENT_CENTER, 23, taille, UI.SOMBRE)
			x += 23
		else:
			draw_string(police, Vector2(x, y), partie, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, UI.CITRON)
			x += police.get_string_size(partie, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
