extends Control

signal rejoindre(adresse: String, pseudo: String)
signal jouer_solo(arene: String, indice: int, nom: String)
signal jouer_course_solo(piste: String, indice: int, nom: String)
## Revoir la course des bots de référence sur cette piste (1000 cc).
signal revue(piste: String, medaille: String)
## Record humain à revoir : la réponse de /api/trace, trace décodée.
signal revue_record(course: Dictionary)
const TACTILE := preload("res://ui/hud/commandes_tactiles.gd")
var tactile := TACTILE.disponible()
var choix_solo := false
var pilote_apercu := 0
var confirmer_pilote: Button
const PILOTES := preload("res://karts/pilotes.gd")
const ARENES := preload("res://arenes/catalogue.gd")
const CARTES := preload("res://core/cartes_web.gd")
const COMBAT := preload("res://partie/combat.gd")
const Cylindree := preload("res://modes/course/cylindree.gd")
const REFERENCE_OR := preload("res://ui/reference_bot_or.gd")
var cylindree := Cylindree.DEFAUT:
	set(valeur):
		cylindree = Cylindree.normaliser(valeur)
const NIVEAUX := ["facile", "normal", "difficile"]
const PISTES := {
	"voie_lardon": "La Voie Lardon",
	"blocus_2": "Le Blocus 2",
	"googoo": "Circuit GooGoo",
	"hmigo": "Maison de Hmigo",
	"alpinus": "Club Alpinus",
	"aleatoire": "Le Grand Tirage",
}
var arene_id: String = ARENES.DEFAUT
var piste_id := "voie_lardon"
var mode := "Bataille"
var fantomes := false # Course classique ; quatre fantômes toujours présents en Speedrun.
var kart_or := false
var livree_kart := "standard"
var bouton_fantomes: Button
var speedrun := false
var rattrapage := true
var bots_par_mode := {"Bataille": 0, "Course": 1, "Speedrun": 0}
var niveau := 1
var pilotes_uniques := false
## Objets que les cubes pourront donner dans le salon créé.
var objets: Array[String] = []
var police_titre := load("res://ui/polices/titre.tres")
var police_texte := load("res://ui/polices/texte.tres")
const CITRON := Color("#d6ff4b")
const VERT := Color("#007a68")
const SOMBRE := Color("#173934")
const CREME := Color("#fff4d7")
## Place des écrans dans la navigation : on avance vers la droite, on revient vers la gauche.
const PROFONDEUR := {"accueil": 0, "classements": 1, "liste": 1, "options": 1, "creation": 2, "pilotes": 2, "arenes": 3, "regles": 3}
const HAUT_BARRE := 580.0
var cadre := Control.new()
var vitrine: SubViewportContainer
var page := Control.new()
var glissade: Tween
var navigation := preload("res://ui/navigation_menu.gd").new()
## Garde en mémoire les images des écrans suivants, le temps du menu.
var images: Array[Texture2D] = []
var ecran := ""
var pseudo := "Pilote"
var pilote := 0
var adresse_en_attente := ""
var serveur: Dictionary
var selection: Dictionary
var url_annuaire := "https://googookart.davidtom.ovh/api/salons"
var requete := HTTPRequest.new()
var horloge := Timer.new()
var lignes: VBoxContainer
var apercu: TextureRect
var nom_carte: Label
var liste_connue: Array = []
var secret_connexion := ""
var message: Label
var champ_pseudo: LineEdit
var modal: Control
var dernier_focus: Control
var occupe := false
var places := 6
var nom_serveur := ""
var mot_de_passe := ""
var boutons_places: Label
var bouton_niveau: Button
var bouton_uniques: Button
var aide_regles: Label
var aide_places: Label
var prefs := ConfigFile.new()
var dernier_geste := 0
const ACTIONS := {"accelerer": "Accélérer", "freiner": "Freiner", "gauche": "Gauche", "droite": "Droite",
	"deraper": "Déraper", "objet": "Objet", "viser_arriere": "Viser derrière (maintenir)", "googoo_time": "GooGoo Time", "venerarbre": "Vénérarbre", "retour": "Replacer le kart",
	"vue_arriere": "Vue arrière (maintenir)", "klaxon": "Klaxon", "tableau_scores": "Scores"}
var boutons_actions := {}
## Cartes de l'écran « Choisir un pilote » et leur badge « Pris ».
var badges_pris: Array[Panel] = []
## Action dont on attend la nouvelle touche ; vide le reste du temps.
var capture := ""
## Un téléchargement de course à revoir est en cours.
var chargement_revue := false
var compte: Node
var avis_compte := ""
var depart_apres_compte := Callable()

func _ready() -> void:
	objets.assign(COMBAT.IDS)
	theme = load("res://ui/theme/grille_depart.tres")
	serveur = JSON.parse_string(FileAccess.get_file_as_string("res://reseau/serveurs.json"))[0]
	if prefs.load("user://pilote.cfg") == OK:
		pseudo = prefs.get_value("profil", "pseudo", pseudo)
		var enregistre := int(prefs.get_value("profil", "pilote", pilote))
		if PILOTES.valide(enregistre):
			pilote = enregistre
	compte = get_node("/root/Compte")
	if compte.connecte():
		pseudo = compte.pseudo
	compte.change.connect(_compte_change)
	compte.expire.connect(_compte_expire)
	compte.restauration_finie.connect(_restauration_finie)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	vitrine = load("res://ui/refonte/depart/accueil_vitrine.gd").new()
	add_child(vitrine)
	vitrine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	var voile := ColorRect.new()
	voile.color = SOMBRE
	add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	accueil()
	await vitrine.prete
	voile.mouse_filter = MOUSE_FILTER_IGNORE
	var lever := voile.create_tween()
	lever.tween_property(voile, "modulate:a", 0.0, 0.25)
	lever.tween_callback(voile.queue_free)
	_precharger()

## Une image par tour : les charger toutes à l’ouverture d’un écran figerait la route.
## On attend aussi la fin des animations d’arrivée.
func _precharger() -> void:
	await get_tree().create_timer(1.5).timeout
	preload("res://core/banc.gd").marquer("precharge_debut")
	for i in PILOTES.FICHES.size():
		images.append(load("res://ui/refonte/selections/portraits/%s.png" % PILOTES.id(i)))
		await get_tree().process_frame
	for id in ARENES.ARENES.keys() + PISTES.keys():
		images.append(_vignette(id))
		await get_tree().process_frame
	preload("res://core/banc.gd").marquer("precharge_fin")

