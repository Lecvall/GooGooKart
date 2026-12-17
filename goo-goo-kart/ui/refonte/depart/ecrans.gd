extends RefCounted

const CITRON := Color("d6ff4b")
const VERT := Color("007a68")
const SOMBRE := Color("173934")
const CREME := Color("fff4d7")
const FOND := Color("0b3c37f5")
const POLICE := preload("res://ui/polices/titre.tres")
const LOGO := preload("res://ui/refonte/depart/logo-01.png")

static func placer(n: Control, parent: Control, rect: Rect2) -> void:
	parent.add_child(n)
	n.set_meta("depart_rect", rect)
	_etendre(n, parent)

## La maquette fait 1152 de large. Une fenêtre plus large ajoute « depart_large » de chaque côté :
## « barre » va d'un bord à l'autre, « etirer » élargit aussi son contenu, sinon la taille est gardée.
static func ancrer(n: Control, mode: String) -> void:
	n.set_meta("depart_mode", mode)
	_etendre(n, n.get_parent())

static func _etendre(n: Control, parent: Control) -> void:
	var rect: Rect2 = n.get_meta("depart_rect")
	var vertical: float = parent.get_meta("depart_vertical", 1.0)
	var k: float = parent.get_meta("depart_horizontal", 1.0)
	n.set_meta("depart_vertical", vertical)
	var x := rect.position.x * k
	var l := rect.size.x * k
	if parent.has_meta("depart_large"):
		var s: float = parent.get_meta("depart_large")
		var etire := (1056.0 + 2 * s) / 1056.0
		k = 1.0
		l = rect.size.x
		match n.get_meta("depart_mode", "etirer" if rect.size.x > 1000 or n is ScrollContainer else "gauche"):
			"barre":
				var bords: Vector2 = parent.get_meta("depart_bords")
				x = bords.x
				l = bords.y
			"etirer":
				k = etire
				x = 48 - s + (rect.position.x - 48) * k
				l = rect.size.x * k
			"droite":
				x = rect.position.x + s
			"reparti":
				x = 48 - s + (rect.position.x - 48) * (1056 + 2 * s - l) / maxf(1, 1056 - l)
			_:
				x = rect.position.x - s
	elif n is TextureRect and n.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED or n is ICONE:
		# Un pictogramme reste carré : seul son centre suit la largeur.
		x += (l - rect.size.x) / 2
		l = rect.size.x
	n.set_meta("depart_horizontal", k)
	n.position = Vector2(x, rect.position.y * vertical)
	n.size = Vector2(l, rect.size.y * vertical)
	if n.has_meta("depart_fixe"):
		# Pastille de touche : toujours ronde, centrée dans son bouton.
		n.set_meta("depart_vertical", 1.0)
		n.size.y = rect.size.y
		n.position.y = (parent.size.y - rect.size.y) / 2

static func _preparer(m) -> void:
	var facteur: float = m.cadre.scale.x
	m.page.set_meta("depart_vertical", m.cadre.size.y / 648.0)
	var zone: Rect2 = m.zone_menu()
	m.page.set_meta("depart_large", maxf(0, zone.size.x / facteur - 1152) / 2)
	m.page.set_meta("depart_bords", Vector2(-m.cadre.position.x, m.size.x) / facteur)

static func adapter(m) -> void:
	if not m.page.has_meta("depart_vertical"):
		return
	_preparer(m)
	var facteur: float = m.page.get_meta("depart_vertical")
	if is_instance_valid(m.lignes) and m.page.is_ancestor_of(m.lignes):
		m.lignes.set_meta("depart_horizontal", (1056.0 + 2 * m.page.get_meta("depart_large")) / 1056.0)
	for n in m.page.find_children("*", "Control", true, false):
		if n.has_meta("depart_rect"):
			_etendre(n, n.get_parent())
		if n.has_meta("depart_min_y"):
			n.custom_minimum_size.y = n.get_meta("depart_min_y") * facteur

