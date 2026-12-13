## Filtre drôle des options sur le monde de la partie. Le HUD (calque 2) reste lisible au-dessus.
extends CanvasLayer

var matiere := ShaderMaterial.new()


func _ready() -> void:
	layer = 1
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	matiere.shader = preload("res://core/filtre_ecran.gdshader")
	rect.material = matiere
	add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Commandes.filtre_change.connect(appliquer)
	appliquer()


func appliquer() -> void:
	# Sans filtre, le calque ne coûte rien.
	visible = Commandes.filtre > 0
	matiere.set_shader_parameter("mode", Commandes.filtre)
