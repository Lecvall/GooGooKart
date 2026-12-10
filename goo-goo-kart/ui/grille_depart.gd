extends Control

signal rejoindre(adresse: String, pseudo: String)
const VITRINE = preload("res://ui/vitrine/vitrine.gd")
const TITRE = preload("res://ui/polices/titre.tres")
const TEXTE = preload("res://ui/polices/texte.tres")
const CITRON := Color("#d6ff4b")
const VERT := Color("#007a68")
const SOMBRE := Color("#173934")
const CREME := Color("#fff4d7")
var cadre := Control.new()
var vitrine: SubViewportContainer
var page := Control.new()
var ecran := ""
var pseudo := "Pilote"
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
var boutons_places: Label
var aide_places: Label
var prefs := ConfigFile.new()

func _ready() -> void:
	serveur = JSON.parse_string(FileAccess.get_file_as_string("res://reseau/serveurs.json"))[0]
	if prefs.load("user://pilote.cfg") == OK:
		pseudo = prefs.get_value("profil", "pseudo", pseudo)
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

func _style(couleur: Color, rayon := 8) -> StyleBoxFlat:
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
	n.add_theme_stylebox_override("panel", _style(couleur,16))
	_placer(n,parent,x,y,l,h)
	return n

func _texte(parent: Control, valeur: String, x: int, y: int, l: int, h: int, taille := 22, couleur := Color.WHITE, gras := false) -> Label:
	var n := Label.new()
	n.text = valeur
	n.add_theme_font_override("font", TITRE if gras else TEXTE)
	n.add_theme_font_size_override("font_size",taille)
	n.add_theme_color_override("font_color",couleur)
	_placer(n,parent,x,y,l,h)
	return n

func _bouton(parent: Control, valeur: String, x: int, y: int, l: int, h: int, action: Callable, taille := 22) -> Button:
	var n := Button.new()
	n.text = valeur
	n.add_theme_font_override("font",TITRE)
	n.add_theme_font_size_override("font_size",taille)
	n.add_theme_stylebox_override("normal",_style(VERT))
	n.add_theme_stylebox_override("hover",_style(VERT.lightened(0.13)))
	n.add_theme_stylebox_override("focus",_focus())
	n.add_theme_stylebox_override("disabled",_style(Color("#475c55")))
	n.add_theme_color_override("font_disabled_color",Color("#cfdbce"))
	n.add_theme_color_override("font_focus_color",SOMBRE)
	n.focus_entered.connect(func(): n.add_theme_stylebox_override("normal",_style(CITRON)); n.add_theme_stylebox_override("hover",_style(CITRON)))
	n.focus_exited.connect(func(): n.add_theme_stylebox_override("normal",_style(VERT)); n.add_theme_stylebox_override("hover",_style(VERT.lightened(0.13))))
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
	n.add_theme_font_override("font",TEXTE)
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
		vitrine = VITRINE.new()
		add_child(vitrine)
		move_child(vitrine,0)
		vitrine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vitrine.accueil(nom == "accueil")
	page.modulate.a = 0.6
	create_tween().tween_property(page,"modulate:a",1.0,0.12)

func accueil() -> void:
	_ouvrir("accueil")
	var logo := _texte(page,"GooGoo",78,37,500,130,109,CREME,true)
	var kart := _texte(page,"Kart",178,131,330,112,106,CITRON,true)
	for mot in [logo,kart]:
		mot.rotation = -0.065
		mot.add_theme_constant_override("outline_size",14)
		mot.add_theme_color_override("font_outline_color",SOMBRE)
	_bouton(page,"Solo             🔒 Bientôt",85,350,386,64,Callable(),31)
	_bouton(page,"Multijoueur         »",85,428,386,74,liste,37).grab_focus()
	_panneau(page,0,585,1152,63,SOMBRE)
	_texte(page,"✚   Choisir        Ⓐ   Valider",61,596,710,38,21,CREME,true)
	if not OS.has_feature("web"):
		_bouton(page,"Quitter",979,598,126,37,get_tree().quit)

func _entete(titre: String) -> Panel:
	var bande := _panneau(page,396,44,682,74,VERT)
	_texte(bande,titre,21,0,645,74,48,CREME,true)
	_texte(page,"Arène d’essai",65,474,300,65,35,SOMBRE,true)
	return _panneau(page,396,137,682,402,SOMBRE)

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

func creation() -> void:
	_ouvrir("creation")
	var p := _entete("Créer un serveur")
	_texte(p,"Nom du serveur",22,13,258,41,23,CREME,true)
	var nom := _champ(p,"","Chez Knacki",278,14,380)
	_texte(p,"Mot de passe",22,66,253,42,23,CREME,true)
	_champ(p,"","facultatif",278,66,380,true)
	_texte(p,"Mode de jeu",22,123,246,42,23,CREME,true)
	_texte(p,"Bataille",290,123,350,42,25,CITRON,true)
	_texte(p,"🔒 Course       🔒 Embrouilles",290,164,373,38,18)
	_texte(p,"Arène",22,207,250,42,23,CREME,true)
	_texte(p,"Arène d’essai",290,207,349,42,24)
	_texte(p,"Joueurs max",22,265,231,46,23,CREME,true)
	_bouton(p,"‹",279,265,72,48,_places.bind(-1),32)
	boutons_places = _texte(p,"",380,265,114,48,28,CITRON,true)
	_bouton(p,"›",507,265,72,48,_places.bind(1),32)
	aide_places = _texte(p,"",24,331,620,48,23)
	_places(0)
	_panneau(page,0,580,1152,68,SOMBRE)
	_bouton(page,"Ⓑ   Retour",35,592,186,44,liste)
	_bouton(page,"Créer   ·   Bientôt",810,592,300,44,Callable())
	nom.grab_focus()

func _places(delta: int) -> void:
	places = clampi(places+delta,2,8)
	boutons_places.text = "%d / 8" % places
	aide_places.text = "●  ".repeat(places) + "○  ".repeat(8-places) + "    2 à 8 places"

func _choisir(entree: Dictionary) -> void:
	if occupe:
		return
	if entree.get("manuel",false):
		_dialogue("Adresse manuelle","127.0.0.1",false,func(adresse): rejoindre.emit(adresse,pseudo))
	elif entree.get("mot_de_passe",false):
		_dialogue("Mot de passe","Mot de passe",true,func(_secret): message.text = "Salon de démonstration.")
	else:
		rejoindre.emit(entree.adresse,pseudo)

func _dialogue(titre: String, indice: String, secret: bool, action: Callable) -> void:
	dernier_focus = get_viewport().gui_get_focus_owner()
	page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	modal = _panneau(cadre,0,0,1152,648,Color("#10332fbf"))
	var p := _panneau(modal,299,169,554,300,SOMBRE)
	_texte(p,selection.nom,27,17,505,34,19,CITRON,true)
	_texte(p,titre,26,54,500,70,42,CREME,true)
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

func retirer_vitrine() -> void:
	ecran = ""
	horloge.stop()
	if vitrine:
		vitrine.queue_free()
		vitrine = null