func zone_menu() -> Rect2:
	return TACTILE.zone_sure(size) if tactile else Rect2(Vector2.ZERO, size)

func _adapter() -> void:
	var rect := zone_menu()
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	var facteur := minf(rect.size.x/1152.0, rect.size.y/648.0)
	cadre.size = Vector2(1152, 648)
	if tactile and ecran in ["accueil", "liste", "creation", "regles"] and rect.size.x / maxf(rect.size.y, 1) > 1152.0 / 648.0:
		facteur = rect.size.x / 1152.0
		cadre.size.y = rect.size.y / facteur
	elif ecran in ["accueil", "liste", "creation", "regles", "classements", "options"]:
		# Une fenêtre plus haute que la maquette garde la barre collée en bas.
		cadre.size.y = maxf(648, rect.size.y / facteur)
	cadre.scale = Vector2.ONE * facteur
	cadre.position = rect.position + (rect.size - cadre.size * facteur) / 2
	page.size = cadre.size
	if ecran in ["classements", "options"] and page.get_child_count():
		page.get_child(0).size.y = cadre.size.y
	preload("res://ui/refonte/depart/ecrans.gd").adapter(self)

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
	n.text = "" if tactile and valeur.begins_with("✚") else valeur
	n.add_theme_font_override("font", police_titre if gras else police_texte)
	n.add_theme_font_size_override("font_size",taille)
	n.add_theme_color_override("font_color",couleur)
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_placer(n,parent,x,y,l,h)
	return n

