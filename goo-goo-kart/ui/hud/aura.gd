extends PanelContainer
## Lecture de l'état répliqué ; ce HUD ne décide jamais de récompense.
var partie: Node
var jauge := ProgressBar.new()
var titre := Label.new()
var aide := Label.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -150
	offset_right = 150
	offset_top = 82
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color("173934e8")
	fond.set_corner_radius_all(10)
	fond.content_margin_left = 14
	fond.content_margin_right = 14
	fond.content_margin_top = 6
	fond.content_margin_bottom = 7
	add_theme_stylebox_override("panel", fond)
	var colonne := VBoxContainer.new()
	add_child(colonne)
	colonne.add_child(titre)
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titre.add_theme_font_override("font", preload("res://ui/polices/titre.tres"))
	titre.add_theme_color_override("font_color", Color("d6ff4b"))
	titre.add_theme_font_size_override("font_size", 18)
	jauge.max_value = 100
	jauge.show_percentage = false
	jauge.custom_minimum_size = Vector2(260, 9)
	var plein := StyleBoxFlat.new()
	plein.bg_color = Color("d6ff4b")
	plein.set_corner_radius_all(4)
	jauge.add_theme_stylebox_override("fill", plein)
	colonne.add_child(jauge)
	colonne.add_child(aide)
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aide.add_theme_font_size_override("font_size", 13)

func _process(_delta: float) -> void:
	var kart: Kart = partie.get_node_or_null("Karts/" + str(multiplayer.get_unique_id()))
	visible = partie.course != null and kart != null and not get_tree().paused and partie.phase == "en_cours" and (kart.aura.en_vol or kart.aura.retour > 0.0 or kart.aura.klaxon_possible()) and not partie.commandes_locales_suspendues
	if not visible:
		return
	var aura = kart.aura
	jauge.value = aura.points
	titre.text = "AURA  %d / 100  ·  +%d %%" % [roundi(aura.points), roundi(aura.points*0.5)]
	if aura.en_vol:
		aide.text = "FIGURE EN COURS" if aura.figure else "DRIFT MAINTENANT !"
	elif aura.klaxon_possible():
		aide.text = "KLAXONNE ! " + get_node("/root/Commandes").texte("klaxon") + " · +5"
	elif aura.retour > 0.0:
		aide.text = aura.message
	else:
		aide.text = "Rampe + " + get_node("/root/Commandes").texte("deraper") + " · +20 / raté −15"
