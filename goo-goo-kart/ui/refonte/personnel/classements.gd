extends "res://ui/refonte/personnel/cadre.gd"
const REFERENCES := preload("res://ui/reference_bot_or.gd")
const AFFICHAGE := preload("res://modes/course/affichage.gd")
const PILOTES := preload("res://karts/pilotes.gd")
var menu: Control
var liste: VBoxContainer
var record: Label
var ecart: Label
var cible: Label
var chrono_bot: Label
var statut: Label
var premier: Button
var selection: Dictionary = {}
var fenetre: Control

func installer(hote: Control, focus_cc := false) -> void:
	menu = hote
	construire("Classements", menu.tactile)
	for cc in menu.Cylindree.FACTEURS:
		var b := bouton(onglets, "%s cc" % ("1 000" if cc == 1000 else str(cc)), func():
			menu.cylindree = cc
			menu.classements(true), cc == menu.cylindree)
		if focus_cc and cc == menu.cylindree:
			premier = b
	var gauche := panneau(contenu, 0.52)
	gauche.add_theme_constant_override("separation", 4)
	var visuel := couverture(gauche, 0.54)
	visuel.texture = menu._vignette(menu.piste_id)
	var circuits := HBoxContainer.new()
	var zone := visuel.get_parent() as Control
	zone.add_child(circuits)
	circuits.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	circuits.offset_top = -54
	circuits.offset_bottom = -4
	fleche(circuits, -1)
	var nom := texte(circuits, menu.PISTES[menu.piste_id], 24)
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ombrer(nom, 3)
	var apres := fleche(circuits, 1)
	if premier == null:
		premier = apres
	var repere := HBoxContainer.new()
	gauche.add_child(repere)
	repere.custom_minimum_size.y = 49
	cible = texte(repere, "", 18, Color("98ebff"))
	cible.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cible.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chrono_bot = texte(repere, "", 18, Color("98ebff"))
	chrono_bot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var separateur := ColorRect.new()
	separateur.color = Color("41655e")
	separateur.custom_minimum_size.y = 2
	gauche.add_child(separateur)
	texte(gauche, "Mon record", 20)
	record = texte(gauche, "–", 34, CITRON)
	ombrer(record, 2)
	ecart = paragraphe(gauche, "", 17, Color("#ffdf86"))
	ecart.add_theme_font_size_override("font_size", 19 if mobile else 17)
	var droite := panneau(contenu)
	droite.add_theme_constant_override("separation", 6)
	var bordure := style(Color("#0a3431fa"), 23, 12)
	bordure.set_border_width_all(2)
	bordure.border_color = Color("#81b5a2")
	droite.get_parent().add_theme_stylebox_override("panel", bordure)
	var titres := HBoxContainer.new()
	droite.add_child(titres)
	var top := texte(titres, "  Top 10", 19, CITRON)
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texte(titres, "Temps total        ", 16, Color("#b4d4c9"))
	fenetre = preload("res://ui/refonte/personnel/liste_cadencee.gd").new(7 if mobile else 10)
	droite.add_child(fenetre)
	rail(fenetre.defilement)
	liste = fenetre.liste
	statut = texte(self, "", 16)
	statut.add_theme_font_size_override("font_size", 17)
	statut.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	statut.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	statut.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	statut.offset_top = -105 if mobile else -94
	statut.offset_bottom = -80 if mobile else -70
	menu.aide_places = statut
	commande("B", "Retour", menu.accueil)
	commande("Y", "Mon compte", menu.ouvrir_compte)
	commande("A", "Détails", montrer_selection)
	commande("X", "Contre-la-montre", menu._creer.bind(true), true)
	menu.page.set_meta("depart_y", menu.ouvrir_compte)
	menu.page.set_meta("depart_x", menu._creer.bind(true))
	premier.grab_focus()
	actualiser()

func fleche(parent: Control, pas: int) -> Button:
	var b := bouton(parent, "‹" if pas == -1 else "›", changer_circuit.bind(pas))
	var cote := 54 if mobile else 41
	b.custom_minimum_size = Vector2(cote, cote)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 12)
	UI.teinter(b, Color("082c2aeb"), Color.TRANSPARENT, 28)
	var picto := UI.icone(b, "gauche" if pas == -1 else "droite", Rect2(0, 0, 22, 22))
	picto.set_anchors_preset(Control.PRESET_CENTER)
	picto.position = (b.size - picto.size) * .5
	return b

