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
		printerr(detail, " — focus actuel : ", root.gui_get_focus_owner())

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

func _touche(touche: Key, maj := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = touche
	ev.shift_pressed = maj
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
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = 1.0
	root.push_input(stick, true)
	_focus("Classements")
	stick.axis_value = 0.0
	root.push_input(stick, true)
	_touche(KEY_UP)
	_focus("Multijoueur")
	_aller("left", "Multijoueur")
	_aller("up", "Solo")
	_aller("right", "Solo")
	_pad(JOY_BUTTON_A)
	var arenes: Array = grille.page.find_children("*", "Button", false, false)
	_aller("right", arenes[1])
	_aller("down", arenes[4])
	_aller("left", arenes[3])
	_aller("up", arenes[0])
	_pad(JOY_BUTTON_A)
	var cartes: Array = grille.badges_pris
	_aller("right", cartes[1].get_parent())
	_aller("down", cartes[5].get_parent())
	_aller("left", cartes[4].get_parent())
	_aller("up", cartes[0].get_parent())
	_pad(JOY_BUTTON_B)
	_pad(JOY_BUTTON_B)
	_focus("Solo")
	_aller("down", "Multijoueur")
	_aller("down", "Classements")
	_aller("down", "Options")
	_pad(JOY_BUTTON_A)
	await _options()
	_pad(JOY_BUTTON_B)
	_focus("Options")
	_aller("up", "Classements")
	_pad(JOY_BUTTON_A)
	var piste := root.gui_get_focus_owner()
	_aller("right", "cc")
	for cc in [500, 1000, 300]:
		_pad(JOY_BUTTON_A)
		_verifier(grille.cylindree == cc, "Classes du classement : %dcc" % cc)
	# Le sélecteur est reconstruit après chaque changement de classe.
	_aller("left", "La Voie Lardon")
	piste = root.gui_get_focus_owner()
	_aller("right", "cc")
	_aller("left", piste)
	_aller("down", "Connexion / Inscription")
	_aller("down", "Changer de pseudo")
	_pad(JOY_BUTTON_A)
	var champ := root.gui_get_focus_owner()
	_aller("down", "Annuler")
	_aller("right", "Valider")
	_aller("left", "Annuler")
	_aller("up", champ)
	_pad(JOY_BUTTON_B)
	_focus("Changer de pseudo")
	_aller("up", "Connexion / Inscription")
	_aller("up", piste)
	_pad(JOY_BUTTON_B)
	_focus("Classements")
	_aller("up", "Multijoueur")
	_pad(JOY_BUTTON_A)
	grille.requete.cancel_request()
	_aller("up", grille.champ_pseudo)
	_aller("down", grille.lignes.get_child(0))
	_aller("down", "Adresse manuelle")
	_pad(JOY_BUTTON_A)
	_pad(JOY_BUTTON_A)
	_verifier(grille.ecran == "pilotes", "Adresse manuelle vers les pilotes")
	_pad(JOY_BUTTON_B)
	grille.requete.cancel_request()
	_focus("Adresse manuelle")
	_aller("down", "Retour")
	_aller("right", "Actualiser")
	_aller("left", "Retour")
	_pad(JOY_BUTTON_X)
	_creation()
	_pad(JOY_BUTTON_B)
	grille.requete.cancel_request()
	_focus("Créer un serveur")
	grille.queue_free()
	await process_frame
	await _pause_et_fin()
	print("Navigation : %d contrôles, %d erreurs" % [controles, erreurs])
	quit(1 if erreurs else 0)

func _options() -> void:
	_focus("Général")
	_touche(KEY_RIGHT)
	_focus("Graphismes")
	_touche(KEY_TAB, true)
	_focus("Général")
	_touche(KEY_TAB)
	_focus("Graphismes")
	_pad(JOY_BUTTON_A)
	_aller("down", "›")
	var qualite := root.gui_get_focus_owner()
	var commandes := root.get_node("Commandes")
	commandes.qualite = 0
	_aller("left", qualite)
	_verifier(commandes.qualite == -1, "Diminuer la qualité")
	_aller("right", qualite)
	_verifier(commandes.qualite == 0, "Augmenter la qualité")
	_aller("up", "Graphismes")
	_aller("left", "Général")
	_pad(JOY_BUTTON_A)
	await process_frame
	await process_frame
	_aller("down", "‹")
	var volume := root.gui_get_focus_owner()
	_aller("left", volume)
	_aller("right", volume)
	_aller("down", "‹")
	_aller("down", "‹")
	_aller("down", "‹")
	var voix := root.gui_get_focus_owner()
	var bus := AudioServer.get_bus_index("Voix")
	_verifier(is_equal_approx(AudioServer.get_bus_volume_linear(bus), 1.0), "Voix à 100 %")
	_aller("left", voix)
	AudioServer.set_bus_volume_linear(bus, 1.0)
	commandes.charger_reglages()
	_verifier(is_equal_approx(AudioServer.get_bus_volume_linear(bus), .9), "Voix sauvegardées")
	_aller("right", voix)
	_aller("down", "‹")
	var enregistrements := root.gui_get_focus_owner()
	_verifier(not commandes.voix_enregistrees, "Voix enregistrées désactivées par défaut")
	_aller("right", enregistrements)
	_verifier(commandes.voix_enregistrees, "Activer les voix enregistrées à l’accueil")
	commandes.charger_reglages()
	_verifier(commandes.voix_enregistrees, "Activation sauvegardée à l’accueil")
	for action in grille.ACTIONS:
		var b: Button = grille.boutons_actions[action]
		_aller("down", b)
		_aller("left", b)
		if action == "venerarbre":
			_aller("down", "‹")
	await process_frame
	var dernier: Button = grille.boutons_actions.tableau_scores
	var vue: Control = grille.contenu_options.get_child(0)
	_verifier(vue.get_global_rect().has_point(dernier.get_global_rect().get_center()), "Défilement jusqu’aux scores")
	_aller("down", "Retour")
	_aller("up", dernier)

func _creation() -> void:
	_verifier(root.gui_get_focus_owner() is LineEdit, "Nom du salon")
	_aller("down", grille.page.find_children("*", "LineEdit", true, false)[1])
	_aller("down", "Bataille")
	_aller("down", "Palais")
	_aller("down", "‹")
	_aller("up", "Palais")
	_aller("up", "Bataille")
	_aller("right", "Course")
	_aller("right", "Course")
	_pad(JOY_BUTTON_A)
	_aller("right", "Speedrun")
	_pad(JOY_BUTTON_A)
	_verifier(grille.cylindree == 300, "Speedrun commence en 300cc")
	_aller("left", "Course")
	_aller("down", "›")
	var circuit := root.gui_get_focus_owner()
	var id: String = grille.piste_id
	_aller("right", circuit)
	_verifier(grille.piste_id != id, "Circuit suivant")
	_aller("left", circuit)
	_verifier(grille.piste_id == id, "Circuit précédent")
	_aller("down", "›")
	_aller("right", root.gui_get_focus_owner())
	_verifier(grille.cylindree == 500, "Cylindrée")
	for cc in [1000, 300, 500]:
		_aller("right", root.gui_get_focus_owner())
		_verifier(grille.cylindree == cc, "Classes Speedrun : %dcc" % cc)
	_aller("down", "›")
	_aller("left", root.gui_get_focus_owner())
	_verifier(grille.places == 5, "Places")
	_aller("down", "›")
	_aller("right", root.gui_get_focus_owner())
	_verifier(grille.bots_par_mode.Speedrun == 1, "Bots")
	_aller("down", grille.bouton_niveau)
	_verifier(grille.bouton_fantomes.disabled and grille.bouton_fantomes.button_pressed, "Quatre fantômes obligatoires en Speedrun")
	_aller("down", "Retour")
	_aller("right", "Créer")
	_aller("up", grille.bouton_niveau)
	for i in 4:
		_aller("up", "‹")
	_aller("up", "Bataille")
	_aller("left", "Bataille")
	_pad(JOY_BUTTON_A)
	_aller("down", "Palais")
	_aller("down", "‹")
	_aller("down", "‹")
	_aller("down", grille.bouton_niveau)
	_aller("right", grille.bouton_niveau)
	_aller("down", "›")
	var options: String = root.gui_get_focus_owner().text
	_pad(JOY_BUTTON_A)
	var objets: Array = grille.page.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("objet"))
	_aller("right", objets[1])
	_aller("down", objets[7])
	_aller("left", objets[6])
	_aller("up", objets[0])
	_pad(JOY_BUTTON_B)
	_focus(options)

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
	_aller("down", "Général")
	_aller("right", "Graphismes")
	_pad(JOY_BUTTON_A)
	_aller("down", "›")
	var qualite := root.gui_get_focus_owner()
	_aller("left", qualite)
	_aller("right", qualite)
	_aller("up", "Graphismes")
	_aller("left", "Général")
	_pad(JOY_BUTTON_A)
	_aller("down", menu.liste.get_child(2).get_child(1))
	var curseur := root.gui_get_focus_owner() as HSlider
	curseur.value = .5
	_aller("left", curseur)
	_verifier(curseur.value < .5, "Diminuer le volume")
	_aller("right", curseur)
	_verifier(is_equal_approx(curseur.value, .5), "Remonter le volume")
	for i in range(3, 6):
		_aller("down", menu.liste.get_child(i).get_child(1))
	var voix := root.gui_get_focus_owner()
	_aller("left", voix)
	var bus := AudioServer.get_bus_index("Voix")
	_verifier(is_equal_approx(AudioServer.get_bus_volume_linear(bus), .95), "Voix en pause")
	_aller("right", voix)
	_aller("down", menu.liste.get_child(6).get_child(1))
	_pad(JOY_BUTTON_A)
	var commandes := root.get_node("Commandes")
	_verifier(not commandes.voix_enregistrees, "Désactiver les voix enregistrées en pause")
	commandes.charger_reglages()
	_verifier(not commandes.voix_enregistrees and AudioServer.is_bus_mute(bus), "Désactivation sauvegardée en pause")
	_aller("up", voix)
	for i in range(4, 1, -1):
		_aller("up", menu.liste.get_child(i).get_child(1))
	_aller("up", "Général")
	var commande: Button = menu.boutons_actions.accelerer
	commande.grab_focus()
	_pad(JOY_BUTTON_A)
	_pad(JOY_BUTTON_START)
	_focus(commande)
	_verifier(menu.capture.is_empty(), "Annuler la réaffectation sans changer de ligne")
	_pad(JOY_BUTTON_B)
	_focus("Paramètres")
	_aller("down", "Replacer")
	_aller("down", "Se déconnecter")
	_pad(JOY_BUTTON_A)
	_aller("down", "Se déconnecter")
	_aller("up", "Annuler")
	_pad(JOY_BUTTON_B)
	_focus("Se déconnecter")
	_pad(JOY_BUTTON_B)
	partie._changer_phase("scores", 30)
	partie.hud.prochain_affichage = 0
	await process_frame
	await process_frame
	_verifier(partie.hud.get_node("%Tableau").visible, "Tableau final")
	for dir in ["up", "down", "left", "right"]:
		_aller(dir, null)
	_pad(JOY_BUTTON_START)
	_focus("Reprendre")
	_pad(JOY_BUTTON_B)
	for lecteur in root.find_children("*", "AudioStreamPlayer", true, false) + root.find_children("*", "AudioStreamPlayer3D", true, false):
		lecteur.stop()
		lecteur.stream = null
	await create_timer(.15).timeout
	partie.queue_free()
	await process_frame