static func style(couleur := FOND, rayon := 20, bord := false, ombre := true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = couleur
	s.set_corner_radius_all(rayon)
	s.set_content_margin_all(10)
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	if bord:
		s.set_border_width_all(1)
		s.border_color = Color("80c4ab")
	s.shadow_color = Color("073832a6")
	s.shadow_size = 1
	s.shadow_offset = Vector2(0, 4)
	if not ombre or couleur.a == 0:
		s.shadow_color = Color.TRANSPARENT
		s.shadow_size = 0
	return s

static func panneau(parent: Control, rect: Rect2, couleur := FOND) -> Panel:
	var n := Panel.new()
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.add_theme_stylebox_override("panel", style(couleur, 22, true))
	placer(n, parent, rect)
	return n

static func texte(parent: Control, valeur: String, rect: Rect2, taille := 24, couleur := CREME) -> Label:
	var n := Label.new()
	n.text = valeur
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.add_theme_font_override("font", POLICE)
	n.add_theme_font_size_override("font_size", taille)
	n.add_theme_color_override("font_color", couleur)
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	placer(n, parent, rect)
	return n

static func bouton(m, parent: Control, valeur: String, rect: Rect2, action: Callable, taille := 24, nu := false) -> Button:
	var n := Button.new()
	n.text = valeur
	n.add_theme_font_override("font", POLICE)
	n.add_theme_font_size_override("font_size", taille)
	for etat in ["normal", "hover", "pressed", "disabled"]:
		n.add_theme_stylebox_override(etat, style(Color.TRANSPARENT if nu else FOND, 20, not nu))
	var focus := style(Color.TRANSPARENT, 20)
	focus.set_border_width_all(3)
	focus.border_color = CITRON
	n.add_theme_stylebox_override("focus", focus)
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		n.add_theme_color_override(etat, CREME)
	n.add_theme_color_override("font_disabled_color", Color("87a794"))
	n.clip_text = true
	n.pressed.connect(func(): m._son_bouton("menu_valider"))
	n.pressed.connect(action)
	n.focus_entered.connect(m._son_survol)
	n.mouse_entered.connect(func():
		m._son_survol()
		if not n.disabled:
			n.grab_focus())
	placer(n, parent, rect)
	return n

const ICONE := preload("res://ui/refonte/depart/pictogramme.gd")
const VIGNETTE := preload("res://ui/refonte/depart/vignette.gdshader")

static func icone(parent: Control, motif: String, rect: Rect2, couleur := CREME) -> Control:
	var dessin := ICONE.new(motif)
	dessin.modulate = couleur
	placer(dessin, parent, rect)
	return dessin

static func image(parent: Control, rect: Rect2, voile := false) -> TextureRect:
	var vue := TextureRect.new()
	vue.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var masque := ShaderMaterial.new()
	masque.shader = VIGNETTE
	masque.set_shader_parameter("voile", voile)
	masque.set_shader_parameter("rayon", 21.0 if voile else 14.0)
	vue.material = masque
	vue.resized.connect(func(): masque.set_shader_parameter("cadre", vue.size))
	placer(vue, parent, rect)
	return vue

static func logo_ombre(parent: Control, rect: Rect2) -> void:
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	placer(logo, parent, rect)
	var ombre := TextureRect.new()
	ombre.texture = LOGO
	ombre.expand_mode = logo.expand_mode
	ombre.stretch_mode = logo.stretch_mode
	ombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ombre.modulate = Color("031a1a78")
	ombre.show_behind_parent = true
	placer(ombre, logo, Rect2(Vector2(1, 3), rect.size))

static func teinter(b: Button, fond: Color, couleur: Color, rayon := 20) -> void:
	var boite := style(fond, rayon, fond == FOND)
	for etat in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(etat, boite)
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(etat, couleur)

static func onglet_actif(b: Button, actif: bool) -> void:
	var couleur := SOMBRE if actif else CREME
	var fonds := {
		"normal": Color.TRANSPARENT,
		"hover": Color("23564e"),
		"pressed": Color("2c655b"),
		"hover_pressed": Color("2c655b"),
	}
	for etat in fonds:
		var boite := style(CITRON if actif else fonds[etat], 30, false, false)
		boite.set_content_margin_all(0)
		b.add_theme_stylebox_override(etat, boite)
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(etat, couleur)
	var focus := style(Color.TRANSPARENT, 28, false, false)
	focus.set_content_margin_all(0)
	focus.set_expand_margin_all(-2)
	focus.set_border_width_all(2)
	focus.border_color = SOMBRE if actif else CITRON
	b.add_theme_stylebox_override("focus", focus)

static func entete(m, titre: String) -> void:
	_preparer(m)
	logo_ombre(m.page, Rect2(46, 22, 172, 80))
	var nom := texte(m.page, titre, Rect2(238, 24, 570, 82), 47)
	nom.add_theme_constant_override("outline_size", 10)
	nom.add_theme_color_override("font_outline_color", SOMBRE)
	nom.add_theme_color_override("font_shadow_color", Color("021d1b9f"))
	nom.add_theme_constant_override("shadow_offset_y", 3)
	nom.add_theme_constant_override("shadow_offset_x", 2)
	m._ajuster(nom, 570)

static func pied(m, actions: Array) -> void:
	# Les raccourcis manette restent actifs même en présentation tactile.
	for action in actions:
		if action.size() > 2:
			m.page.set_meta(action[2], action[1])
	if m.tactile and m.ecran == "creation":
		# Sur téléphone, Accès et Bots et règles sont déjà des cibles directes.
		actions = [actions.front(), actions.back()]
	var haut := 574 if m.tactile else 584
	var hauteur := 648 - haut
	for i in 2:
		var fond := ColorRect.new()
		fond.color = Color("092e29f5") if i == 0 else Color("a6e5ca")
		fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		placer(fond, m.page, Rect2(0, haut, 1152, hauteur if i == 0 else 2))
		ancrer(fond, "barre")
	var largeurs := []
	var libre := 1056.0
	for action in actions:
		var touche: String = action[0].get_slice("   ", 0) if "   " in action[0] else ""
		var titre: String = action[0].trim_prefix(touche).strip_edges()
		var largeur := ceilf(POLICE.get_string_size(titre, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x)
		largeur += 56 if m.tactile else (80 if touche == "Start" else 48 if touche else 28)
		largeurs.append(largeur)
		libre -= largeur
	var x := 48.0
	for i in actions.size():
		var action: Array = actions[i]
		var touche: String = action[0].get_slice("   ", 0) if "   " in action[0] else ""
		var titre: String = action[0].trim_prefix(touche).strip_edges()
		var largeur: float = largeurs[i]
		var dernier := i == actions.size() - 1
		var couleur := CITRON if dernier else CREME
		var b := bouton(m, m.page, titre, Rect2(x, haut + 7, largeur, hauteur - 12), action[1], 23, true)
		ancrer(b, "reparti")
		if m.tactile:
			teinter(b, CITRON if dernier else Color("20554c"), SOMBRE if dernier else CREME, 32)
		else:
			teinter(b, Color.TRANSPARENT, couleur)
			if not touche.is_empty():
				pastille(b, touche, couleur)
		x += largeur + libre / maxi(1, actions.size() - 1)

static func pastille(b: Button, touche: String, couleur: Color) -> void:
	var w := 69 if touche == "Start" else 33
	var pastille := panneau(b, Rect2(1, (b.size.y - 33) * .5, w, 33))
	pastille.name = "Pastille"
	pastille.set_meta("depart_fixe", true)
	_etendre(pastille, b)
	pastille.add_theme_stylebox_override("panel", style(couleur, 17))
	var lettre := texte(pastille, touche, Rect2(0, 0, w, 33), 16 if w > 33 else 22, SOMBRE)
	lettre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for etat in ["normal", "hover", "pressed"]:
		var boite := b.get_theme_stylebox(etat) as StyleBoxFlat
		boite.content_margin_left = w + 11
		boite.content_margin_right = 0

static func champ(m, parent: Control, valeur: String, indice: String, rect: Rect2) -> LineEdit:
	var n := LineEdit.new()
	n.text = valeur
	n.placeholder_text = indice
	n.add_theme_font_override("font", POLICE)
	n.add_theme_font_size_override("font_size", 24)
	n.add_theme_color_override("font_color", CITRON)
	var boite := style(Color("ffffff14"), 16)
	boite.shadow_size = 0
	boite.shadow_color = Color.TRANSPARENT
	n.add_theme_stylebox_override("normal", boite)
	var focus := style(Color("ffffff20"), 14, true)
	focus.border_color = CITRON
	focus.set_border_width_all(2)
	focus.shadow_color = Color.TRANSPARENT
	n.add_theme_stylebox_override("focus", focus)
	n.virtual_keyboard_enabled = true
	placer(n, parent, rect)
	return n

static func apercu(m, rect: Rect2, details := "") -> void:
	var carte := panneau(m.page, rect)
	ancrer(carte, "etirer")
	var compact := rect.size.y < 400
	var bas := 88 if compact else 125
	m.apercu = image(carte, Rect2(8, 8, rect.size.x - 16, rect.size.y - bas - 8))
	m.nom_carte = texte(carte, "", Rect2(18, rect.size.y - bas + 6, rect.size.x - 36, 36), 27 if compact else 31)
	texte(carte, details, Rect2(18, rect.size.y - bas + 39, rect.size.x - 36, 28), 18 if compact else 19, CITRON).name = "Details"

static func accueil(m, retour: String) -> void:
	_preparer(m)
	logo_ombre(m.page, Rect2(48, 16, 462, 174))
	var multijoueur := bouton(m, m.page, "Multijoueur", Rect2(65, 202, 456, 75), m.liste, 33)
	var solo := bouton(m, m.page, "Solo avec bots", Rect2(65, 295, 456, 75), func():
		m.choix_solo = true
		m.choix_arene(), 33)
	var classement := bouton(m, m.page, "Classements", Rect2(65, 388, 456, 75), m.classements, 33)
	var options := bouton(m, m.page, "Options", Rect2(65, 481, 456, 75), m.options, 33)
	for b: Button in [multijoueur, solo, classement, options]:
		var picto := icone(b, b.text, Rect2(27, 16, 43, 43))
		var fleche := icone(b, "droite", Rect2(395, 17, 40, 41), SOMBRE)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var peindre := func(actif: bool):
			teinter(b, CITRON if actif else FOND, SOMBRE if actif else CREME)
			picto.modulate = SOMBRE if actif else CREME
			fleche.visible = actif
			if actif:
				m.page.set_meta("depart_choix_accueil", b)
		b.focus_entered.connect(peindre.bind(true))
		b.focus_exited.connect(peindre.bind(false))
		peindre.call(false)
	var statut: String = m.compte.pseudo if m.compte.connecte() else "Invité"
	if m.compte.restauration != "terminee":
		statut = "Session à vérifier"
	var compte := bouton(m, m.page, "", Rect2(797, 28, 307, 56), m.ouvrir_compte)
	ancrer(compte, "droite")
	var portrait := TextureRect.new()
	portrait.texture = load("res://ui/refonte/selections/portraits/%s.png" % m.PILOTES.id(m.pilote))
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	placer(portrait, compte, Rect2(11, 3, 52, 50))
	var pseudo := texte(compte, statut, Rect2(67, 0, 129, 56), 21)
	m._ajuster(pseudo, 129)
	texte(compte, "Compte", Rect2(202, 0, 100, 56), 21, CITRON)
	compte.tooltip_text = "Compte facultatif. En invité, les chronos et la progression ne sont pas sauvegardés." if not m.compte.connecte() else "Compte connecté. Sauvegarde des résultats officiels."
	if not m.avis_compte.is_empty():
		ancrer(texte(m.page, "Session expirée : reconnectez-vous pour sauvegarder.", Rect2(580, 92, 520, 36), 19, CITRON), "droite")
	var actions := [["Y   Compte", m.ouvrir_compte, "depart_y"]]
	if not OS.has_feature("web"):
		actions.append(["Quitter", m.get_tree().quit])
	actions.append(["A   Valider", func():
		var choix = m.page.get_meta("depart_choix_accueil", multijoueur)
		if is_instance_valid(choix):
			choix.pressed.emit()])
	pied(m, actions)
	{"arenes": solo, "classements": classement, "options": options}.get(retour, multijoueur).grab_focus()

static func liste(m, avis: String, retour: String, precedente: Dictionary) -> void:
	entete(m, "Liste des serveurs")
	m.page.set_meta("depart_rejoindre", func(): m._choisir(m.selection))
	var profil := panneau(m.page, Rect2(842, 35, 263, 58))
	ancrer(profil, "droite")
	texte(profil, "Pseudo", Rect2(17, 0, 73, 58), 19)
	m.champ_pseudo = champ(m, profil, m.pseudo, "Votre pseudo", Rect2(93, 8, 159, 42))
	m.champ_pseudo.add_theme_font_size_override("font_size", 19)
	m.champ_pseudo.size.y = 42 * m.page.get_meta("depart_vertical")
	m.champ_pseudo.add_theme_stylebox_override("read_only", m.champ_pseudo.get_theme_stylebox("normal"))
	m.champ_pseudo.max_length = 24
	m.champ_pseudo.editable = not m.compte.connecte()
	m.champ_pseudo.tooltip_text = "Pseudo du compte verrouillé." if m.compte.connecte() else "Pseudo invité. Les résultats personnels ne seront pas sauvegardés."
	if m.compte.connecte():
		m.champ_pseudo.focus_mode = Control.FOCUS_NONE
	m.champ_pseudo.text_changed.connect(m._memoriser)
	var vue := ScrollContainer.new()
	vue.follow_focus = true
	vue.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	placer(vue, m.page, Rect2(48, 130, 596, 410))
	var ascenseur := vue.get_v_scroll_bar()
	ascenseur.custom_minimum_size.x = 9
	var rail := style(Color("0b403a"), 5)
	rail.set_content_margin_all(0)
	ascenseur.add_theme_stylebox_override("scroll", rail)
	for etat in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var curseur := style(CITRON, 5)
		curseur.set_content_margin_all(0)
		ascenseur.add_theme_stylebox_override(etat, curseur)
	var marge := MarginContainer.new()
	marge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marge.add_theme_constant_override("margin_right", 20)
	vue.add_child(marge)
	m.lignes = VBoxContainer.new()
	m.lignes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.lignes.add_theme_constant_override("separation", 7 if m.tactile else 9)
	marge.add_child(m.lignes)
	m.lignes.set_meta("depart_horizontal", vue.get_meta("depart_horizontal"))
	apercu(m, Rect2(671, 130, 434, 410))
	m._remplir_liste()
	m.message = texte(m.page, avis, Rect2(46, 541, 1058, 31), 19)
	pied(m, [["B   Retour", m.accueil], ["Y   Actualiser", m.actualiser, "depart_y"], ["X   Créer un serveur", m.creation, "depart_x"], ["A   Rejoindre", func(): m._choisir(m.selection)]])
	var initial: Control = m.lignes.get_child(0)
	if retour == "pilotes":
		for b in m.lignes.get_children():
			if b.get_meta("salon").get("adresse") == precedente.get("adresse"):
				initial = b
	initial.grab_focus()

static func remplir_liste(m) -> void:
	var focus = m.get_viewport().gui_get_focus_owner()
	var restaurer: bool = focus != null and m.lignes.is_ancestor_of(focus)
	var ancienne: String = m.selection.get("adresse", "")
	for enfant in m.lignes.get_children():
		m.lignes.remove_child(enfant)
		enfant.queue_free()
	var entrees: Array = m.liste_connue.duplicate()
	if entrees.is_empty():
		entrees.append(m.serveur)
	m.selection = entrees[0]
	var retenu: Button
	for entree: Dictionary in entrees:
		var b := bouton(m, m.lignes, "", Rect2(0, 0, 580, 74), func():
			m.selection = entree
			m._apercu_salon()
			surligner_liste(m))
		b.set_meta("depart_min_y", 74.0)
		b.custom_minimum_size.y = 74 * m.page.get_meta("depart_vertical", 1.0)
		b.set_meta("salon", entree)
		var nom := texte(b, str(entree.get("nom", "Serveur")), Rect2(19, 4, 324, 32), 24)
		var mode: String = "Speedrun" if entree.get("speedrun", false) else str(entree.get("mode", "Bataille"))
		var lieu: String = str(entree.get("arene", ""))
		var details: String = mode + (" · " + lieu if not lieu.is_empty() else "")
		if entree.has("cylindree"):
			details += " · %d cc" % int(entree.cylindree)
		if entree.get("mot_de_passe", false):
			icone(b, "prive", Rect2(15, 10, 23, 23))
			nom.set_meta("depart_rect", Rect2(42, 4, 300, 32))
			_etendre(nom, b)
		texte(b, details, Rect2(19, 35, 330, 27), 17)
		texte(b, "%s / %d" % [str(int(entree.joueurs)) if entree.has("joueurs") else "?", int(entree.get("max", 8))], Rect2(345, 15, 79, 45), 22)
		var phase: String = {"attente": "En attente", "en_cours": "En partie", "scores": "Scores", "balade": "Balade", "départ": "Départ", "course": "En course", "résultats": "Résultats"}.get(entree.get("etat", ""), "Connexion…")
		var etat := texte(b, phase, Rect2(428, 15, 114, 45), 18)
		etat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# Toute la ligne sélectionne le salon. Seule la flèche confirme le départ.
		var entrer := Button.new()
		entrer.name = "Rejoindre"
		entrer.focus_mode = Control.FOCUS_NONE
		entrer.tooltip_text = "Rejoindre"
		entrer.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		teinter(entrer, Color.TRANSPARENT, SOMBRE)
		placer(entrer, b, Rect2(532, 0, 44, 74))
		icone(entrer, "droite", Rect2(9, 24, 26, 26), SOMBRE)
		entrer.pressed.connect(func():
			m._son_bouton("menu_valider")
			m._choisir(entree))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.tooltip_text = nom.text + "\n" + details + "\n" + phase
		var selectionner := func():
			m.selection = entree
			m._apercu_salon()
			surligner_liste(m)
		b.focus_entered.connect(selectionner)
		if entree.get("adresse", "") == ancienne:
			m.selection = entree
			retenu = b
	m._apercu_salon()
	surligner_liste(m)
	if restaurer:
		(retenu if retenu else m.lignes.get_child(0)).grab_focus()

static func surligner_liste(m) -> void:
	var entree: Dictionary = m.selection
	var mode: String = "Speedrun" if entree.get("speedrun", false) else str(entree.get("mode", "Bataille"))
	m.nom_carte.get_parent().get_node("Details").text = mode + (" · %d cc" % int(entree.cylindree) if entree.has("cylindree") else "") + (" · Privé" if entree.get("mot_de_passe", false) else " · Public")
	for b in m.lignes.get_children():
		var actif: bool = b.get_meta("salon").get("adresse", "") == m.selection.get("adresse", "")
		for etat in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(etat, style(CITRON if actif else FOND, 20))
		b.get_node("Rejoindre").visible = actif
		for label in b.get_children():
			if label is ICONE:
				label.modulate = SOMBRE if actif else CREME
			if label is Label:
				label.add_theme_color_override("font_color", SOMBRE if actif else CREME)

static func ligne(m, titre: String, y: float, largeur := 600.0) -> Panel:
	var p := panneau(m.page, Rect2(46, y, largeur, 74))
	ancrer(p, "etirer")
	texte(p, titre, Rect2(18, 0, largeur * .43 - 18, 74), 24)
	return p

static func selecteur(m, parent: Control, valeur: Callable, changer: Callable, largeur := 600.0) -> Label:
	var regle := parent.has_meta("regle")
	var x := 314.0 if regle else 251.0
	var fin := largeur - (14.0 if regle else 10.0)
	var label := texte(parent, valeur.call(), Rect2(x + 36, 0, fin - x - 72, 74), 23 if regle else 25, CITRON if regle else CREME)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if regle:
		var bulle := panneau(label, Rect2(-36, 14, fin - x, 46))
		bulle.show_behind_parent = true
		bulle.add_theme_stylebox_override("panel", style(Color("082c2a"), 24, false, false))
	var action := func(delta: int):
		changer.call(delta)
		if is_instance_valid(label):
			label.text = valeur.call()
	var titre: Label = parent.get_child(0)
	var dessins := []
	for d in [-1, 1]:
		# La navigation commune reconnaît les deux touches par leur texte.
		var b := bouton(m, parent, "‹" if d == -1 else "›", Rect2(x if d == -1 else fin - 49, 0, 49, 74), action.bind(d), 20, true)
		b.tooltip_text = titre.text
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		teinter(b, Color.TRANSPARENT, Color.TRANSPARENT)
		b.add_theme_color_override("font_disabled_color", Color.TRANSPARENT)
		var cote := 20 if regle else 24
		var dessin := icone(b, "gauche" if d == -1 else "droite", Rect2((49-cote)*.5, (74-cote)*.5, cote, cote))
		dessins.append(dessin)
		var peindre := func(actif: bool):
			parent.add_theme_stylebox_override("panel", style(CITRON if actif else (Color("ffffff0b") if regle else FOND), 15 if regle else 20, not regle and not actif, not regle))
			var c := SOMBRE if actif else CREME
			titre.add_theme_color_override("font_color", c)
			label.add_theme_color_override("font_color", CITRON if regle else c)
			for picto in dessins:
				picto.modulate = CITRON if regle else c
		b.focus_entered.connect(peindre.bind(true))
		b.focus_exited.connect(peindre.bind(false))
		peindre.call(false)
	return label

static func creation(m, retour: String) -> void:
	entete(m, "Créer un serveur")
	var acces := func():
		m._dialogue("Accès au serveur", "Vide : public, sinon mot de passe", true, func(valeur):
			m.mot_de_passe = valeur
			m.creation())
	var public := str(m.mot_de_passe).is_empty()
	var acces_bouton := bouton(m, m.page, "Public" if public else "Privé", Rect2(935, 40, 170, 49), acces, 22)
	ancrer(acces_bouton, "droite")
	icone(acces_bouton, "public" if public else "prive", Rect2(14, 11, 27, 27))
	icone(acces_bouton, "droite", Rect2(128, 12, 24, 25))
	var nom_ligne := ligne(m, "Nom du serveur", 130)
	var nom := champ(m, nom_ligne, m.nom_serveur, m.nom_serveur_par_defaut(), Rect2(255, 13, 326, 48))
	nom.alignment = HORIZONTAL_ALIGNMENT_CENTER
	nom.add_theme_font_size_override("font_size", 22)
	nom.max_length = 28
	nom.text_changed.connect(func(valeur): m.nom_serveur = valeur)
	var mode_ligne := ligne(m, "Mode de jeu", 214)
	var changer_mode := func(delta: int):
		var modes := ["Bataille", "Course", "Speedrun"]
		var actuel: String = "Speedrun" if m.mode == "Course" and m.speedrun else m.mode
		var suivant: String = modes[posmod(modes.find(actuel) + delta, 3)]
		m.mode = "Bataille" if suivant == "Bataille" else "Course"
		m.speedrun = suivant == "Speedrun"
		m.creation("mode")
	selecteur(m, mode_ligne, func(): return "Speedrun" if m.mode == "Course" and m.speedrun else m.mode, changer_mode)
	var course: bool = m.mode == "Course"
	var piste_ligne := ligne(m, "Circuit" if course else "Arène", 298)
	var changer_lieu := func(delta: int):
		var ids: Array = m.PISTES.keys() if course else m.ARENES.ARENES.keys()
		if course:
			m.piste_id = ids[posmod(ids.find(m.piste_id) + delta, ids.size())]
		else:
			m.arene_id = ids[posmod(ids.find(m.arene_id) + delta, ids.size())]
		m._afficher_carte(m.piste_id if course else m.arene_id)
	selecteur(m, piste_ligne, func(): return m.PISTES[m.piste_id] if course else m.ARENES.nom(m.arene_id), changer_lieu).add_theme_font_size_override("font_size", 21)
	var cc_ligne := ligne(m, "Cylindrée" if course else "Bots", 382)
	selecteur(m, cc_ligne, func(): return "%d cc" % m.cylindree if course else str(m.bots_par_mode.Bataille), func(delta):
		if course:
			var classes: Array = m.Cylindree.FACTEURS.keys()
			m.cylindree = classes[posmod(classes.find(m.cylindree) + delta, classes.size())]
		else:
			m.bots_par_mode.Bataille = clampi(m.bots_par_mode.Bataille + delta, 0, 7)
		actualiser_resume(m))
	var places_ligne := ligne(m, "Joueurs max.", 466)
	m.boutons_places = selecteur(m, places_ligne, func(): return str(m.places), func(delta):
		m._places(delta)
		actualiser_resume(m))
	apercu(m, Rect2(671, 130, 434, 326))
	m._afficher_carte(m.piste_id if course else m.arene_id)
	var regles := bouton(m, m.page, "Bots et règles", Rect2(671, 466, 434, 74), m.choix_regles, 24)
	ancrer(regles, "etirer")
	regles.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for etat in ["normal", "hover", "pressed"]:
		regles.get_theme_stylebox(etat).content_margin_left = 18
	var quantite := texte(regles, "", Rect2(244, 0, 130, 74), 20)
	quantite.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	quantite.name = "Bots"
	regles.name = "Regles"
	icone(regles, "droite", Rect2(386, 24, 25, 26))
	m.aide_places = texte(m.page, "", Rect2(46, 541, 1058, 30), 17)
	m._places(0)
	actualiser_resume(m)
	pied(m, [["B   Retour", m.liste], ["Y   Accès", acces, "depart_y"], ["X   Bots et règles", m.choix_regles, "depart_x"], ["A   Créer le serveur", m._creer]])
	if retour not in ["regles", "arene"]:
		mode_ligne.get_child(2).grab_focus()
	else:
		regles.grab_focus()

static func actualiser_resume(m) -> void:
	var details = m.nom_carte.get_parent().get_node("Details")
	var mode: String = "Speedrun" if m.mode == "Course" and m.speedrun else m.mode
	var nombre: int = m.bots_par_mode[mode]
	m.page.get_node("Regles/Bots").text = "%d bot%s" % [nombre, "s" if nombre > 1 else ""]
	details.text = mode + (" · %d cc" % m.cylindree if m.mode == "Course" else "") + " · %d joueurs max." % m.places
