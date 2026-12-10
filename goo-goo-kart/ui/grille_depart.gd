extends Control

signal rejoindre(adresse: String, pseudo: String)
const PILOTES := preload("res://karts/pilotes.gd")
const ARENE := "Arène d’essai"
const ARENES := [
	[ARENE, "res://ui/vitrine/arenes/essai.webp", true],
	["Docks salés", "res://ui/vitrine/arenes/docks.webp", false],
	["Mine de braise", "res://ui/vitrine/arenes/mine.webp", false],
	["Jardin suspendu", "res://ui/vitrine/arenes/jardin.webp", false],
	["Toits du néon", "res://ui/vitrine/arenes/toits.webp", false],
	["Lac gelé", "res://ui/vitrine/arenes/lac.webp", false],
]
var police_titre := load("res://ui/polices/titre.tres")
var police_texte := load("res://ui/polices/texte.tres")
const CITRON := Color("#d6ff4b")
const VERT := Color("#007a68")
const SOMBRE := Color("#173934")
const CREME := Color("#fff4d7")
var cadre := Control.new()
var vitrine: SubViewportContainer
var page := Control.new()
var ecran := ""
var pseudo := "Pilote"
var pilote := 0
var adresse_en_attente := ""
var serveur: Dictionary
var selection: Dictionary
var etat := "Recherche…"
var requete := HTTPRequest.new()
var horloge := Timer.new()
var colonnes: Array[Label] = []
var ligne: Button
var message: Label
var champ_pseudo: LineEdit
var modal: Control
var dernier_focus: Control
var occupe := false
var places := 6
var nom_serveur := ""
var mot_de_passe := ""
var boutons_places: Label
var aide_places: Label
var prefs := ConfigFile.new()

func _ready() -> void:
	theme = load("res://ui/theme/grille_depart.tres")
	serveur = JSON.parse_string(FileAccess.get_file_as_string("res://reseau/serveurs.json"))[0]
	if prefs.load("user://pilote.cfg") == OK:
		pseudo = prefs.get_value("profil", "pseudo", pseudo)
		var enregistre := int(prefs.get_value("profil", "pilote", pilote))
		if PILOTES.valide(enregistre):
			pilote = enregistre
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var bitume := TextureRect.new()
	bitume.texture = load("res://ui/theme/bitume.webp")
	bitume.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bitume.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bitume.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bitume)
	bitume.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cadre)
	cadre.size = Vector2(1152,648)
	cadre.add_child(page)
	add_child(requete)
	requete.timeout = 5
	requete.request_completed.connect(_statut_recu)
	add_child(horloge)
	horloge.timeout.connect(actualiser)
	resized.connect(_adapter)
	_adapter()
	accueil()

func _adapter() -> void:
	var facteur := minf(size.x/1152.0, size.y/648.0)
	cadre.scale = Vector2.ONE * facteur
	cadre.position = (size - cadre.size * facteur) / 2

func _placer(n: Control, parent: Control, x: int, y: int, l: int, h: int) -> void:
	parent.add_child(n)
	n.position = Vector2(x,y)
	n.size = Vector2(l,h)

func _style(couleur: Color, rayon := 18) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = couleur
	style.set_corner_radius_all(rayon)
	style.content_margin_left = 12
	style.content_margin_right = 12
	return style

func _focus() -> StyleBoxFlat:
	var style := _style(Color.TRANSPARENT)
	style.set_border_width_all(4)
	style.border_color = CITRON
	return style

func _panneau(parent: Control, x: int, y: int, l: int, h: int, couleur: Color) -> Panel:
	var n := Panel.new()
	if couleur.a < 1:
		n.add_theme_stylebox_override("panel", _style(couleur, 0))
	elif h < 36:
		n.add_theme_stylebox_override("panel", _style(SOMBRE, 14))
	elif l == 1152:
		n.theme_type_variation = &"Barre"
	_placer(n,parent,x,y,l,h)
	return n

