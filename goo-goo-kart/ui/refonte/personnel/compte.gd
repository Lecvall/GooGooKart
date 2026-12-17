extends "res://ui/refonte/personnel/cadre.gd"
var hote: Control
var formulaire: VBoxContainer
var navigation_compte: HBoxContainer
var retour: Button
var progression: Label
var jouer: Button
var bascule: Button

func installer(panneau_compte: Control) -> void:
	hote = panneau_compte
	var commandes := preload("res://ui/hud/commandes_tactiles.gd")
	var menu = hote.get_meta("menu", null)
	construire("Mon compte", menu.tactile if menu else commandes.disponible())
	navigation_compte = onglets
	formulaire = panneau(contenu, 1.2)
	var colonne := defilement(formulaire)
	colonne.add_theme_constant_override("separation", 15 if not mobile else 10)
	colonne.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	var bord := style(Color("0a3431fa"), 23, 12)
	bord.content_margin_left = 28
	bord.content_margin_right = 28
	bord.set_border_width_all(2)
	bord.border_color = Color("81b5a2")
	formulaire.get_parent().add_theme_stylebox_override("panel", bord)
	hote.colonne = colonne
	hote.vue = colonne.get_parent()
	hote.panneau = formulaire.get_parent()
	var defi := panneau(contenu)
	marges_detail(defi)
	var affiche := Control.new()
	affiche.size_flags_vertical = Control.SIZE_EXPAND_FILL
	affiche.custom_minimum_size.y = 70
	defi.add_theme_constant_override("separation", 5)
	defi.add_child(affiche)
	var rayons := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/refonte/personnel/rayons_or.gdshader")
	rayons.material = mat
	rayons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	affiche.add_child(rayons)
	rayons.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rayons.offset_top = -10
	rayons.offset_left = -24
	rayons.offset_right = 24
	rayons.resized.connect(func(): mat.set_shader_parameter("taille", rayons.size))
	var kart := image(affiche, "res://ui/refonte/personnel/or.png", Vector2.ZERO)
	kart.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	kart.offset_bottom = -18
	var titre := texte(defi, "Défi or", 32, Color("#ffdf86"))
	ombrer(titre)
	var description := paragraphe(defi, "Sauvegardez vos chronos Speedrun et votre progression vers le kart or.", 20)
	description.custom_minimum_size.y = 90
	progression = paragraphe(defi, "", 20, CITRON)
	retour = commande("B", "Retour", hote._fermer)
	bascule = commande("X", "Inscription", changer_formulaire)
	jouer = commande("Y", "Retour au jeu" if hote.compte.connecte() else "Continuer en invité", hote._fermer, true)

func changer_formulaire() -> void:
	if not hote.attente and bascule.visible:
		hote.inscription = not hote.inscription
		hote._construire()

func actualiser() -> void:
	bascule.visible = not hote.compte.connecte() and hote.compte.restauration == "terminee"
	bascule.text = "Connexion" if hote.inscription else "Inscription"
	jouer.text = "Retour" if hote.compte.restauration != "terminee" else ("Retour au jeu" if hote.compte.connecte() else "Continuer en invité")
	var menu = hote.get_meta("menu", null)
	progression.visible = hote.compte.connecte()
	if menu and progression.visible:
		menu._progression(progression)
	for enfant in navigation_compte.get_children():
		navigation_compte.remove_child(enfant)
		enfant.queue_free()
	if hote.compte.restauration != "terminee":
		texte(navigation_compte, "Session à vérifier", 23, CITRON)
	elif hote.compte.connecte():
		texte(navigation_compte, "Connecté", 24, CITRON)
	else:
		for creation in [false, true]:
			bouton(navigation_compte, "Inscription" if creation else "Connexion", func():
				if hote.attente:
					return
				hote.inscription = creation
				hote._construire(), creation == hote.inscription)

func adapter(zone: Rect2) -> void:
	var facteur := minf(zone.size.x / 1152.0, get_viewport_rect().size.y / 648.0)
	# Quand le clavier virtuel est affiché, le formulaire défile dans l'espace restant.
	scale = Vector2.ONE * facteur
	size = Vector2(1152, maxf(230, zone.size.y / facteur))
	position = zone.position + Vector2((zone.size.x - size.x * facteur) / 2, 0)
	contenu.get_child(1).visible = zone.size.y >= get_viewport_rect().size.y * 0.8