## Réduit la police jusqu’à ce que le texte tienne sur la largeur donnée.
func _ajuster(n: Label, largeur: float) -> void:
	var police := n.get_theme_font("font")
	var taille := n.get_theme_font_size("font_size")
	while taille > 12 and police.get_string_size(n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > largeur:
		taille -= 1
	n.add_theme_font_size_override("font_size", taille)

func _bouton(parent: Control, valeur: String, x: int, y: int, l: int, h: int, action: Callable, taille := 22) -> Button:
	var n := Button.new()
	n.text = valeur.substr(1).strip_edges() if tactile and valeur.left(1) in ["Ⓐ", "Ⓑ", "Ⓧ", "Ⓨ"] else valeur
	n.add_theme_font_override("font",police_titre)
	n.add_theme_font_size_override("font_size",taille)
	n.add_theme_color_override("font_disabled_color",Color("#cfdbce"))
	n.focus_entered.connect(func():
		var type := n.theme_type_variation if n.theme_type_variation != &"" else &"Button"
		n.add_theme_stylebox_override("normal", theme.get_stylebox("pressed", type))
		if n.toggle_mode:
			# Un mode déjà sélectionné utilise lui aussi le fond citron.
			var cadre_focus := _focus()
			cadre_focus.border_color = CREME
			n.add_theme_stylebox_override("focus", cadre_focus))
	n.focus_exited.connect(func(): n.remove_theme_stylebox_override("normal"))
	n.focus_entered.connect(_son_survol)
	n.mouse_entered.connect(_son_survol)
	if action.is_valid():
		n.pressed.connect(_son_bouton.bind("menu_retour" if valeur.begins_with("Ⓑ") else "menu_valider"))
		n.pressed.connect(action)
	else:
		n.disabled = true
		n.focus_mode = Control.FOCUS_NONE
	if tactile and h == 44 and (y == 592 or (y == 12 and parent.position.y == HAUT_BARRE)):
		y -= 9
		h += 18
	_placer(n,parent,x,y,l,h)
	# Une liste défilante couperait les bords agrandis de ses lignes.
	if parent is not Container:
		_grossir(n)
	return n

func _grossir(bouton: Button) -> void:
	bouton.pivot_offset = bouton.size / 2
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

## Seul un geste du joueur fait du bruit : une page qui s’ouvre donne aussi le focus.
func _son_survol() -> void:
	if Time.get_ticks_msec() - dernier_geste < 100:
		Sons.jouer("menu_survol", -6.0)

func _son_bouton(nom: String) -> void:
	dernier_geste = 0
	Sons.jouer(nom)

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
	var premier := ecran.is_empty()
	var sens: int = signi(PROFONDEUR[nom] - PROFONDEUR.get(ecran, -1))
	if not premier:
		_sortir(page, sens)
		page = Control.new()
		cadre.add_child(page)
	ecran = nom
	_adapter()
	preload("res://ui/refonte/depart/fond.gd").installer(self, nom == "accueil")
	capture = ""
	horloge.stop()
	vitrine.montrer(nom == "accueil", nom not in ["pilotes", "arenes"])
	# L’écran ajoute encore ses éléments : les faire glisser une fois tous en place.
	_entrer.call_deferred(page, sens, premier)

## Les éléments arrivent du bord l’un après l’autre. La barre du bas reste en place entre deux écrans.
func _entrer(nouvelle: Control, sens: int, premier: bool) -> void:
	if not vitrine.chaude:
		await vitrine.prete
	if nouvelle != page:
		return
	if glissade:
		glissade.kill()
	# Une carte qui passe sous la souris immobile prendrait le focus.
	page.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	glissade = page.create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	var retard := 0.06
	for element: Control in page.get_children():
		var barre := element.position.y >= HAUT_BARRE
		if barre and not premier:
			continue
		var arrivee := element.position
		element.set_meta(&"x_menu", arrivee.x)
		element.position += Vector2(0, 80) if barre else Vector2(sens * size.x / cadre.scale.x, 0)
		glissade.tween_property(element, "position", arrivee, 0.45).set_delay(retard)
		if not barre:
			retard = minf(retard + 0.03, 0.24)
	glissade.chain().tween_callback(func(): page.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED)

func _sortir(ancienne: Control, sens: int) -> void:
	ancienne.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	ancienne.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	for element: Control in ancienne.get_children():
		if element.position.y >= HAUT_BARRE:
			element.hide()
	var depart := ancienne.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	depart.tween_property(ancienne, "position:x", -sens * size.x / cadre.scale.x, 0.28)
	depart.tween_callback(ancienne.queue_free)

func accueil() -> void:
	var retour := ecran
	choix_solo = false
	_ouvrir("accueil")
	preload("res://ui/refonte/depart/ecrans.gd").accueil(self, retour)

func _bandeau(parent: Control, titre: String, x: int, y: int, largeur: int, hauteur: int) -> void:
	var bande := _panneau(parent, x, y, largeur, hauteur, VERT)
	bande.theme_type_variation = &"Bandeau"
	# Le texte évite le damier (gauche), la virgule citron (droite) et l’ombre du bas.
	var texte := _texte(bande, titre, 103, 0, largeur - 241, hauteur - 10, 42, CREME, true)
	_ajuster(texte, largeur - 241)
	texte.add_theme_constant_override("outline_size", 4)
	texte.add_theme_color_override("font_outline_color", SOMBRE)

func _animer_carte(bouton: Button, disponible := true) -> void:
	bouton.theme_type_variation = &"Carte" if disponible else &"CarteBloquee"
	bouton.mouse_entered.connect(bouton.grab_focus)

func _entete(titre: String) -> Panel:
	_bandeau(page, titre, 365, 40, 738, 82)
	if ecran in ["liste", "creation", "regles", "classements"]:
		var cadre_image := _panneau(page, 35, 19, 317, 190, SOMBRE)
		apercu = TextureRect.new()
		apercu.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		apercu.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		apercu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_placer(apercu, cadre_image, 12, 12, 293, 165)
		var fond := _panneau(page, 35, 479, 317, 72, SOMBRE)
		nom_carte = _texte(fond, "", 0, 0, 317, 66, 35, CREME, true)
		nom_carte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if ecran == "regles":
			_afficher_carte(piste_id if mode == "Course" else arene_id)
	return _panneau(page,396,137,682,402,SOMBRE)

func _vignette(id: String) -> Texture2D:
	return load("res://ui/vitrine/arenes/%s.webp" % id)

func _afficher_carte(id: String) -> void:
	# Les identifiants des salons viennent du réseau. Seul le catalogue fournit les chemins.
	var connue := id in PISTES or id in ARENES.ARENES
	apercu.get_parent().visible = connue
	nom_carte.get_parent().visible = connue
	if connue:
		apercu.texture = _vignette(id)
		nom_carte.text = PISTES.get(id, ARENES.nom(id))
		nom_carte.add_theme_font_size_override("font_size", 27 if ecran == "creation" else 31)
		_ajuster(nom_carte, nom_carte.size.x)

func _apercu_salon() -> void:
	var id := str(selection.get("piste_id", selection.get("arene_id", "")))
	if id.is_empty():
		var lieu: String = selection.get("arene", ARENES.nom(ARENES.DEFAUT))
		for cle: String in ARENES.ARENES.keys() + PISTES.keys():
			if lieu == PISTES.get(cle, ARENES.nom(cle)):
				id = cle
				break
	_afficher_carte(id)

func liste(avis := "") -> void:
	var retour := ecran
	var precedente := selection
	_ouvrir("liste")
	selection = serveur
	preload("res://ui/refonte/depart/ecrans.gd").liste(self, avis, retour, precedente)
	actualiser()
	horloge.start(5)

const ONGLETS_OPTIONS := {"general": "Général", "graphismes": "Graphismes"}
var onglet_options := "general"
var contenu_options: Control
var boutons_onglets := {}

## Deux onglets : Général (sons, commandes) et Graphismes (réglages des machines modestes).
func options(onglet := "general") -> void:
	_ouvrir("options")
	var vue_options := preload("res://ui/refonte/personnel/options.gd").new()
	page.add_child(vue_options)
	contenu_options = vue_options
	vue_options.installer(self, onglet)
	_adapter()

func _onglet(nom: String) -> void:
	if is_instance_valid(contenu_options) and contenu_options.has_method("afficher"):
		contenu_options.afficher(nom)

func _options_general() -> void:
	var vue := ScrollContainer.new()
	_placer(vue, contenu_options, 0, 0, 654, 326)
	vue.follow_focus = true
	var p := Control.new()
	p.custom_minimum_size = Vector2(640, 12 + 50 * (ACTIONS.size() + Commandes.VOLUMES.size() + 2))
	vue.add_child(p)
	var y := 6
	for bus in Commandes.VOLUMES:
		var index := AudioServer.get_bus_index(bus)
		_reglage(p, Commandes.VOLUMES[bus], y, func(pas: int):
			var dixiemes := clampi(roundi(AudioServer.get_bus_volume_linear(index) * 10) + pas, 0, 10)
			AudioServer.set_bus_volume_linear(index, dixiemes / 10.0)
			if pas != 0:
				Commandes.sauver_reglages()
			return "%d %%" % (dixiemes * 10))
		y += 50
	_reglage(p, "Voix enregistrées", y, Commandes.changer_voix_enregistrees)
	y += 50
	boutons_actions.clear()
	if tactile:
		p.custom_minimum_size.y = y + 134
		_reglage(p, "Aide à la visée", y, Commandes.changer_aide_visee)
		y += 50
		_texte(p, "Commandes tactiles en piste", 12, y + 16, 612, 50, 23, CITRON, true)
	else:
		for action: String in ACTIONS:
			_texte(p, ACTIONS[action], 12, y, 250, 42, 23, CREME, true)
			boutons_actions[action] = _bouton(p, "", 268, y, 352, 42, _capturer.bind(action), 20)
			y += 50
			if action == "venerarbre":
				_reglage(p, "Aide à la visée", y, Commandes.changer_aide_visee)
				y += 50
	_afficher_touches()

## Réglages pour les machines modestes ; le détail suit la qualité et les particules choisies.
func _options_graphismes() -> void:
	var p := contenu_options
	var detail_qualite := _texte(p, "", 12, 206, 620, 54, 19, CREME)
	var detail_particules := _texte(p, "", 12, 264, 620, 54, 19, CREME)
	for detail in [detail_qualite, detail_particules]:
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var detailler := func():
		detail_qualite.text = "Qualité : " + Commandes.DETAILS_QUALITES[Commandes.qualite + 1]
		detail_particules.text = "Particules : " + Commandes.DETAILS_PARTICULES[Commandes.particules]
	var avec_detail := func(changer: Callable) -> Callable:
		return func(pas: int):
			var texte: String = changer.call(pas)
			detailler.call()
			return texte
	_reglage(p, "Qualité", 4, avec_detail.call(Commandes.changer_qualite))
	_reglage(p, "Particules", 54, avec_detail.call(Commandes.changer_particules))
	_reglage(p, "Limite d’images", 104, Commandes.changer_limite)
	_reglage(p, "Filtre", 154, Commandes.changer_filtre)
	detailler.call()

## Ligne « titre ‹ valeur › » : changer(pas) avance d’un cran (0 pour lire) et rend le texte affiché.
func _reglage(p: Control, titre: String, y: int, changer: Callable) -> Button:
	_texte(p, titre, 12, y, 250, 42, 23, CREME, true)
	var valeur := _texte(p, changer.call(0), 340, y, 208, 42, 25, CITRON, true)
	valeur.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var moins := _bouton(p, "‹", 268, y, 72, 42, func(): valeur.text = changer.call(-1), 28)
	_bouton(p, "›", 548, y, 72, 42, func(): valeur.text = changer.call(1), 28)
	return moins

func _capturer(action: String) -> void:
	capture = action
	_afficher_touches()

func _afficher_touches() -> void:
	for action: String in boutons_actions:
		boutons_actions[action].text = "Appuyez sur une touche…" if action == capture else Commandes.texte(action)

## Échap et Start restent réservés pour quitter : ici, ils annulent, comme un clic.
func _recevoir_touche(event: InputEvent) -> void:
	if event is not InputEventMouseButton:
		get_viewport().set_input_as_handled()
		if not event.is_action("p1_quitter"):
			Commandes.changer(capture, event)
	capture = ""
	_afficher_touches()

func _memoriser(valeur: String) -> void:
	if compte and compte.connecte():
		pseudo = compte.pseudo
		return
	pseudo = valeur
	prefs.set_value("profil","pseudo",pseudo)
	prefs.save("user://pilote.cfg")

func _compte_change() -> void:
	pseudo = compte.pseudo if compte.connecte() else "Pilote"
	if compte.connecte():
		avis_compte = ""
	kart_or = false
	# Aucun ancien pseudo de compte ne devient un pseudo invité persistant.
	if not compte.connecte() and compte.restauration == "terminee":
		prefs.set_value("profil", "pseudo", pseudo)
		prefs.save("user://pilote.cfg")
	_rafraichir_compte.call_deferred()

func _compte_expire() -> void:
	avis_compte = compte.derniere_erreur
	if modal and modal.has_method("traiter"):
		modal._construire()
		modal.message.text = avis_compte

func _restauration_finie() -> void:
	if modal and modal.has_method("traiter"):
		modal._construire()
	_rafraichir_compte.call_deferred()

func _autoriser_depart(action: Callable) -> bool:
	if compte.restauration == "terminee":
		return true
	depart_apres_compte = action
	ouvrir_compte()
	return false

func _rafraichir_compte() -> void:
	if modal or not is_inside_tree() or occupe:
		return
	match ecran:
		"accueil": accueil()
		"classements": classements()
		"liste": liste(avis_compte)
		"pilotes": choix_pilote(adresse_en_attente)

func ouvrir_compte() -> void:
	if modal:
		return
	dernier_focus = get_viewport().gui_get_focus_owner()
	page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	modal = preload("res://ui/panneau_compte.gd").new()
	modal.compte = compte
	modal.set_meta("menu", self)
	modal.fermer.connect(func():
		_fermer_modal()
		_rafraichir_compte()
		var suite := depart_apres_compte
		depart_apres_compte = Callable()
		if suite.is_valid() and compte.restauration == "terminee":
			suite.call_deferred())
	add_child(modal)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _remplir_liste() -> void:
	preload("res://ui/refonte/depart/ecrans.gd").remplir_liste(self)

func actualiser() -> void:
	if ecran in ["liste", "pilotes"] and not modal and requete.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		requete.request(url_annuaire + "?t=" + str(Time.get_unix_time_from_system()))

func _statut_recu(resultat: int, code: int, _entetes: PackedStringArray, corps: PackedByteArray) -> void:
	if ecran not in ["liste", "pilotes"] or modal:
		return
	var donnees = JSON.parse_string(corps.get_string_from_utf8()) if not corps.is_empty() else null
	if resultat == HTTPRequest.RESULT_SUCCESS and code == 200 and donnees is Array:
		if liste_connue != donnees:
			liste_connue = donnees
			if ecran == "liste":
				_remplir_liste()
			else:
				_marquer_pilotes()
	elif ecran == "liste":
		message.text = "Annuaire indisponible."

func classements(focus_cc := false) -> void:
	_ouvrir("classements")
	var vue_classement := preload("res://ui/refonte/personnel/classements.gd").new()
	page.add_child(vue_classement)
	vue_classement.installer(self, focus_cc)
	_adapter()

func _classement_valide(resultat) -> bool:
	if not resultat is Dictionary or not resultat.get("top") is Array:
		return false
	for entree in resultat.top:
		if not entree is Dictionary or not entree.get("historique", false) is bool:
			return false
		for cle in ["pseudo", "pilote", "date"]:
			if not entree.get(cle) is String:
				return false
		for cle in ["rang", "temps", "meilleur"]:
			if not entree.get(cle) is float and not entree.get(cle) is int:
				return false
	var personnel = resultat.get("personnel")
	return personnel == null or (personnel is Dictionary and personnel.get("pseudo") is String and (personnel.get("temps") is float or personnel.get("temps") is int))

## Quatorze lignes possibles : dix humains et quatre repères sans rang.
func _classement_reference(p: Panel, resultat: Dictionary, perso: Label, reperes: Array[Dictionary], disponible := true) -> void:
	var affichage := preload("res://modes/course/affichage.gd")
	var top: Array = resultat.top
	var lignes_top: Array = [{"cellules": ["Rang", "Pseudo", "Pilote", "Total", "Meilleur tour", "Date"]}]
	var reference_or := 0
	for ligne: Dictionary in REFERENCE_OR.lignes_medailles(top, reperes):
		if ligne.has("reference"):
			if ligne.medaille == "or":
				reference_or = ligne.reference
			lignes_top.append({"medaille": ligne.medaille, "cellules": ["—", "Bot " + ligne.medaille, "Réf. Speedrun",
				affichage.temps(ligne.reference) if ligne.reference > 0 else "En attente",
				"Ex æquo" if ligne.egalite else ("Hors top 10" if ligne.hors_top else "—"), "▶ Revoir"]})
		else:
			var e: Dictionary = ligne.humain
			lignes_top.append({"personnel": compte.connecte() and affichage.record_du_compte(e, compte.pseudo), "revue": e.get("revue") == true,
				"record": e, "cellules": [_rang_revue(e), affichage.nom_record(e),
				affichage.personnage(e.pilote), affichage.temps(e.temps), affichage.temps(e.meilleur), String(e.date).left(10)]})
	var largeurs := [58, 120, 160, 108, 136, 110]
	for i in lignes_top.size():
		var ligne: Dictionary = lignes_top[i]
		var medaille: String = ligne.get("medaille", "")
		var couleur: Color = REFERENCE_OR.couleur(medaille) if not medaille.is_empty() else (CITRON if i == 0 or ligne.get("personnel", false) else CREME)
		var y := 61 if i == 0 else 86 + (i - 1) * 20
		var hauteur := 24 if i == 0 else 20
		if not medaille.is_empty():
			_ligne_revue(p, y, hauteur, couleur, func(): revue.emit(piste_id, medaille), "Revoir la course des bots")
		elif ligne.get("revue", false):
			_ligne_revue(p, y, hauteur, couleur, _revoir_record.bind(ligne.record), "Revoir la course de " + ligne.record.pseudo)
		var x := 22
		for j in largeurs.size():
			var cellule := _texte(p, ligne.cellules[j], x, y, largeurs[j] - 8, hauteur, 17 if i == 0 else 16, couleur, i == 0)
			if j == 1 and ligne.has("record"):
				_ajuster(cellule, largeurs[j] - 8)
			cellule.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			cellule.size.x = largeurs[j] - 8
			cellule.mouse_filter = Control.MOUSE_FILTER_IGNORE
			x += largeurs[j]
	_texte(p, "Repères hors classement · ▶ Revoir la course", 22, 367, 685, 18, 15, Color.GOLD)
	if top.is_empty():
		_texte(p, "Aucun temps humain. À toi de jouer !" if disponible else "Classement indisponible.", 42, 190, 650, 50, 24, CREME, true)
	perso.add_theme_font_size_override("font_size", 18)
	perso.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var personnel = resultat.get("personnel") if compte.connecte() else null
	var ecart := "Écart au Bot or : aucun record personnel" if disponible else "Écart personnel indisponible"
	perso.text = "%s   ·   Record personnel   %s" % [compte.pseudo, affichage.temps(personnel.temps) if personnel else "—"] if compte.connecte() else "Connectez-vous pour comparer votre chrono au Bot or"
	if personnel and reference_or > 0:
		var delta := int(personnel.temps) - reference_or
		ecart = "À égalité avec le Bot or" if delta == 0 else ("Bot or battu de " if delta < 0 else "Retard sur le Bot or : ") + affichage.temps(absi(delta))
		var dans_top := false
		for e: Dictionary in top:
			if affichage.record_du_compte(e, personnel.pseudo):
				dans_top = true
		if not dans_top:
			ecart = "Hors top 10 · " + ecart
	_ajuster(perso, 680)
	perso.position = Vector2(22, 386)
	perso.size = Vector2(685, 26)
	# Le cache de taille minimale est invalidé après le changement de police.
	perso.set_deferred("size", Vector2(685, 26))
	if compte.connecte():
		# Garder une vraie marge intérieure sous la dernière ligne, même en 640×360.
		_texte(p, ecart, 22, 413, 685, 20, 16, Color.GOLD)

## Rang d'un record, précédé de ▶ quand sa course peut être revue.
func _rang_revue(e: Dictionary) -> String:
	return ("▶ " if e.get("revue") == true else "") + str(int(e.rang))

## Ligne cliquable : un bot de référence, ou un record humain dont la course est enregistrée.
func _ligne_revue(p: Panel, y: int, hauteur: int, couleur: Color, rappel: Callable, info: String) -> Button:
	var n := Button.new()
	n.tooltip_text = info
	# Sans texte : la police du thème ne doit pas agrandir une ligne de 20 px.
	n.add_theme_font_size_override("font_size", 8)
	for etat in ["normal", "hover", "pressed", "focus"]:
		var style := _style(Color(couleur, 0.13 if etat == "normal" else 0.32), 4)
		style.content_margin_top = 0
		style.content_margin_bottom = 0
		if etat == "focus":
			style.bg_color = Color.TRANSPARENT
			style.set_border_width_all(2)
			style.border_color = CITRON
		n.add_theme_stylebox_override(etat, style)
	n.focus_entered.connect(_son_survol)
	n.mouse_entered.connect(_son_survol)
	n.pressed.connect(_son_bouton.bind("menu_valider"))
	n.pressed.connect(rappel)
	_placer(n, p, 18, y, 696, hauteur)
	return n

## Télécharge la course enregistrée d'un record, puis lance sa revue.
func _revoir_record(record: Dictionary) -> void:
	if chargement_revue:
		return
	chargement_revue = true
	if is_instance_valid(aide_places):
		aide_places.text = "Chargement de la course…"
	var piste := piste_id
	var cc := cylindree
	var chemin := "/trace?piste=%s&cylindree=%d&pseudo=%s&historique=%d" % [
		piste.uri_encode(), cc, record.pseudo.uri_encode(), int(record.get("historique", false))]
	var reponse: Dictionary = await compte.demander(chemin, HTTPClient.METHOD_GET, {}, true)
	chargement_revue = false
	if ecran != "classements" or piste != piste_id or cc != cylindree:
		return
	var course := _course_valide(reponse.get("donnees") if reponse.ok else null, piste, cc, record.pseudo)
	if course.is_empty():
		if is_instance_valid(aide_places):
			aide_places.text = "Course indisponible pour ce record."
		return
	course.pseudo = preload("res://modes/course/affichage.gd").nom_record(record)
	revue_record.emit(course)

## Réponse de /api/trace utilisable par la revue, ou vide.
func _course_valide(donnees, piste: String, cc: int, pseudo_record: String) -> Dictionary:
	if not donnees is Dictionary or donnees.get("pseudo") != pseudo_record or donnees.get("piste") != piste:
		return {}
	if not donnees.get("trace") is String or not donnees.get("pilote") is String or not donnees.get("passages") is Array:
		return {}
	for cle in ["cylindree", "temps", "meilleur"]:
		if not (donnees.get(cle) is float or donnees.get(cle) is int):
			return {}
	if int(donnees.cylindree) != cc or donnees.passages.is_empty() or not donnees.passages.all(func(t): return t is float or t is int):
		return {}
	var octets := Marshalls.base64_to_raw(donnees.trace)
	if preload("res://modes/course/trace_course.gd").depuis(octets) == null:
		return {}
	return {"piste": piste, "cylindree": cc, "pseudo": pseudo_record, "pilote": donnees.pilote,
		"temps": int(donnees.temps), "meilleur": int(donnees.meilleur),
		"passages": donnees.passages.map(func(t): return int(t)), "trace": octets}

## Le nom du circuit et le défi partagent un cartouche, mais jamais la même ligne.
## Les conteneurs réservent aussi la place du message de déblocage reçu après le HTTP.
func _encart_progression_classement() -> void:
	var ancien := nom_carte.get_parent()
	var fond := PanelContainer.new()
	var style := theme.get_stylebox("panel", "Panel").duplicate() as StyleBox
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 8
	fond.add_theme_stylebox_override("panel", style)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_placer(fond, page, 35, 474, 317, 0)
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 2)
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(colonne)
	nom_carte.reparent(colonne)
	nom_carte.add_theme_font_size_override("font_size", 28)
	nom_carte.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nom_carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ajuster(nom_carte, nom_carte.size.x)
	page.remove_child(ancien)
	ancien.queue_free()
	var progression := _texte(colonne, "", 0, 0, 293, 0, 16, Color.GOLD, true)
	progression.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	progression.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progression.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progression(progression)