func _texte(parent: Control, valeur: String, x: int, y: int, l: int, h: int, taille := 22, couleur := Color.WHITE, gras := false) -> Label:
	var n := Label.new()
	n.text = valeur
	n.add_theme_font_override("font", police_titre if gras else police_texte)
	n.add_theme_font_size_override("font_size",taille)
	n.add_theme_color_override("font_color",couleur)
	_placer(n,parent,x,y,l,h)
	return n

func _bouton(parent: Control, valeur: String, x: int, y: int, l: int, h: int, action: Callable, taille := 22) -> Button:
	var n := Button.new()
	n.text = valeur
	n.add_theme_font_override("font",police_titre)
	n.add_theme_font_size_override("font_size",taille)
	n.add_theme_color_override("font_disabled_color",Color("#cfdbce"))
	n.focus_entered.connect(func():
		var type := n.theme_type_variation if n.theme_type_variation != &"" else &"Button"
		n.add_theme_stylebox_override("normal", theme.get_stylebox("pressed", type)))
	n.focus_exited.connect(func(): n.remove_theme_stylebox_override("normal"))
	if action.is_valid():
		n.pressed.connect(action)
	else:
		n.disabled = true
		n.focus_mode = Control.FOCUS_NONE
	_placer(n,parent,x,y,l,h)
	return n

func _champ(parent: Control, valeur: String, indice: String, x: int, y: int, l: int, secret := false) -> LineEdit:
	var n := LineEdit.new()
	n.text = valeur
	n.placeholder_text = indice
	n.secret = secret
	n.add_theme_font_override("font",police_texte)
	n.add_theme_font_size_override("font_size",22)
	n.add_theme_stylebox_override("normal",_style(Color("#29544d")))
	n.add_theme_stylebox_override("focus",_focus())
	_placer(n,parent,x,y,l,42)
	return n

func _ouvrir(nom: String) -> void:
	if modal:
		_fermer_modal()
	for enfant in page.get_children():
		page.remove_child(enfant)
		enfant.queue_free()
	ecran = nom
	horloge.stop()
	if not vitrine:
		vitrine = load("res://ui/vitrine/vitrine.gd").new()
		add_child(vitrine)
		move_child(vitrine,1)
		vitrine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vitrine.accueil(nom == "accueil")
	vitrine.visible = nom not in ["pilotes", "arenes"]
	if vitrine.visible:
		vitrine.montrer_pilote(pilote if nom == "accueil" else -1)
	page.modulate.a = 0.6
	create_tween().tween_property(page,"modulate:a",1.0,0.12)

func accueil() -> void:
	_ouvrir("accueil")
	var pavillon := TextureRect.new()
	pavillon.texture = load("res://ui/theme/logo.svg")
	pavillon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_placer(pavillon, page, 42, 48, 480, 194)
	var logo := _texte(page,"GooGoo",112,48,350,104,75,CREME,true)
	var kart := _texte(page,"Kart",204,122,240,100,77,CITRON,true)
	for mot in [logo,kart]:
		mot.rotation = -0.065
		mot.add_theme_constant_override("outline_size",14)
		mot.add_theme_color_override("font_outline_color",SOMBRE)
	_bouton(page,"Solo          🔒 Bientôt",85,350,386,64,Callable(),29)
	_bouton(page,"Multijoueur         »",85,428,386,74,liste,33).grab_focus()
	_panneau(page,0,585,1152,63,SOMBRE)
	_texte(page,"✚   Choisir        Ⓐ   Valider",61,596,710,38,21,CREME,true)
	if not OS.has_feature("web"):
		_bouton(page,"Quitter",979,598,126,37,get_tree().quit)

func _bandeau(parent: Control, titre: String, x: int, y: int, largeur: int, hauteur: int) -> void:
	var bande := _panneau(parent, x, y, largeur, hauteur, VERT)
	bande.theme_type_variation = &"Bandeau"
	var texte := _texte(bande, titre, 103, -3, largeur - 120, hauteur, 42, CREME, true)
	texte.add_theme_constant_override("outline_size", 4)
	texte.add_theme_color_override("font_outline_color", SOMBRE)
	bande.position.x += 8
	bande.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(
		bande, "position:x", float(x), 0.22)

