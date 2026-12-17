## Lancer avec XDG_DATA_HOME temporaire (modifie les volumes et la qualité).
extends SceneTree

var grille: Control
var erreurs := 0
var controles := 0

func _initialize() -> void:
	_essayer.call_deferred()

func _verifier(ok: bool, detail: String) -> void:
	controles += 1
	if not ok:
		erreurs += 1
		var focus := root.gui_get_focus_owner()
		printerr(detail, " — focus actuel : ", focus.text if focus is Button else focus)

func _focus(attendu, geste := "") -> void:
	var f := root.gui_get_focus_owner()
	if attendu is String:
		_verifier(f is Button and f.text.contains(attendu), geste + " vers " + attendu)
	else:
		_verifier(f == attendu, geste + " vers " + str(attendu))

func _envoyer(ev: InputEvent) -> void:
	for presse in [true, false]:
		ev.pressed = presse
		root.push_input(ev, true)

func _aller(direction: String, attendu) -> void:
	var ev := InputEventAction.new()
	ev.action = "ui_" + direction
	_envoyer(ev)
	_focus(attendu, direction)

func _pad(bouton: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = bouton
	_envoyer(ev)

func _essayer() -> void:
	root.size = Vector2i(1152, 648)
	grille = load("res://ui/grille_depart.gd").new()
	grille.url_annuaire = "http://127.0.0.1:1/salons"
	grille.tactile = false
	root.add_child(grille)
	grille.size = root.get_visible_rect().size
	grille.pilote = 0
	grille.vitrine.chaude = true
	grille.vitrine.prete.emit()
	_focus("Multijoueur")
	_aller("down", "Solo")
	_pad(JOY_BUTTON_A)
	var arenes: Control = grille.page.get_node("SelectionArenes")
	_focus(arenes.boutons[arenes.ids.find(grille.arene_id)])
	_aller("right", arenes.boutons[arenes.ids.find(grille.arene_id) + 1])
	_pad(JOY_BUTTON_A)
	var pilotes: Control = grille.page.get_node("SelectionPilotes")
	_focus(pilotes.boutons[0], "Choix du pilote")
	_aller("right", pilotes.boutons[1])
	_pad(JOY_BUTTON_A)
	var karts: Control = grille.page.get_node("SelectionKarts")
	_focus(karts.boutons[0], "Choix du kart")
	_aller("right", karts.boutons[1])
	_pad(JOY_BUTTON_B)
	_focus(grille.badges_pris[1].get_parent(), "Retour aux pilotes")
	_pad(JOY_BUTTON_B)
	_pad(JOY_BUTTON_B)
	_focus("Solo")
	_aller("down", "Classements")
	_aller("down", "Options")
	_pad(JOY_BUTTON_A)
	await _options()
	_pad(JOY_BUTTON_B)
	_focus("Options")
	_aller("up", "Classements")
	_pad(JOY_BUTTON_A)
	_focus("›")
	var premier: String = grille.piste_id
	_pad(JOY_BUTTON_A)
	_verifier(grille.piste_id != premier, "Circuit suivant dans les classements")
	_pad(JOY_BUTTON_B)
	_focus("Classements")
	_aller("up", "Solo")
	_aller("up", "Multijoueur")
	_pad(JOY_BUTTON_A)
	grille.requete.cancel_request()
	_pad(JOY_BUTTON_X)
	_creation()
	grille.queue_free()
	await process_frame
	await _pause_et_fin()
	print("Navigation : %d contrôles, %d erreurs" % [controles, erreurs])
	quit(1 if erreurs else 0)

func _options() -> void:
	var vue: Control = grille.page.get_child(0)
	var onglets: Dictionary = grille.boutons_onglets
	_verifier(onglets.general.text == "Son", "L’onglet Son est disponible")
	onglets.graphismes.grab_focus()
	_focus("Graphismes", "Sélection du focus")
	_pad(JOY_BUTTON_A)
	await process_frame
	_verifier(vue.onglet == "graphismes", "Valider l’onglet Graphismes")
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	_verifier(vue.onglet == "commandes" and grille.boutons_actions.has("accelerer"), "Passer aux commandes")
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	await process_frame
	var curseur := vue.find_children("*", "HSlider", true, false)[0] as HSlider
	curseur.grab_focus()
	curseur.value = .5
	_aller("left", curseur)
	_verifier(curseur.value < .5, "Diminuer le volume")
	_aller("right", curseur)
	_verifier(curseur.value > .4, "Remonter le volume")

func _creation() -> void:
	var prochain := root.gui_get_focus_owner() as Button
	_verifier(prochain != null and prochain.tooltip_text == "Mode de jeu", "Sélecteur de mode")
	_droite()
	_verifier(grille.mode == "Course", "Mode Course")
	_droite()
	_verifier(grille.speedrun, "Mode Speedrun")
	_verifier(grille.cylindree == 300, "Cylindrée initiale")
	var circuit := _selecteur("Circuit")
	circuit.grab_focus()
	var id: String = grille.piste_id
	_aller("right", circuit)
	_verifier(grille.piste_id != id, "Circuit suivant")
	_aller("left", circuit)
	_verifier(grille.piste_id == id, "Circuit précédent")
	_selecteur("Cylindrée").grab_focus()
	for cc in [500, 1000, 300]:
		_droite()
		_verifier(grille.cylindree == cc, "Classes Speedrun : %dcc" % cc)
	_pad(JOY_BUTTON_X)
	var imposes: Array = grille.page.find_children("*", "Label", true, false).filter(func(l): return l.text == "Imposés")
	_verifier(grille.ecran == "regles" and imposes.size() == 1, "Quatre fantômes obligatoires en Speedrun")

func _selecteur(titre: String) -> Button:
	for bouton in grille.page.find_children("*", "Button", true, false):
		if bouton.tooltip_text == titre and bouton.text == "›":
			return bouton
	return null

func _droite() -> void:
	var ev := InputEventAction.new()
	ev.action = "ui_right"
	_envoyer(ev)

func _pause_et_fin() -> void:
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.solo = true
	partie.serveur = true
	partie.maximum = 1
	root.add_child(partie)
	for i in 12:
		await physics_frame
	var menu = partie.hud.pause_menu
	_pad(JOY_BUTTON_START)
	_focus("Reprendre")
	_aller("down", "Paramètres")
	_pad(JOY_BUTTON_A)
	await process_frame
	_verifier(menu.boutons_onglets.has("graphismes"), "Paramètres dans le menu de pause")
	_pad(JOY_BUTTON_B)
	_focus("Paramètres")
	_aller("down", "Replacer")
	_aller("down", "Quitter la partie")
	_pad(JOY_BUTTON_A)
	_pad(JOY_BUTTON_B)
	_focus("Quitter la partie")
	_pad(JOY_BUTTON_B)
	partie._changer_phase("scores", 30)
	partie.hud.prochain_affichage = 0
	await process_frame
	await process_frame
	_verifier(partie.hud.get_node("%Tableau").visible, "Tableau final")
	for dir in ["up", "down", "left", "right"]:
		_aller(dir, null)
	_pad(JOY_BUTTON_START)
	_focus("Annuler")
	_pad(JOY_BUTTON_B)
	for lecteur in root.find_children("*", "AudioStreamPlayer", true, false) + root.find_children("*", "AudioStreamPlayer3D", true, false):
		lecteur.stop()
		lecteur.stream = null
	await create_timer(.15).timeout
	partie.queue_free()
	await process_frame