# Sans le détour par le choix du pilote, le serveur peut encore être en
# train de charger la piste au moment où le POST rend son adresse.
func _attendre_salon(envoi: HTTPRequest, adresse: String) -> bool:
	aide_places.text = "Préparation du circuit…"
	envoi.timeout = 3
	var limite := Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < limite:
		await get_tree().create_timer(0.5).timeout
		if envoi.request(url_annuaire) != OK:
			continue
		var reponse: Array = await envoi.request_completed
		if reponse[1] != 200:
			continue
		var salons = JSON.parse_string(reponse[3].get_string_from_utf8())
		if salons is Array:
			for salon: Dictionary in salons:
				if salon.adresse == adresse and salon.get("etat","demarrage") != "demarrage":
					selection = salon
					return true
	return false

func nom_serveur_par_defaut() -> String:
	# Mêmes caractères et même longueur que ceux acceptés par l'annuaire.
	var propre := RegEx.create_from_string("[^\\p{L}\\p{N}_ ’'.-]").sub(pseudo, "", true).strip_edges()
	return ("Chez " + (propre if not propre.is_empty() else "Pilote")).left(28).strip_edges()

func nom_serveur_effectif() -> String:
	var saisi := nom_serveur.strip_edges()
	return saisi if not saisi.is_empty() else nom_serveur_par_defaut()