func _animer_carte(bouton: Button, disponible := true) -> void:
	bouton.theme_type_variation = &"Carte" if disponible else &"CarteBloquee"
	bouton.pivot_offset = bouton.size / 2
	bouton.mouse_entered.connect(bouton.grab_focus)
	var animation := [null]
	var agrandir := func(actif: bool):
		if animation[0]:
			animation[0].kill()
		animation[0] = bouton.create_tween()
		bouton.z_index = 1 if actif else 0
		animation[0].set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(
			bouton, "scale", Vector2.ONE * (1.035 if actif else 1.0), 0.16)
	bouton.focus_entered.connect(agrandir.bind(true))
	bouton.focus_exited.connect(agrandir.bind(false))

func _entete(titre: String) -> Panel:
	_bandeau(page, titre, 365, 40, 738, 82)
	if ecran != "arenes":
		_cartouche(ARENE)
	return _panneau(page,396,137,682,402,SOMBRE)

func _cartouche(valeur: String) -> Label:
	var fond := _panneau(page, 35, 484, 317, 60, SOMBRE)
	var nom := _texte(fond, valeur, 0, 0, 317, 60, 35, CREME, true)
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return nom

func liste(avis := "") -> void:
	_ouvrir("liste")
	selection = serveur
	var panneau := _entete("Liste des serveurs")
	_texte(panneau,"Pseudo",23,16,130,45,24,CREME,true)
	champ_pseudo = _champ(panneau,pseudo,"Votre pseudo",182,18,474)
	champ_pseudo.max_length = 24
	champ_pseudo.text_changed.connect(_memoriser)
	champ_pseudo.text_submitted.connect(func(_s): ligne.grab_focus())
	var positions := [14,282,394,489]
	var largeurs := [266,106,91,144]
	var titres := ["SERVEUR","MODE","JOUEURS","ÉTAT"]
	for i in titres.size():
		_texte(panneau,titres[i],18+positions[i],78,largeurs[i],32,16,CITRON,true)
	ligne = _bouton(panneau,"",18,119,646,56,_choisir.bind(serveur))
	ligne.focus_entered.connect(func(): selection = serveur)
	colonnes.clear()
	for i in titres.size():
		colonnes.append(_texte(ligne,"",positions[i],0,largeurs[i],56,22 if i == 0 else 20,Color.WHITE,i == 0))
	ligne.focus_entered.connect(_couleur_ligne.bind(SOMBRE))
	ligne.focus_exited.connect(_couleur_ligne.bind(Color.WHITE))
	_ligne_statut()
	var manuel := {"nom":"Adresse manuelle…","manuel":true}
	_ligne_option(panneau,manuel,184)
	if "--demo-menus" in OS.get_cmdline_user_args():
		_ligne_option(panneau,{"nom":"Salon de démonstration   🔒","mot_de_passe":true},248)
	message = _texte(panneau,avis,24,333,637,54,21,CREME)
	_panneau(page,0,580,1152,68,SOMBRE)
	_bouton(page,"Ⓑ   Retour",28,592,170,44,accueil)
	_bouton(page,"Ⓨ   Actualiser",212,592,220,44,actualiser)
	_bouton(page,"Ⓧ   Créer un serveur",448,592,325,44,creation)
	_bouton(page,"Ⓐ   Rejoindre",797,592,320,44,func(): _choisir(selection))
	ligne.grab_focus()
	actualiser()
	horloge.start(5)

func _memoriser(valeur: String) -> void:
	pseudo = valeur
	prefs.set_value("profil","pseudo",pseudo)
	prefs.save("user://pilote.cfg")

func _ligne_option(parent: Control, entree: Dictionary, y: int) -> void:
	var n := _bouton(parent,entree.nom,18,y,646,52,_choisir.bind(entree))
	n.alignment = HORIZONTAL_ALIGNMENT_LEFT
	n.focus_entered.connect(func(): selection = entree)

func _ligne_statut() -> void:
	var valeurs := [serveur.nom,serveur.get("mode","Bataille"),serveur.get("places","—"),etat]
	for i in colonnes.size():
		colonnes[i].text = valeurs[i]

