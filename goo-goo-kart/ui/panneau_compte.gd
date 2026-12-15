extends Control
## Formulaire en pixels de fenêtre : lisible aussi en portrait et avec clavier virtuel.
signal fermer
var compte: Node
var inscription := false
var colonne: VBoxContainer
var panneau: PanelContainer
var vue: ScrollContainer
var champ_pseudo: LineEdit
var champ_secret: LineEdit
var message: Label
var valider: Button
var attente := false
var retour_quitte := true
var navigation := preload("res://ui/navigation_menu.gd").new()

func _ready() -> void:
	retour_quitte = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fond := ColorRect.new()
	fond.color = Color("#10332feF")
	add_child(fond)
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panneau = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#173934")
	style.set_corner_radius_all(18)
	style.set_content_margin_all(18)
	panneau.add_theme_stylebox_override("panel", style)
	add_child(panneau)
	vue = ScrollContainer.new()
	vue.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vue.follow_focus = true
	panneau.add_child(vue)
	colonne = VBoxContainer.new()
	colonne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colonne.add_theme_constant_override("separation", 12)
	vue.add_child(colonne)
	resized.connect(_adapter)
	_adapter()
	_construire()

func _adapter() -> void:
	var zone := preload("res://ui/hud/commandes_tactiles.gd").zone_sure(size)
	var transformation := get_viewport().get_screen_transform() * get_global_transform_with_canvas()
	var echelle := transformation.get_scale()
	if OS.has_feature("web"):
		echelle /= float(JavaScriptBridge.eval("window.devicePixelRatio || 1", true))
	echelle.x = maxf(echelle.x, 0.1)
	echelle.y = maxf(echelle.y, 0.1)
	var clavier := 0.0
	if OS.has_feature("web"):
		clavier = float(JavaScriptBridge.eval("window.visualViewport ? Math.max(0, 1 - window.visualViewport.height / window.innerHeight) : 0", true)) * size.y
	elif DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		clavier = DisplayServer.virtual_keyboard_get_height()
	if clavier > 0:
		zone.size.y = minf(zone.size.y, size.y - clavier - zone.position.y)
	var surface := zone.size * echelle
	var largeur := minf(560, surface.x - 20)
	var hauteur := maxf(100, surface.y - 20)
	panneau.scale = Vector2.ONE / echelle
	panneau.position = zone.position + Vector2((surface.x - largeur) / 2, 10) / echelle
	panneau.size = Vector2(largeur, hauteur)
	# Empêcher la taille minimale du contenu d'annuler le défilement.
	vue.custom_minimum_size = Vector2.ZERO

func _process(_delta: float) -> void:
	_adapter()

func _texte(texte: String, taille := 18) -> Label:
	var l := Label.new()
	l.text = texte
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", taille)
	colonne.add_child(l)
	return l