func _creer(rapide := false) -> void:
	if occupe:
		return
	if rapide and not _autoriser_depart(_creer.bind(rapide)):
		return
	occupe = true
	var envoi := HTTPRequest.new()
	add_child(envoi)
	envoi.timeout = 10
	var donnees := {"nom":nom_serveur_effectif(),"mode":mode,"bots":bots_par_mode[mode],"bots_niveau":NIVEAUX[niveau],"max":places,
		"pilotes_uniques":pilotes_uniques,"objets":objets,"mot_de_passe":mot_de_passe}
	var secret := mot_de_passe
	if rapide:
		if pseudo.strip_edges().is_empty():
			occupe = false
			envoi.queue_free()
			liste("Saisissez un pseudo.")
			return
		secret = Crypto.new().generate_random_bytes(20).hex_encode()
		donnees = {"nom":"Contre-la-montre","mode":"Course","max":1,"mot_de_passe":secret}
	if donnees.mode == "Course":
		if rapide or speedrun:
			donnees.speedrun = true
			donnees.bots = 0 if rapide else bots_par_mode.Speedrun
		donnees.erase("objets")
		donnees.rattrapage = rattrapage and not rapide and not speedrun
		donnees["piste"] = piste_id
		donnees["cylindree"] = cylindree
		donnees["fantomes"] = rapide or speedrun or fantomes
		CARTES.demander("res://modes/course/%s/%s.tscn" % [piste_id, piste_id])
	else:
		donnees["arene"] = arene_id
		CARTES.demander(ARENES.scene(arene_id))
	var erreur := envoi.request(url_annuaire,["Content-Type: application/json"],HTTPClient.METHOD_POST,JSON.stringify(donnees))
	if erreur == OK:
		var reponse: Array = await envoi.request_completed
		var salon = JSON.parse_string(reponse[3].get_string_from_utf8()) if not reponse[3].is_empty() else null
		if reponse[1] == 201 and salon is Dictionary:
			selection = salon
			secret_connexion = secret
			if rapide:
				var pret := await _attendre_salon(envoi, salon.adresse)
				envoi.queue_free()
				occupe = false
				if pret:
					rejoindre.emit(salon.adresse, pseudo)
				else:
					aide_places.text = "Le serveur ne répond pas."
				return
			mot_de_passe = ""
			choix_pilote(salon.adresse)
		else:
			aide_places.text = salon.get("erreur","Création impossible.") if salon is Dictionary else "Annuaire indisponible."
	else:
		aide_places.text = "Annuaire indisponible."
	occupe = false
	envoi.queue_free()

