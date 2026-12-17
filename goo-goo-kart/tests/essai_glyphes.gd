extends SceneTree

const SPECIAUX := "·²ⒶⒷⓍⓎ◉›‹🔒✚♫♪ᵉʳ★−➤✦♨◆⌖°▶◀←↑→↓♠"
const CUBE := preload("res://partie/cube_bonus.tscn")
const KART := preload("res://karts/kart_reseau.tscn")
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
	var hud: SceneState = load("res://ui/hud.tscn").get_state()
	var theme_hud: Theme
	for i in hud.get_node_count():
		if hud.get_node_path(i) == NodePath("./Interface"):
			for j in hud.get_node_property_count(i):
				if hud.get_node_property_name(i, j) == &"theme":
					theme_hud = hud.get_node_property_value(i, j)
	verifier_police("Tableau des scores et Vénérarbre", theme_hud.default_font if theme_hud else null)
	var revue: GDScript = load("res://ui/hud/revue.gd")
	verifier_police("Commandes de revue", revue.TITRE, "◀▶")
	for scene in [CUBE, KART]:
		var instance: Node = scene.instantiate()
		verifier_label_3d(instance)
		instance.free()
	for chemin in ["modes/course/googoo/googoo.tscn", "modes/course/blocus_2/blocus_2.tscn", "arenes/casino/casino.tscn"]:
		var decor: Node = load("res://" + chemin).instantiate()
		root.add_child(decor)
		var nombre := 0
		for inscription: Label3D in decor.find_children("*", "Label3D", true, false):
			var texte := inscription.text
			if texte.contains("←") or texte.contains("↑") or texte.contains("↓") or texte.contains("♠"):
				# Sans police explicite, Label3D résout celle du thème projet.
				var police := inscription.font
				if police == null:
					police = ThemeDB.get_project_theme().get_font(&"font", &"Label3D")
				verifier_police("%s/%s" % [chemin, inscription.name], police, texte)
				nombre += 1
		if nombre == 0:
			push_error("Aucune inscription à contrôler dans " + chemin)
			erreurs += 1
		decor.free()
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

func verifier_police(noeud: String, police: Font, texte := SPECIAUX) -> void:
	if police == null:
		push_error("%s utilise la police intégrée de Godot" % noeud)
		erreurs += 1
		return
	for caractere in texte:
		if not police.has_char(caractere.unicode_at(0)):
			push_error("%s : glyphe %s manquant dans %s" % [noeud, caractere, police.resource_path])
			erreurs += 1
