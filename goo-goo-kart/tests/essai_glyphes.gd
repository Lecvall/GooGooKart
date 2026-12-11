extends SceneTree

const SPECIAUX := "·²ⒶⒷⓍⓎ◉›‹🔒✚♫♪ᵉʳ★−➤✦♨◆⌖°"
const CUBE := preload("res://partie/cube_bonus.tscn")
const KART := preload("res://karts/kart_reseau.tscn")
const HUD := preload("res://ui/hud.tscn")
const EFFET := preload("res://effets/effet_mvp.gd")
var erreurs := 0

func _initialize() -> void:
	verifier.call_deferred()

func verifier() -> void:
	var label := Label.new()
	root.add_child(label)
	verifier_police("Label sans thème local", label.get_theme_font("font"))
	var riche := RichTextLabel.new()
	root.add_child(riche)
	for variante in ["normal_font", "bold_font", "italics_font", "bold_italics_font", "mono_font"]:
		verifier_police("RichTextLabel " + variante, riche.get_theme_font(variante))
	var hud := HUD.instantiate()
	root.add_child(hud)
	hud.set_process(false)
	verifier_police("Tableau des scores", hud.get_node("%Titre").get_theme_font("font"))
	for scene in [CUBE, KART]:
		var instance: Node = scene.instantiate()
		verifier_label_3d(instance)
		instance.free()
	for type in ["bras", "paralyse", "degats", "aleatoire", "onde", "brouille"]:
		var effet := EFFET.new()
		effet.type = type
		root.add_child(effet)
		verifier_label_3d(effet)
		effet.free()
	quit(1 if erreurs else 0)

func verifier_label_3d(racine: Node) -> void:
	for noeud: Label3D in racine.find_children("*", "Label3D", true, false):
		verifier_police("Label3D " + str(noeud.name), noeud.font)

func verifier_police(noeud: String, police: Font) -> void:
	if police == null:
		push_error("%s utilise la police intégrée de Godot" % noeud)
		erreurs += 1
		return
	for caractere in SPECIAUX:
		if not police.has_char(caractere.unicode_at(0)):
			push_error("%s : glyphe %s manquant dans %s" % [noeud, caractere, police.resource_path])
			erreurs += 1