## retour : bouton qui reprend le focus en revenant d’un sous-écran (« arene » ou « regles »).
func creation(retour := "") -> void:
	_ouvrir("creation")
	preload("res://ui/refonte/depart/ecrans.gd").creation(self, retour)

func choix_arene(pistes := false) -> void:
	_ouvrir("arenes")
	var vue := preload("res://ui/refonte/selections/circuits.gd").new()
	vue.menu = self
	vue.pistes = pistes
	page.add_child(vue)

func _retour_arene() -> void:
	if choix_solo:
		accueil()
	else:
		creation("arene")

func _valider_arene(id: String) -> void:
	if ARENES.disponible(id):
		CARTES.demander(ARENES.scene(id))
		arene_id = id
		if choix_solo:
			selection = {}
			choix_pilote()
		else:
			creation("arene")

func _valider_piste_solo(id: String) -> void:
	if not PISTES.has(id):
		return
	CARTES.demander("res://modes/course/%s/%s.tscn" % [id, id])
	piste_id = id
	if not choix_solo:
		creation("arene")
		return
	selection = {"mode": "Course", "piste_id": id}
	choix_pilote()

func _progression(texte: Label, bouton: Button = null) -> void:
	if not compte.connecte():
		texte.text = "Invité : progression non sauvegardée\nConnexion pour le kart or"
		return
	var reponse: Dictionary = await compte.demander("/or")
	if not is_instance_valid(texte) or not texte.is_inside_tree():
		return
	var resultat: Dictionary = reponse.donnees
	if not reponse.ok or not resultat.get("circuits") is Array or not resultat.has("total") or not resultat.get("debloque") is bool:
		texte.text = "Défi or indisponible"
		return
	texte.text = "Bot or battu : %d/%d circuits en 1000cc" % [resultat.circuits.size(), resultat.total]
	if bouton:
		bouton.visible = resultat.debloque
		if resultat.debloque:
			texte.text = "Défi réussi • %d/%d" % [resultat.total, resultat.total]
	else:
		texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if resultat.debloque:
			texte.text += "\nKart or débloqué !"