func _couleur_ligne(couleur: Color) -> void:
	for colonne in colonnes:
		colonne.add_theme_color_override("font_color",couleur)

func actualiser() -> void:
	if ecran != "liste" or requete.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	if requete.request(serveur.statut + "?t=" + str(Time.get_unix_time_from_system())) != OK:
		_statut_recu(-1,0,[],PackedByteArray())

func _statut_recu(resultat: int, code: int, _entetes: PackedStringArray, corps: PackedByteArray) -> void:
	etat = "Hors ligne"
	serveur.places = "—"
	if resultat == HTTPRequest.RESULT_SUCCESS and code == 200:
		var donnees = JSON.parse_string(corps.get_string_from_utf8())
		if donnees is Dictionary and donnees.has_all(["joueurs","max","etat","horodatage"]) and absf(Time.get_unix_time_from_system()-donnees.horodatage)<30:
			serveur.places = "%d / %d" % [donnees.joueurs,donnees.max]
			etat = "En attente" if donnees.etat == "attente" else "En partie"
	if ecran == "liste":
		_ligne_statut()

func creation(revenir_arene := false) -> void:
	_ouvrir("creation")
	var p := _entete("Créer un serveur")
	_texte(p,"Nom du serveur",22,6,258,41,23,CREME,true)
	var nom := _champ(p,nom_serveur,"Chez Knacki",278,6,380)
	nom.text_changed.connect(func(valeur): nom_serveur = valeur)
	_texte(p,"Mot de passe",22,74,253,42,23,CREME,true)
	var secret := _champ(p,mot_de_passe,"facultatif",278,74,380,true)
	secret.text_changed.connect(func(valeur): mot_de_passe = valeur)
	_texte(p,"Mode de jeu",22,123,246,42,23,CREME,true)
	_texte(p,"Bataille",290,123,350,42,25,CITRON,true)
	_texte(p,"🔒 Course       🔒 Embrouilles",290,164,373,38,17)
	_texte(p,"Arène",22,207,250,42,23,CREME,true)
	var arene := _bouton(p,ARENE + "   ›",278,207,380,42,choix_arene,24)
	_texte(p,"Joueurs max",22,265,231,46,23,CREME,true)
	_bouton(p,"‹",279,265,72,48,_places.bind(-1),32)
	boutons_places = _texte(p,"",380,265,114,48,28,CITRON,true)
	_bouton(p,"›",507,265,72,48,_places.bind(1),32)
	aide_places = _texte(p,"",24,331,620,48,23)
	_places(0)
	_panneau(page,0,580,1152,68,SOMBRE)
	_bouton(page,"Ⓑ   Retour",35,592,186,44,liste)
	_bouton(page,"Créer   ·   Bientôt",810,592,300,44,Callable())
	(arene if revenir_arene else nom).grab_focus()

func choix_arene() -> void:
	_ouvrir("arenes")

	var logo := _texte(page, "GooGooKart", 36, 24, 292, 70, 43, CREME, true)
	logo.rotation = -0.035
	logo.add_theme_constant_override("outline_size", 10)
	logo.add_theme_color_override("font_outline_color", SOMBRE)
	_bandeau(page, "Choisir une arène", 330, 25, 790, 72)

	var bas := _panneau(page, 0, 580, 1152, 68, SOMBRE)
	var aide := _texte(bas, "", 224, 10, 618, 48, 23, CREME, true)
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bouton(bas, "Ⓑ   Retour", 28, 12, 170, 44, creation.bind(true))

	var bouton_initial: Button
	for i in ARENES.size():
		var carte: Array = ARENES[i]
		var disponible: bool = carte[2]
		var colonne := i % 3
		@warning_ignore("integer_division")
		var rangee := i / 3
		var bouton := _bouton(page, "", 25 + colonne * 372, 112 + rangee * 226,
			358, 210, _valider_arene.bind(disponible))
		_animer_carte(bouton, disponible)
		var image := TextureRect.new()
		image.texture = load(carte[1])
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_placer(image, bouton, 13, 12, 332, 146)
		var nom := _texte(bouton, carte[0], 8, 160, 342, 42, 28, CREME, true)
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if not disponible:
			var badge := _panneau(bouton, 243, 15, 100, 25, SOMBRE)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var mention := _texte(badge, "À venir", 0, 0, 100, 25, 16, CREME, true)
			mention.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bouton.focus_entered.connect(func():
			nom.add_theme_color_override("font_color", SOMBRE)
			aide.text = "✚   Parcourir       Ⓐ   Choisir" if disponible else "Cette arène est à venir.")
		bouton.focus_exited.connect(func(): nom.add_theme_color_override("font_color", CREME))
		if i == 0:
			bouton_initial = bouton
	bouton_initial.grab_focus()

