## Visée locale, lisible avec une souris, une manette ou un écran tactile.
extends Control
var frappe: Node

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var e: Dictionary = frappe.pouvoirs.effets.get(frappe.numero_local, {})
	if e.is_empty():
		return
	var police := preload("res://ui/polices/texte.tres")
	var couleur := Color("#9bf4ff") if frappe.delai_local <= 0 else Color("#ffdb77")
	draw_rect(Rect2(0, 0, size.x, 66), Color("#132d3d", .94))
	draw_rect(Rect2(0, size.y - 46, size.x, 46), Color("#132d3d", .94))
	var titre := "FRAPPE AÉRIENNE   |   %d / 3 MISSILES   |   %d s" % [e.pose_sol.get("missiles", 3), ceili(e.restant)]
	# Réserver à droite la place du bouton tactile Pause, même sur petit écran.
	var taille_titre := mini(25, floori(25 * maxf(1, size.x - 125) / police.get_string_size(titre, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x))
	draw_string(police, Vector2(25, 41), titre, HORIZONTAL_ALIGNMENT_LEFT, -1, taille_titre, Color("#d0f9ff"))
	draw_string(police, Vector2(25, size.y - 17), "Clic / Tap : tirer    |    Stick : viser + bouton objet : tirer", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	var point: Vector2 = frappe.curseur
	draw_arc(point, 19, 0, TAU, 48, Color("#102835"), 6, true)
	draw_arc(point, 19, 0, TAU, 48, couleur, 2, true)
	for axe in [Vector2.RIGHT, Vector2.DOWN]:
		for sens in [-1, 1]:
			draw_line(point + axe * 10 * sens, point + axe * 30 * sens, couleur, 2, true)
	draw_circle(point, 3, couleur)