func choix_pilote(adresse := "") -> void:
	kart_or = false
	livree_kart = "standard"
	adresse_en_attente = adresse
	_ouvrir("pilotes")
	badges_pris.clear()
	var vue := preload("res://ui/refonte/selections/pilotes.gd").new()
	vue.menu = self
	page.add_child(vue)
	preload("res://core/banc.gd").marquer("pilotes")
	if selection.get("pilotes_uniques", false):
		actualiser()
		horloge.start(5)

func _consulter_pilote(indice: int) -> void:
	badges_pris[indice].get_parent().grab_focus()

func _pilote_pris(indice: int) -> bool:
	return selection.get("pilotes_uniques", false) and String(PILOTES.id(indice)) in selection.get("pilotes_pris", [])

func _marquer_pilotes() -> void:
	for entree: Dictionary in liste_connue:
		if entree.get("adresse", "") == adresse_en_attente:
			selection = entree
	for i in badges_pris.size():
		if not is_instance_valid(badges_pris[i]):
			continue
		badges_pris[i].visible = _pilote_pris(i)
		var carte: Button = badges_pris[i].get_parent()
		carte.theme_type_variation = &"CarteBloquee" if _pilote_pris(i) else &"Carte"
		carte.modulate.a = 0.6 if _pilote_pris(i) else 1.0
	if is_instance_valid(confirmer_pilote) and not page.get_meta("selection_kart", false):
		confirmer_pilote.disabled = _pilote_pris(pilote_apercu)

func _valider_pilote(indice: int) -> void:
	if _pilote_pris(indice):
		return
	if not _autoriser_depart(_valider_pilote.bind(indice)):
		return
	if not page.get_meta("kart_confirmation", false):
		var or_debloque: bool = page.get_meta("or_debloque", false)
		_ouvrir("pilotes")
		page.set_meta("or_debloque", or_debloque)
		var vue := preload("res://ui/refonte/selections/karts.gd").new()
		vue.menu = self
		vue.indice_pilote = indice
		page.add_child(vue)
		if selection.get("pilotes_uniques", false):
			horloge.start(5)
		return
	pilote = indice
	prefs.set_value("profil", "pilote", pilote)
	prefs.save("user://pilote.cfg")
	var adresse := adresse_en_attente
	if choix_solo:
		occupe = true
		if selection.get("mode") == "Course":
			jouer_course_solo.emit(piste_id, pilote, pseudo)
		else:
			jouer_solo.emit(arene_id, pilote, pseudo)
	elif adresse.is_empty():
		accueil()
	else:
		if pseudo.strip_edges().is_empty():
			liste("Saisissez un pseudo.")
			return
		rejoindre.emit(adresse, pseudo)

func _retour_pilotes() -> void:
	if page.get_meta("selection_kart", false):
		var indice: int = page.get_child(0).indice_pilote
		choix_pilote(adresse_en_attente)
		_consulter_pilote(indice)
		return
	if choix_solo:
		choix_arene(selection.get("mode") == "Course")
	elif adresse_en_attente.is_empty():
		accueil()
	else:
		liste()

func _changer_niveau() -> void:
	niveau = (niveau + 1) % NIVEAUX.size()
	bouton_niveau.text = NIVEAUX[niveau].capitalize() + "   ›"

func _resume_regles() -> String:
	var texte := "Tous les objets" if objets.size() == COMBAT.IDS.size() else "%d objet%s sur %d" % [
		objets.size(), "s" if objets.size() > 1 else "", COMBAT.IDS.size()]
	return texte + ("  ·  Pilotes uniques" if pilotes_uniques else "")

## Options de partie : objets que donnent les cubes, pilotes réservés à un seul joueur.
func choix_regles() -> void:
	_ouvrir("regles")
	preload("res://ui/refonte/depart/regles.gd").ouvrir(self)