func _bouton(texte: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.custom_minimum_size.y = 48
	b.add_theme_font_size_override("font_size", 19)
	colonne.add_child(b)
	b.pressed.connect(action)
	return b

func _champ(indice: String, secret := false) -> LineEdit:
	var c := LineEdit.new()
	c.placeholder_text = indice
	c.secret = secret
	c.max_length = 128 if secret else 24
	c.custom_minimum_size.y = 48
	c.add_theme_font_size_override("font_size", 20)
	colonne.add_child(c)
	return c

func _construire() -> void:
	for enfant in colonne.get_children():
		colonne.remove_child(enfant)
		enfant.queue_free()
	if compte.restauration != "terminee":
		_texte("Restaurer le compte", 28)
		_texte("Vérification de la session enregistrée…" if compte.restauration == "verification" else "Le compte n'a pas pu être vérifié. Votre session reste enregistrée pour la prochaine ouverture.")
		message = _texte(compte.derniere_erreur)
		valider = _bouton("Réessayer la connexion", func():
			if compte.restauration == "verification":
				return
			await compte.restaurer()
			if is_instance_valid(self) and is_inside_tree():
				_construire())
		_bouton("Jouer hors ligne sans sauvegarde", func():
			compte.jouer_hors_ligne()
			_fermer())
		_bouton("Retour", _fermer)
		valider.grab_focus()
	elif compte.connecte():
		_texte("Connecté : " + compte.pseudo, 26)
		_texte("Ce pseudo identifie vos résultats. Il reste verrouillé pendant la connexion.")
		_texte("Les prochains chronos Speedrun et victoires Bot or seront sauvegardés sur les salons officiels. Le classement reste public.")
		_texte("Session restaurée automatiquement pendant trois mois calendaires. Déconnectez-vous sur un appareil partagé.", 16)
		message = _texte("")
		valider = _bouton("Se déconnecter", _deconnecter)
		_bouton("Retour au jeu", _fermer)
		valider.grab_focus()
	else:
		_texte("Créer un compte" if inscription else "Se connecter", 28)
		_texte("Facultatif pour jouer • Sans adresse mail")
		_texte("Un compte sauvegarde vos prochains chronos Speedrun et victoires Bot or sur les salons officiels, et permet d'équiper le kart or débloqué.")
		_texte("Pseudo • 3 à 24 caractères")
		champ_pseudo = _champ("Votre pseudo")
		_texte("Mot de passe • 12 à 128 caractères")
		champ_secret = _champ("Votre mot de passe", true)
		champ_pseudo.text_submitted.connect(func(_s): champ_secret.grab_focus())
		champ_secret.text_submitted.connect(func(_s): _soumettre())
		message = _texte("")
		message.add_theme_color_override("font_color", Color("#d6ff4b"))
		valider = _bouton("Créer mon compte" if inscription else "Connexion", _soumettre)
		_bouton("J'ai déjà un compte" if inscription else "Créer un compte", func():
			if attente:
				return
			inscription = not inscription
			_construire())
		_bouton("Continuer en invité", _fermer)
		_texte("Invité : chronos Speedrun et progression Bot or non sauvegardés. Les résultats passés ne seront pas rattachés au compte.", 16)
		champ_pseudo.grab_focus()
	vue.scroll_vertical = 0

func _soumettre() -> void:
	if attente:
		return
	attente = true
	valider.disabled = true
	message.text = "Connexion en cours…"
	champ_pseudo.editable = false
	champ_secret.editable = false
	var secret := champ_secret.text
	champ_secret.clear()
	var ok: bool = await compte.connexion(champ_pseudo.text, secret, inscription)
	secret = ""
	if not is_instance_valid(self) or not is_inside_tree():
		return
	attente = false
	if ok:
		_construire()
	else:
		valider.disabled = false
		champ_pseudo.editable = true
		champ_secret.editable = true
		message.text = compte.derniere_erreur
		champ_secret.grab_focus()

func _deconnecter() -> void:
	if attente:
		return
	attente = true
	valider.disabled = true
	var ok: bool = await compte.deconnexion()
	if not is_instance_valid(self) or not is_inside_tree():
		return
	attente = false
	_construire()
	message.text = "Déconnecté. Vous jouez maintenant en invité." if ok else compte.derniere_erreur

func _fermer() -> void:
	compte.annuler_connexion()
	if not OS.has_feature("web") and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	fermer.emit()

func traiter(event: InputEvent) -> bool:
	if (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B) or event.is_action_pressed("ui_cancel"):
		_fermer()
		return true
	if navigation.traiter(self, event):
		return true
	var focus := get_viewport().gui_get_focus_owner()
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A:
		if focus is Button and not focus.disabled:
			focus.pressed.emit()
		elif focus is LineEdit:
			focus.text_submitted.emit(focus.text)
		return true
	return false

func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_WM_GO_BACK_REQUEST:
		_fermer()

func _exit_tree() -> void:
	get_tree().quit_on_go_back = retour_quitte