func changer_circuit(pas: int) -> void:
	var ids: Array = menu.PISTES.keys()
	menu.piste_id = ids[posmod(ids.find(menu.piste_id) + pas, ids.size())]
	menu.classements()

func actualiser() -> void:
	var piste: String = menu.piste_id
	var cc: int = menu.cylindree
	var references := REFERENCES.reperes(piste, cc)
	# Les repères locaux sont immédiatement disponibles, même hors ligne.
	afficher({"top": [], "personnel": null}, references, false)
	statut.text = "Chargement du classement…"
	var reponse: Dictionary = await menu.compte.demander("/classement?piste=%s&cylindree=%d" % [piste.uri_encode(), cc])
	if not is_inside_tree() or menu.ecran != "classements" or menu.piste_id != piste or menu.cylindree != cc:
		return
	var resultat = reponse.get("donnees") if reponse.get("ok", false) else null
	if not menu._classement_valide(resultat):
		afficher({"top": [], "personnel": null}, references, false)
		return
	# Une identité invitée ou historique ne peut jamais fournir un record personnel.
	if not menu.compte.connecte() or (resultat.get("personnel") and resultat.personnel.pseudo != menu.compte.pseudo):
		resultat.personnel = null
	afficher(resultat, references)

func afficher(resultat: Dictionary, references: Array, disponible := true) -> void:
	selection = {}
	for enfant in liste.get_children():
		liste.remove_child(enfant)
		enfant.queue_free()
	for ligne: Dictionary in REFERENCES.lignes_medailles(resultat.top, references):
		_ligne(ligne)
	var personnel = resultat.get("personnel") if menu.compte.connecte() else null
	record.text = AFFICHAGE.temps(personnel.temps) if personnel else "--:--.---"
	cible.text = "Repères à 1 000 cc" if references.is_empty() else "Bot diamant"
	chrono_bot.text = ""
	ecart.text = "Aucun chrono enregistré" if menu.compte.connecte() else "Connexion pour sauvegarder"
	for reference: Dictionary in references:
		if reference.medaille != "diamant":
			continue
		chrono_bot.text = AFFICHAGE.temps(reference.temps) if reference.temps > 0 else "–"
		if personnel and reference.temps > 0:
			var delta := int(personnel.temps) - int(reference.temps)
			var secondes := ("%.3f" % (absi(delta) / 1000.0)).replace(".", ",")
			ecart.text = "À égalité" if delta == 0 else ("Avance de " if delta < 0 else "Écart de ") + secondes + " s"
	if personnel and chrono_bot.text in ["", "–"]:
		ecart.text = ""
	if personnel and not resultat.top.any(func(e): return AFFICHAGE.record_du_compte(e, menu.compte.pseudo)):
		ecart.text = ("Hors top 10 · " + ecart.text).trim_suffix(" · ")
	statut.text = "" if disponible else "Classement indisponible. Repères locaux."
	if disponible and resultat.top.is_empty():
		statut.text = "Aucun temps humain enregistré. À vous de jouer !"

func _rang(parent: HBoxContainer, bot: bool, rang: int) -> void:
	var place := CenterContainer.new()
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place.custom_minimum_size.x = 30
	parent.add_child(place)
	var podium := not bot and rang in [1, 2, 3]
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fond := Color.TRANSPARENT
	if podium:
		fond = [Color("ffdc61"), Color("dce6ee"), Color("f6ae77")][rang - 1]
	var cercle := style(fond, 19, 0)
	if podium:
		cercle.set_border_width_all(2)
		cercle.border_color = fond.lightened(.42)
		cercle.shadow_color = Color("061a19")
		cercle.shadow_offset = Vector2(0, 2)
		cercle.shadow_size = 1
	badge.add_theme_stylebox_override("panel", cercle)
	badge.custom_minimum_size = Vector2.ONE * (30 if mobile else 25)
	place.add_child(badge)
	var n := texte(badge, "–" if bot else str(rang), 16, SOMBRE if podium else Color("94d1bd") if bot else CREME)
	n.add_theme_font_size_override("font_size", 18 if mobile else 15)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if not podium:
		n.set_meta("rang_simple", true)