func _cartes_objets(p: Control) -> Button:
	var premier: Button
	for i in COMBAT.IDS.size():
		var id: String = COMBAT.IDS[i]
		# Six cartes par rangée : les onze objets tiennent sur deux rangées.
		@warning_ignore("integer_division")
		var carte := _bouton(p, "", 18 + (i % 6) * 108, 46 + (i / 6) * 134, 102, 124, _basculer_objet.bind(id))
		_animer_carte(carte)
		var icone := TextureRect.new()
		icone.texture = load("res://ui/hud/%s.webp" % id)
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_placer(icone, carte, 15, 8, 72, 66)
		var nom := _texte(carte, COMBAT.ARMES[i], 3, 74, 96, 44, 15, CREME, true)
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nom.add_theme_constant_override("line_spacing", -3)
		nom.size = Vector2(96, 44)
		var badge := _panneau(carte, 8, 8, 88, 25, SOMBRE)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_texte(badge, "Retiré", 0, 0, 88, 25, 16, CREME, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		carte.set_meta("objet", id)
		carte.focus_entered.connect(func(): nom.add_theme_color_override("font_color", SOMBRE))
		carte.focus_exited.connect(func(): nom.add_theme_color_override("font_color", CREME))
		if not premier:
			premier = carte
	return premier

func _regles_communes(p: Control, premier: Button) -> void:
	_texte(p, "Pilotes uniques", 22, 318, 250, 42, 23, CREME, true)
	bouton_uniques = _bouton(p, "", 278, 318, 380, 42, _changer_uniques, 22)
	aide_regles = _texte(p, "", 24, 364, 635, 30, 18)
	_panneau(page, 0, 580, 1152, 68, SOMBRE).theme_type_variation = &"BarreNue"
	_bouton(page, "Ⓑ   Retour", 35, 592, 186, 44, creation.bind("regles"))
	_texte(page, "✚   Parcourir       Ⓐ   Activer / retirer", 585, 592, 480, 44, 22, CREME, true)
	_afficher_regles()
	aide_regles.text = "" if mode == "Course" else "Choisissez les objets que les cubes peuvent donner."
	premier.grab_focus()

func _basculer_objet(id: String) -> void:
	if id in objets:
		if objets.size() == 1:
			aide_regles.text = "Gardez au moins un objet."
			return
		objets.erase(id)
	else:
		# Garder l’ordre du catalogue, quel que soit l’ordre des clics.
		objets.assign(COMBAT.IDS.filter(func(autre): return autre == id or autre in objets))
	aide_regles.text = _resume_regles().get_slice("  ·  ", 0) + " dans les cubes."
	_afficher_regles()

func _changer_uniques() -> void:
	pilotes_uniques = not pilotes_uniques
	_afficher_regles()
	aide_regles.text = "Un pilote ne peut être choisi que par un seul joueur." if pilotes_uniques else "Plusieurs joueurs peuvent choisir le même pilote."

func _afficher_regles() -> void:
	preload("res://ui/refonte/depart/regles.gd").actualiser(self)

func _places(delta: int) -> void:
	places = clampi(places+delta,2,8)
	boutons_places.text = "%d / 8" % places
	if mode == "Course" and (speedrun or fantomes):
		aide_places.text = "Diamant · Or · Argent · Bronze hors quota • Récompense : Or à 1000cc."
		return
	aide_places.text = "Les bots libèrent leur place quand un joueur rejoint."

func _choisir(entree: Dictionary) -> void:
	if occupe:
		return
	selection = entree
	CARTES.demander(ARENES.scene_salon(entree))
	secret_connexion = ""
	if entree.get("mot_de_passe",false):
		demander_secret(entree)
	else:
		choix_pilote(entree.adresse)

func demander_secret(entree: Dictionary, titre := "Mot de passe") -> void:
	selection = entree
	_dialogue(titre,"Mot de passe",true,func(valeur):
		secret_connexion = valeur
		choix_pilote(entree.adresse))

func _dialogue(titre: String, indice: String, secret: bool, action: Callable) -> void:
	var details: String = str(selection.get("nom", ""))
	if not selection.get("arene", "").is_empty():
		details += " · " + str(selection.arene)
	if selection.has("cylindree") and int(selection.cylindree) > 0:
		details += " · %d cc" % int(selection.cylindree)
	var acces := titre == "Accès au serveur"
	if acces:
		details = "Laissez le mot de passe vide pour un serveur public."
	var erreur := titre if titre == "Mot de passe incorrect." else ""
	preload("res://ui/refonte/depart/dialogue_connexion.gd").dans_menu(self, "Serveur privé" if not acces and secret else titre, details, secret, action, "Valider" if acces else "Rejoindre", erreur, acces)

func _fermer_modal() -> void:
	modal.hide()
	modal.queue_free()
	modal = null
	page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if is_instance_valid(dernier_focus) and dernier_focus.is_inside_tree():
		dernier_focus.grab_focus()

func _input(event: InputEvent) -> void:
	preload("res://ui/refonte/depart/rappel.gd").observer(event)
	if not is_visible_in_tree():
		return
	dernier_geste = Time.get_ticks_msec()
	if modal and modal.has_method("traiter"):
		if modal.traiter(event):
			get_viewport().set_input_as_handled()
		return
	if occupe:
		get_viewport().set_input_as_handled()
		return
	if capture.is_empty() and navigation.traiter(modal if modal else page, event):
		get_viewport().set_input_as_handled()
		return
	var pad := event as InputEventJoypadButton
	var touche := event as InputEventKey
	if not event.is_pressed() or event.is_echo():
		return
	if not capture.is_empty():
		_recevoir_touche(event)
		return
	var focus := get_viewport().gui_get_focus_owner()
	if pad and pad.button_index == JOY_BUTTON_A and focus is Button:
		get_viewport().set_input_as_handled()
		if tactile and ecran == "pilotes" and focus == badges_pris[pilote_apercu].get_parent():
			# Un tap sur la carte consulte le pilote, A confirme le pilote en surbrillance.
			if not _pilote_pris(pilote_apercu):
				_son_bouton("menu_valider")
				_valider_pilote(pilote_apercu)
			return
		if not focus.disabled:
			focus.pressed.emit()
		return
	if pad and pad.button_index == JOY_BUTTON_A and focus is LineEdit:
		# Comme Entrée au clavier.
		get_viewport().set_input_as_handled()
		focus.text_submitted.emit(focus.text)
		return
	if (pad and pad.button_index == JOY_BUTTON_B) or (touche and touche.keycode == KEY_ESCAPE):
		if modal or ecran != "accueil":
			_son_bouton("menu_retour")
		if modal:
			_fermer_modal()
		elif ecran == "pilotes":
			_retour_pilotes()
		elif ecran == "arenes":
			_retour_arene()
		elif ecran == "regles":
			creation("regles")
		elif ecran == "creation":
			liste()
		elif ecran in ["liste", "options", "classements"]:
			accueil()
		else:
			return
	elif ecran == "options" and not modal and pad and pad.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_onglet("graphismes" if onglet_options == "general" else "general")
		boutons_onglets[onglet_options].grab_focus()
	elif ecran == "liste" and not modal and pad and pad.button_index == JOY_BUTTON_X:
		creation()
	elif ecran == "liste" and not modal and pad and pad.button_index == JOY_BUTTON_Y:
		actualiser()
	else:
		return
	get_viewport().set_input_as_handled()