func _valider_arene(disponible: bool) -> void:
	if disponible:
		creation(true)

func choix_pilote(adresse := "") -> void:
	adresse_en_attente = adresse
	_ouvrir("pilotes")
	_bandeau(page, "Choisir un pilote", 365, 40, 738, 82)
	var panneau := _panneau(page, 396, 137, 682, 402, SOMBRE)
	var presentation := _panneau(page, 23, 24, 349, 535, SOMBRE)
	var grand := TextureRect.new()
	grand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grand.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_placer(grand, presentation, 12, 12, 325, 231)
	var ruban := _panneau(presentation, 9, 245, 331, 42, SOMBRE)
	ruban.add_theme_stylebox_override("panel", _style(Color("#006758"), 12))
	var nom := _texte(ruban, "", 8, 0, 315, 42, 24, CITRON, true)
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var description := _texte(presentation, "", 16, 290, 317, 68, 18)
	description.add_theme_font_override("font", load("res://ui/polices/LiberationSans-Regular.ttf"))
	description.add_theme_constant_override("line_spacing", 1)
	description.add_theme_constant_override("paragraph_spacing", 0)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var recharge := _texte(presentation, "", 16, 364, 317, 22, 16, CITRON, true)
	var pouvoir := _texte(presentation, "", 16, 385, 317, 32, 23, CREME, true)
	var effet := _texte(presentation, "", 16, 421, 317, 106, 17)
	effet.add_theme_font_override("font", description.get_theme_font("font"))
	effet.add_theme_constant_override("line_spacing", 1)
	effet.add_theme_constant_override("paragraph_spacing", 0)
	effet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bouton_initial: Button
	for i in PILOTES.FICHES.size():
		var fiche: Dictionary = PILOTES.FICHES[i]
		var x := 18 + (i % 4) * 164
		@warning_ignore("integer_division")
		var y := 18 + (i / 4) * 184
		var bouton := _bouton(panneau, "", x, y, 154, 174, _valider_pilote.bind(i))
		var portrait := TextureRect.new()
		portrait.texture = load(PILOTES.portrait(i))
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_placer(portrait, bouton, 9, 9, 136, 119)
		_animer_carte(bouton)
		var etiquette := _texte(bouton, "", 4, 129, 146, 42, 14 if i == 4 else 16, CREME, true)
		etiquette.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		etiquette.text = "Margeniol-\nGardenwarfer II" if i == 4 else fiche.nom
		etiquette.add_theme_constant_override("line_spacing", -10 if i == 4 else 0)
		etiquette.add_theme_constant_override("paragraph_spacing", 0)
		etiquette.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bouton.focus_entered.connect(func():
			grand.texture = portrait.texture
			nom.add_theme_font_size_override("font_size", 20 if i == 4 else 24)
			nom.text = fiche.nom
			description.text = fiche.description
			pouvoir.text = fiche.pouvoir if fiche.pouvoir else "Bientôt"
			effet.text = fiche.effet
			recharge.text = "GOOGOO TIME   ·   Recharge %d s" % fiche.recharge if fiche.pouvoir else "GOOGOO TIME"
			etiquette.add_theme_color_override("font_color", SOMBRE))
		bouton.focus_exited.connect(func(): etiquette.add_theme_color_override("font_color", CREME))
		if i == pilote:
			bouton_initial = bouton
	_panneau(page, 0, 580, 1152, 68, SOMBRE)
	_bouton(page, "Ⓑ   Retour", 28, 592, 170, 44, _retour_pilotes)
	_texte(page, "✚   Parcourir       Ⓐ   Choisir", 765, 592, 360, 44, 22, CREME, true)
	bouton_initial.grab_focus()