func _ligne(donnees: Dictionary) -> void:
	var bot: bool = donnees.has("reference")
	var medaille: String = donnees.get("medaille", "")
	var e: Dictionary = donnees.get("humain", {})
	var personnel: bool = not bot and menu.compte.connecte() and AFFICHAGE.record_du_compte(e, menu.compte.pseudo)
	var couleur: Color = REFERENCES.couleur(medaille).lerp(CREME, .28) if bot else CREME
	var b := Button.new()
	b.custom_minimum_size.y = 30
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	b.add_theme_font_size_override("font_size", 1)
	b.add_theme_stylebox_override("normal", style(CITRON if personnel else Color(couleur, 0.085 if bot else .035), 8, 0))
	for etat in ["focus", "pressed", "hover"]:
		b.add_theme_stylebox_override(etat, style(CITRON, 8, 0))
	liste.add_child(b)
	var marge := MarginContainer.new()
	b.add_child(marge)
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marge.add_theme_constant_override("margin_left", 10)
	marge.add_theme_constant_override("margin_right", 10)
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 12)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marge.add_child(ligne)
	_rang(ligne, bot, int(e.get("rang", 0)))
	if bot:
		image(ligne, "res://ui/refonte/personnel/%s.png" % medaille, Vector2(36, 0))
	else:
		var fiche := PILOTES.fiche_par_id(e.pilote)
		if not fiche.is_empty():
			image(ligne, "res://ui/refonte/selections/portraits/%s.png" % fiche.id, Vector2(36, 0))
	var nom := texte(ligne, "Bot " + medaille if bot else AFFICHAGE.nom_record(e), 18)
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if personnel:
		nom.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		nom.custom_minimum_size.x = minf(245, UI.POLICE.get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24 if mobile else 18).x + 3)
		var vous := texte(ligne, " Vous ", 14, SOMBRE)
		vous.add_theme_font_size_override("font_size", 14)
		vous.add_theme_stylebox_override("normal", style(Color("ffffff88"), 10, 1))
		vous.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var espace := Control.new()
		espace.mouse_filter = Control.MOUSE_FILTER_IGNORE
		espace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ligne.add_child(espace)
	var chrono := int(donnees.reference) if bot else int(e.temps)
	texte(ligne, AFFICHAGE.temps(chrono) if chrono > 0 else "En attente", 18)
	var revoir: bool = bot or e.get("revue", false) == true
	var lecture := texte(ligne, "▶" if revoir else "", 14)
	lecture.add_theme_font_size_override("font_size", 14)
	lecture.custom_minimum_size.x = 20
	for l in ligne.find_children("*", "Label", true, false):
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var choisir := func(): selection = donnees
	b.focus_entered.connect(choisir)
	b.mouse_entered.connect(choisir)
	b.pressed.connect(func():
		selection = donnees
		montrer_selection())
	var colorer := func(survol: bool):
		for enfant in ligne.find_children("*", "Label", true, false):
			if enfant.get_parent() == ligne or enfant.has_meta("rang_simple"):
				enfant.add_theme_color_override("font_color", SOMBRE if survol or personnel else couleur)
	b.focus_entered.connect(colorer.bind(true))
	b.focus_exited.connect(colorer.bind(false))
	b.mouse_entered.connect(colorer.bind(true))
	b.mouse_exited.connect(func(): colorer.call(b.has_focus()))
	colorer.call(false)

func montrer_selection() -> void:
	if selection.is_empty():
		statut.text = "Sélectionnez une ligne pour consulter le record."
	elif selection.has("reference"):
		menu.revue.emit(menu.piste_id, selection.medaille)
	else:
		var e: Dictionary = selection.humain
		if e.get("revue", false) == true:
			menu._revoir_record(e)
		else:
			statut.text = "%s · %s · Meilleur tour %s · %s" % [AFFICHAGE.nom_record(e), AFFICHAGE.personnage(e.pilote), AFFICHAGE.temps(e.meilleur), String(e.date).left(10)]
