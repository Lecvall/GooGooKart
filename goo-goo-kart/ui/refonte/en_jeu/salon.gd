extends Control
const S := preload("res://ui/refonte/en_jeu/style.gd")
const UI := preload("res://ui/refonte/depart/ecrans.gd")
const TACTILE := preload("res://ui/hud/commandes_tactiles.gd")
var hud: CanvasLayer
var ouvert := true
var phase_precedente := ""
var cadre := Control.new()
var titre: Label
var capacite: Label
var acces: Label
var liste := VBoxContainer.new()
var piste: Label
var mode: Label
var etat: Label
var progression := HBoxContainer.new()
var image: TextureRect
var pret: Button
var balade: Button
var quitter: Button
var dernieres_lignes: Array = []
var navigation := preload("res://ui/navigation_menu.gd").new()
var mobile := false
var cle_piste := ""

func _ready() -> void:
	if hud.partie.course and hud.partie.course.speedrun:
		hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(cadre)
	cadre.mouse_filter = MOUSE_FILTER_IGNORE
	preload("res://ui/refonte/depart/fond.gd").installer(self, false)
	UI.logo_ombre(cadre, Rect2(46, 22, 172, 80))
	titre = S.texte(cadre, 46)
	titre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	titre.add_theme_constant_override("outline_size", 7)
	titre.add_theme_color_override("font_outline_color", S.SOMBRE)
	_ombre(titre)
	var badge := S.panneau(cadre, Color("0b3532"), 30)
	badge.name = "Capacite"
	UI.icone(badge, "Multijoueur", Rect2(15, 13, 30, 30), S.CITRON)
	capacite = UI.texte(badge, "", Rect2(49, 0, 85, 56), 22, S.CITRON)
	acces = UI.texte(badge, "", Rect2(133, 0, 95, 56), 21)
	var panneau := S.panneau(cadre, Color("0a3431fa"), 23, Color("a6d7bf"))
	panneau.name = "Joueurs"
	panneau.add_child(liste)
	liste.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	liste.offset_left = 10
	liste.offset_top = 10
	liste.offset_right = -10
	liste.offset_bottom = -10
	liste.add_theme_constant_override("separation", 5)
	var apercu := S.panneau(cadre, Color("0a3431fa"), 23, Color("a6d7bf"))
	apercu.name = "Piste"
	image = UI.image(apercu, Rect2(2, 2, 480, 400), true)
	image.material.set_shader_parameter("fondu", Vector2(.27, .81))
	piste = S.texte(apercu, 37)
	_ombre(piste)
	mode = S.texte(apercu, 22)
	_ombre(mode)
	etat = S.texte(apercu, 25, S.CITRON)
	_ombre(etat)
	apercu.add_child(progression)
	progression.add_theme_constant_override("separation", 7)
	var pied := S.panneau(cadre, Color("092e29fa"), 0)
	pied.name = "Barre"
	var bord := S.boite(Color("092e29fa"), 0, Color("a6e5ca"))
	bord.border_width_left = 0
	bord.border_width_bottom = 0
	bord.border_width_right = 0
	pied.add_theme_stylebox_override("panel", bord)
	quitter = _commande(pied, "Quitter", "quitter", _confirmer_sortie)
	balade = _commande(pied, "Balade", "tableau_scores", func(): ouvert = false; hide())
	pret = _commande(pied, "Je suis prêt", "objet", _basculer_pret)
	resized.connect(_adapter)
	_adapter()

func _ombre(label: Label) -> void:
	label.add_theme_constant_override("shadow_offset_y", 4)
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_color_override("font_shadow_color", Color("021b19eb"))

