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
	var valide: bool = not frappe.sol_vise.is_empty()
	var couleur := Color("#9bf4ff") if frappe.delai_local <= 0 else Color("#ffdb77")
	if not valide:
		couleur = Color("#ff766b")
	draw_rect(Rect2(0, 0, size.x, 66), Color("#132d3d", .94))
	draw_rect(Rect2(0, size.y - 46, size.x, 46), Color("#132d3d", .94))
	var titre := "FRAPPE AÉRIENNE   |   %d / 3 MISSILES RESTANTS   |   %d s" % [e.pose_sol.get("missiles", 3), ceili(e.restant)]
	# Réserver à droite la place du bouton tactile Pause, même sur petit écran.
	var taille_titre := mini(25, floori(25 * maxf(1, size.x - 125) / police.get_string_size(titre, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x))
	draw_string(police, Vector2(25, 41), titre, HORIZONTAL_ALIGNMENT_LEFT, -1, taille_titre, Color("#d0f9ff"))
	var aide: String = frappe.aide()
	var taille_aide := mini(20, floori(20 * maxf(1, size.x - 50) / police.get_string_size(aide, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x))
	draw_string(police, Vector2(25, size.y - 17), aide, HORIZONTAL_ALIGNMENT_LEFT, -1, taille_aide, Color.WHITE)
	var point: Vector2 = frappe.curseur
	if valide:
		# Le cercle annonce sur le sol le vrai rayon de dégâts, même sur un toit.
		var cercle := PackedVector2Array()
		var centre: Vector3 = frappe.sol_vise.position + Vector3.UP * .05
		for i in 65:
			var angle := TAU * i / 64
			cercle.append(frappe.camera.unproject_position(centre + Vector3(cos(angle), 0, sin(angle)) * frappe.RAYON))
		draw_colored_polygon(cercle, Color(couleur, .12))
		draw_polyline(cercle, Color("#102835"), 5, true)
		draw_polyline(cercle, couleur, 2, true)
	else:
		draw_string(police, point + Vector2(26, -28), "Vise le sol de l'arène", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, couleur)
	draw_arc(point, 19, 0, TAU, 48, Color("#102835"), 6, true)
	draw_arc(point, 19, 0, TAU, 48, couleur, 2, true)
	for axe in [Vector2.RIGHT, Vector2.DOWN]:
		for sens in [-1, 1]:
			draw_line(point + axe * 10 * sens, point + axe * 30 * sens, couleur, 2, true)
	draw_circle(point, 3, couleur)