func _valider_pilote(indice: int) -> void:
	pilote = indice
	prefs.set_value("profil", "pilote", pilote)
	prefs.save("user://pilote.cfg")
	var adresse := adresse_en_attente
	if adresse.is_empty():
		accueil()
	else:
		if pseudo.strip_edges().is_empty():
			liste("Saisissez un pseudo.")
			return
		rejoindre.emit(adresse, pseudo)

func _retour_pilotes() -> void:
	if adresse_en_attente.is_empty():
		accueil()
	else:
		liste()

func _places(delta: int) -> void:
	places = clampi(places+delta,2,8)
	boutons_places.text = "%d / 8" % places
	aide_places.text = "●  ".repeat(places) + "○  ".repeat(8-places) + "    2 à 8 places"

func _choisir(entree: Dictionary) -> void:
	if occupe:
		return
	if entree.get("manuel",false):
		_dialogue("Adresse manuelle","127.0.0.1",false,choix_pilote)
	elif entree.get("mot_de_passe",false):
		_dialogue("Mot de passe","Mot de passe",true,func(_secret): message.text = "Salon de démonstration.")
	else:
		choix_pilote(entree.adresse)

func _dialogue(titre: String, indice: String, secret: bool, action: Callable) -> void:
	dernier_focus = get_viewport().gui_get_focus_owner()
	page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	modal = _panneau(cadre,0,0,1152,648,Color("#10332fbf"))
	var p := _panneau(modal,299,169,554,300,SOMBRE)
	_texte(p,selection.nom,27,17,505,34,19,CITRON,true)
	_bandeau(p, titre, 16, 53, 518, 70)
	var champ := _champ(p,"",indice,27,137,499,secret)
	var valider := func():
		var valeur := champ.text
		if valeur.is_empty():
			if secret:
				champ.grab_focus()
				return
			valeur = indice
		_fermer_modal()
		action.call(valeur)
	champ.text_submitted.connect(func(_s): valider.call())
	_bouton(p,"Ⓑ   Annuler",27,218,222,52,_fermer_modal)
	_bouton(p,"Ⓐ   Valider",272,218,254,52,valider)
	champ.grab_focus()

func _fermer_modal() -> void:
	modal.hide()
	modal.queue_free()
	modal = null
	page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	dernier_focus.grab_focus()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if occupe:
		get_viewport().set_input_as_handled()
		return
	var pad := event as InputEventJoypadButton
	var touche := event as InputEventKey
	if not event.is_pressed() or event.is_echo():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if pad and pad.button_index == JOY_BUTTON_A and focus is Button:
		get_viewport().set_input_as_handled()
		if not focus.disabled:
			focus.pressed.emit()
		return
	if pad and focus:
		var directions := {JOY_BUTTON_DPAD_DOWN:SIDE_BOTTOM, JOY_BUTTON_DPAD_UP:SIDE_TOP,
			JOY_BUTTON_DPAD_LEFT:SIDE_LEFT, JOY_BUTTON_DPAD_RIGHT:SIDE_RIGHT}
		if directions.has(pad.button_index):
			var suivant := focus.find_valid_focus_neighbor(directions[pad.button_index])
			if suivant:
				suivant.grab_focus()
			get_viewport().set_input_as_handled()
			return
	if (pad and pad.button_index == JOY_BUTTON_B) or (touche and touche.keycode == KEY_ESCAPE):
		if modal:
			_fermer_modal()
		elif ecran == "pilotes":
			_retour_pilotes()
		elif ecran == "arenes":
			creation(true)
		elif ecran == "creation":
			liste()
		elif ecran == "liste":
			accueil()
		else:
			return
	elif ecran == "liste" and not modal and pad and pad.button_index == JOY_BUTTON_X:
		creation()
	elif ecran == "liste" and not modal and pad and pad.button_index == JOY_BUTTON_Y:
		actualiser()
	else:
		return
	get_viewport().set_input_as_handled()