func _commande(parent: Control, texte: String, action: String, rappel: Callable) -> Button:
	var b := S.bouton(parent, texte, rappel)
	b.add_theme_font_size_override("font_size", 23)
	var touche := Commandes.texte(action).get_slice("   ·   ", 0)
	if touche == "Escape": touche = "Échap"
	var couleur := S.CITRON if action == "objet" else S.CREME
	var largeur := clampf(S.POLICE.get_string_size(touche, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 20, 34, 120)
	var indication := UI.texte(b, touche, Rect2(6, 9, largeur, 34), 17, S.SOMBRE)
	indication.name = "Touche"
	indication.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	indication.add_theme_stylebox_override("normal", S.boite(couleur, 18))
	return b

func _confirmer_sortie() -> void:
	hud.pause_menu.basculer(true)
	hud.pause_menu.confirmer()

func _basculer_pret() -> void:
	var partie: Node = hud.partie
	if partie.phase != "balade" or partie.commandes_locales_suspendues: return
	if multiplayer.is_server():
		partie.course.basculer_pret()
	else:
		partie.course.basculer_pret.rpc_id(1)

func _adapter() -> void:
	if not is_instance_valid(pret) or size.y <= 0 or size.x <= 0: return
	mobile = hud.touches != null or get_parent().tactile
	var zone := TACTILE.zone_sure(size) if mobile else Rect2(Vector2.ZERO, size)
	var e := minf(zone.size.x / 1152.0, zone.size.y / 648.0)
	cadre.position = zone.position
	cadre.scale = Vector2.ONE * e
	cadre.size = zone.size / e
	var w := cadre.size.x
	var h := cadre.size.y
	var bas := 82 if mobile else 69
	S.placer(titre, 238, 20, w - 548, 84)
	S.placer(cadre.get_node("Capacite"), w - 274, 34, 226, 56)
	var haut := 124.0
	var hauteur := h - bas - haut - 31
	var gauche := (w - 120) * .52
	S.placer(cadre.get_node("Joueurs"), 48, haut, gauche, hauteur)
	var droite := w - 120 - gauche
	S.placer(cadre.get_node("Piste"), 72 + gauche, haut, droite, hauteur)
	S.placer(image, 2, 2, droite - 4, hauteur - 4)
	S.placer(piste, 23, hauteur * .55, droite - 46, 52)
	S.placer(mode, 23, hauteur * .55 + 50, droite - 46, 38)
	S.placer(etat, 23, hauteur - 81, droite - 46, 40)
	S.placer(progression, 23, hauteur - 32, droite - 46, 10)
	S.placer(cadre.get_node("Barre"), 0, h - bas, w, bas)
	for b: Button in [quitter, balade, pret]:
		var couleur := S.CITRON if b == pret else S.CREME
		var touche := b.get_node("Touche") as Label
		touche.visible = not mobile
		var largeur := 205.0 if b == pret else 155.0
		if mobile:
			UI.teinter(b, S.CITRON if b == pret else Color("20554c"), S.SOMBRE if b == pret else S.CREME, 34)
		else:
			UI.teinter(b, Color.TRANSPARENT, couleur)
			b.get_theme_stylebox("normal").content_margin_left = touche.size.x + 14
			largeur += touche.size.x
		var focus := S.boite(Color.TRANSPARENT, 26, S.CITRON)
		focus.set_border_width_all(3)
		b.add_theme_stylebox_override("focus", focus)
		var x := 48.0 if b == quitter else w - 48 - largeur if b == pret else (w - largeur) * .5
		S.placer(b, x, (bas - 52) * .5 if not mobile else 9.0, largeur, 64 if mobile else 52)

func _jauge(total: int, nombre: int) -> void:
	if progression.get_child_count() != total:
		for n in progression.get_children():
			progression.remove_child(n)
			n.queue_free()
		for i in total:
			var segment := S.panneau(progression)
			segment.size_flags_horizontal = SIZE_EXPAND_FILL
	if progression.get_meta("nombre", -1) != nombre or progression.get_meta("total", -1) != total:
		progression.set_meta("nombre", nombre)
		progression.set_meta("total", total)
		for i in total:
			progression.get_child(i).add_theme_stylebox_override("panel", S.boite(S.CITRON if i < nombre else Color("496a61"), 5))

func actualiser() -> void:
	var partie: Node = hud.partie
	var course = partie.course
	var phase: String = partie.phase
	if phase != phase_precedente:
		if phase == "balade": ouvert = true
		phase_precedente = phase
	var en_attente: bool = phase == "attente" and course != null and not course.speedrun
	visible = course != null and (phase == "balade" or en_attente) and ouvert and not hud.pause_menu.visible
	if hud.touches: hud.touches.visible = not visible and not hud.pause_menu.visible and phase != "scores"
	if not visible: return
	if mobile != (hud.touches != null or get_parent().tactile):
		_adapter()
	var lieu: String = course.piste.get_meta("nom", "Course")
	var id_piste: String = course.piste.scene_file_path.get_file().get_basename()
	if id_piste != cle_piste:
		cle_piste = id_piste
		var chemin := "res://ui/vitrine/arenes/%s.webp" % id_piste
		image.texture = load(chemin) if ResourceLoader.exists(chemin) else UI.LOGO
	var nom_salon := str(partie.get_meta("nom_salon", "")).strip_edges()
	titre.text = nom_salon if not nom_salon.is_empty() else ("Solo avec bots" if partie.solo else "Salon de course")
	capacite.text = "%d / %d" % [partie.get_node("Karts").get_child_count(), partie.get_meta("capacite_salon", partie.maximum)]
	acces.text = "Solo" if partie.solo else "Privé" if partie.get_meta("salon_prive", false) else "Public"
	piste.text = lieu
	mode.text = "%s · %d cc" % ["Speedrun" if course.speedrun else "Course", course.cylindree]
	var deja: bool = multiplayer.get_unique_id() in course.prets
	pret.text = "Annuler" if deja else "Je suis prêt"
	pret.disabled = phase != "balade"
	etat.text = "%d / %d %s" % [course.prets.size(), course.humains, "joueur prêt" if course.humains == 1 else "joueurs prêts"]
	if course.lancement:
		etat.text = "Départ dans %d s" % maxi(1, ceili((course.lancement - Time.get_ticks_msec()) / 1000.0))
	_jauge(maxi(1, course.humains), course.prets.size())
	var lignes: Array = []
	for kart: Kart in partie.get_node("Karts").get_children():
		var id := str(kart.name).to_int()
		var pilote: String = partie.get_node("Pouvoirs").pilotes.get(id, "googoo")
		lignes.append({"id": id, "nom": kart.get_node("Pseudo").text, "pilote": pilote, "pret": id in course.prets})
	if lignes == dernieres_lignes: return
	dernieres_lignes = lignes
	for n in liste.get_children():
		liste.remove_child(n)
		n.queue_free()
	for ligne: Dictionary in lignes:
		_ligne(ligne, lignes.size())

func _ligne(ligne: Dictionary, nombre: int) -> void:
	var moi: bool = ligne.id == multiplayer.get_unique_id()
	var bot: bool = ligne.id < 0
	var compact := nombre > 6
	var row := PanelContainer.new()
	row.custom_minimum_size.y = 44 if compact else 60
	var boite := S.boite(Color("186658") if moi else Color("133f39"), 14, Color("adebd2") if moi else Color.TRANSPARENT)
	boite.content_margin_left = 17
	boite.content_margin_right = 15
	row.add_theme_stylebox_override("panel", boite)
	liste.add_child(row)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 13)
	row.add_child(hbox)
	S.image(hbox, S.portrait(ligne.pilote)).custom_minimum_size = Vector2(45 if compact else 54, 0)
	var nom := S.texte(hbox, 21 if compact else 23)
	nom.text = str(ligne.nom).trim_prefix("Bot ") if bot else ligne.nom
	nom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nom.custom_minimum_size.x = minf(185, S.POLICE.get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 3) if moi else 0
	if not moi:
		nom.size_flags_horizontal = SIZE_EXPAND_FILL
	if moi:
		var vous := S.texte(hbox, 15, S.SOMBRE)
		vous.add_theme_stylebox_override("normal", S.boite(S.CREME, 15))
		vous.text = "Vous"
		vous.custom_minimum_size = Vector2(57, 27)
		vous.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vous.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vous.size_flags_vertical = SIZE_SHRINK_CENTER
	var espace := Control.new()
	espace.size_flags_horizontal = SIZE_EXPAND_FILL if moi else SIZE_SHRINK_BEGIN
	hbox.add_child(espace)
	var couleur := S.CITRON if ligne.pret else S.PALE
	if not bot:
		var picto := UI.ICONE.new("pret" if ligne.pret else "attente")
		picto.custom_minimum_size = Vector2(25, 25)
		picto.modulate = couleur
		hbox.add_child(picto)
	var statut := S.texte(hbox, 19, couleur)
	statut.text = "Bot" if bot else "Prêt" if ligne.pret else "En attente"
	statut.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	statut.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	statut.custom_minimum_size.x = S.POLICE.get_string_size(statut.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 2

func _input(ev: InputEvent) -> void:
	if hud.partie.course and hud.partie.phase == "balade" and not hud.pause_menu.visible and ev.is_action_pressed("p1_tableau_scores") and not ev.is_echo():
		ouvert = not ouvert
		actualiser()
		get_viewport().set_input_as_handled()
		return
	if not visible or hud.pause_menu.visible:
		return
	if ev.is_action_pressed("p1_quitter") and not ev.is_echo():
		_confirmer_sortie()
		get_viewport().set_input_as_handled()
		return
	if navigation.traiter(self, ev):
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_A:
		var focus := get_viewport().gui_get_focus_owner()
		if focus is Button and is_ancestor_of(focus) and not focus.disabled:
			focus.pressed.emit()
			get_viewport().set_input_as_handled()
