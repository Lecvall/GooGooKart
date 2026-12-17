# Lancer avec un XDG_DATA_HOME temporaire : la grille enregistre le pilote choisi.
extends SceneTree

const PILOTES := preload("res://karts/pilotes.gd")
var grille: Control
var departs: Array = []
var connexions: Array = []
var erreurs: Array[String] = []


func _initialize() -> void:
	_essayer.call_deferred()


func _essayer() -> void:
	root.size = Vector2i(1152, 648)
	Input.emulate_mouse_from_touch = true
	grille = load("res://ui/grille_depart.gd").new()
	grille.tactile = true
	grille.jouer_solo.connect(func(arene, indice, pseudo): departs.append([arene, indice, pseudo]))
	grille.rejoindre.connect(func(adresse, pseudo): connexions.append([adresse, pseudo]))
	root.add_child(grille)
	grille.size = root.get_visible_rect().size
	# Le rendu headless n’émet pas frame_post_draw pendant le préchauffage.
	grille.vitrine.chaude = true
	grille.vitrine.prete.emit()

	grille.pilote = 0
	grille.choix_solo = true
	grille.choix_pilote()
	await create_timer(0.8).timeout
	_taper(_carte(1))
	_verifier(grille.pilote_apercu == 1 and grille.pilote == 0 and departs.is_empty(), "Le tap doit seulement afficher le pilote 1.")
	_manette(JOY_BUTTON_DPAD_RIGHT)
	_verifier(root.gui_get_focus_owner() == _carte(2) and grille.pilote_apercu == 2, "La croix doit déplacer le focus et l’aperçu au pilote 2.")
	_manette(JOY_BUTTON_A)
	var karts := _karts()
	_verifier(karts != null and departs.is_empty(), "A doit ouvrir la sélection du kart.")
	_taper(karts.get_node("Kart_bleu"))
	_taper(karts.confirmer)
	_verifier(grille.prefs.get_value("profil", "livree_solo") == "bleu", "Le kart solo doit être mémorisé.")
	_verifier(departs == [[grille.arene_id, 2, grille.pseudo]], "A doit lancer une seule partie solo avec le pilote mis en évidence.")

	grille.occupe = false
	grille.choix_solo = false
	var adresse := "ws://localhost:45555"
	grille.selection = {}
	grille.choix_pilote(adresse)
	await create_timer(0.8).timeout
	grille.selection = {"pilotes_uniques": true, "pilotes_pris": [String(PILOTES.id(1))]}
	grille._marquer_pilotes()
	_taper(_carte(1))
	_verifier(grille.pilote_apercu == 1 and grille.confirmer_pilote.disabled, "Un pilote pris reste consultable et son bouton de départ est désactivé.")
	var pilote_retenu: int = grille.pilote
	_manette(JOY_BUTTON_A)
	_verifier(connexions.is_empty() and grille.pilote == pilote_retenu, "A doit refuser le pilote pris.")
	_taper(_carte(0))
	_verifier(connexions.is_empty() and not grille.confirmer_pilote.disabled, "Le tap sur un pilote libre réactive le départ.")
	_taper(grille.confirmer_pilote)
	_verifier(_karts() != null and connexions.is_empty(), "Le pilote est suivi du choix du kart en ligne.")
	_taper(_karts().confirmer)
	_verifier(connexions == [[adresse, grille.pseudo]] and grille.pilote == 0, "Le bouton tactile doit rejoindre le salon avec le pilote consulté.")
	grille.choix_pilote(adresse)
	await create_timer(0.8).timeout
	_taper(_carte(2))
	_manette(JOY_BUTTON_A)
	_manette(JOY_BUTTON_A)
	_verifier(connexions.size() == 2 and grille.pilote == 2, "A doit rejoindre le salon avec le pilote libre mis en évidence.")

	grille.tactile = false
	grille.selection = {}
	grille.choix_pilote(adresse)
	await create_timer(0.8).timeout
	_manette(JOY_BUTTON_DPAD_DOWN)
	var indice: int = grille.pilote_apercu
	_verifier(indice != 2, "Le focus manette doit aussi se déplacer hors mode tactile.")
	for _etape in 2:
		for appui in [true, false]:
			var event := InputEventKey.new()
			event.keycode = KEY_ENTER
			event.pressed = appui
			_envoyer(event)
	_verifier(connexions.size() == 3 and grille.pilote == indice, "Entrée doit toujours valider la carte sur PC.")

	await _essayer_solo_circuits()
	await _essayer_creation()
	grille.queue_free()
	await create_timer(0.5).timeout
	for erreur in erreurs:
		printerr(erreur)
	if erreurs.is_empty():
		print("OK : grille tactile et manette, départ solo, choix du pilote et création des salons Bataille et Course")
	quit(0 if erreurs.is_empty() else 1)


func _karts() -> Control:
	return grille.page.get_node_or_null("SelectionKarts")

func _verifier_apercu(id: String) -> void:
	var image: TextureRect = grille.apercu
	_verifier(image.is_visible_in_tree() and image.texture != null and
		image.texture.resource_path == "res://ui/vitrine/arenes/%s.webp" % id,
		"La vignette doit correspondre à la carte " + id)

func _essayer_solo_circuits() -> void:
	var departs_circuit := []
	grille.jouer_course_solo.connect(func(piste, indice, pseudo): departs_circuit.append([piste, indice, pseudo]))
	grille.accueil()
	_controle("Solo avec bots").pressed.emit()
	await create_timer(0.8).timeout
	_verifier(_controle("Choisir une arène") != null, "Solo doit toujours ouvrir les arènes.")
	_controle("Circuits").pressed.emit()
	await create_timer(0.8).timeout
	var cartes := {"voie_lardon": "La Voie Lardon", "blocus_2": "Le Blocus 2", "googoo": "Circuit GooGoo",
		"hmigo": "Maison de Hmigo", "alpinus": "Club Alpinus", "aleatoire": "Le Grand Tirage", "empire": "Empire Balzamik"}
	for id in cartes:
		var etiquette := _controle(cartes[id])
		_verifier(etiquette != null, "Circuit solo manquant : " + id)
		if not etiquette:
			continue
		var carte := etiquette.get_parent() as Button
		var image := carte.get_child(0) as TextureRect
		_verifier(image and image.texture and image.texture.resource_path.ends_with("/%s.webp" % id),
			"Vignette solo manquante : " + id)
		var partie: Node = load("res://partie/partie.tscn").instantiate()
		partie.serveur = true
		partie.solo = true
		partie.piste_solo = "res://modes/course/%s/%s.tscn" % [id, id]
		root.add_child(partie)
		_verifier(partie.course and partie.course.chemin == partie.piste_solo and partie.has_node("Karts/1"),
			"Impossible de charger et placer le pilote en solo : " + id)
		await process_frame
		partie.free()
		await process_frame
	_controle("Le Grand Tirage").get_parent().pressed.emit()
	_manette(JOY_BUTTON_A)
	_verifier(grille.piste_id == "aleatoire" and grille.selection.mode == "Course", "Le circuit doit précéder le choix du pilote.")
	var indice := 0
	for i in PILOTES.FICHES.size():
		if PILOTES.id(i) == &"aleatoire":
			indice = i
			break
	grille._valider_pilote(indice)
	_verifier(_karts().choisi == 2, "Le kart bleu doit être présélectionné au prochain départ solo.")
	_manette(JOY_BUTTON_A)
	_verifier(departs_circuit == [["aleatoire", indice, grille.pseudo]] and departs.size() == 1,
		"La piste et le pilote Aléatoire ont des sélections indépendantes.")
	grille.occupe = false
	grille._retour_pilotes()
	_verifier(grille.page.has_node("SelectionPilotes"), "Retour du choix du kart au choix du pilote.")
	grille._retour_pilotes()
	_verifier(_controle("Choisir un circuit") != null, "Retour de la sélection du pilote vers les circuits.")
	grille.accueil()
	grille.piste_id = "voie_lardon"


func _essayer_creation() -> void:
	var serveur := TCPServer.new()
	if serveur.listen(0, "127.0.0.1") != OK:
		_verifier(false, "Le serveur HTTP du test doit pouvoir écouter en local.")
		return
	grille.url_annuaire = "http://127.0.0.1:%d/api/salons" % serveur.get_local_port()
	grille.choix_solo = false
	grille.nom_serveur = "Salon de test"
	grille.mot_de_passe = "secret"
	grille.places = 4
	grille.niveau = 2
	grille.objets.pop_back()
	grille.creation()
	await create_timer(.4).timeout
	_verifier(grille.ecran == "creation" and _controle("Bataille") != null, "Bataille à la création.")
	_verifier_apercu("palais")
	_selecteur("Arène").pressed.emit()
	_verifier_apercu("docks")
	_bouton("Créer le serveur").pressed.emit()
	var adresse_bataille := "ws://localhost:45556"
	var bataille := await _recevoir_post(serveur, {"adresse": adresse_bataille, "mode": "Bataille"})
	_verifier(bataille == _payload_attendu("Bataille", 0).merged({"arene": "docks"}),
		"Le POST Bataille doit conserver le slug d’arène et les paramètres du salon : %s" % bataille)
	_verifier(grille.ecran == "pilotes" and grille.adresse_en_attente == adresse_bataille and grille.secret_connexion == "secret",
		"Le POST Bataille doit ouvrir le choix du pilote et transmettre le mot de passe.")

	grille.creation()
	_selecteur("Mode de jeu").pressed.emit()
	_verifier(grille.mode == "Course" and not grille.speedrun, "Mode Course")
	_selecteur("Mode de jeu").pressed.emit()
	_verifier(grille.speedrun, "Mode Speedrun")
	_selecteur("Mode de jeu", "‹").pressed.emit()
	_verifier_apercu("voie_lardon")
	for id in ["blocus_2", "googoo", "hmigo", "alpinus", "aleatoire", "empire"]:
		_selecteur("Circuit").pressed.emit()
		_verifier_apercu(id)
	_verifier(grille.cylindree == 300, "Course propose 300 cc par défaut.")
	for cc in [500, 1000, 300, 500]:
		_selecteur("Cylindrée").pressed.emit()
		_verifier(grille.cylindree == cc, "Cycle des trois cylindrées uniquement : %d" % cc)
	_bouton("Bots et règles").pressed.emit()
	await create_timer(.4).timeout
	_verifier(grille.ecran == "regles" and grille.bouton_fantomes != null, "Règles de Course.")
	grille.bouton_fantomes.pressed.emit()
	_selecteur("Bots", "‹").pressed.emit()
	_manette(JOY_BUTTON_B)
	await create_timer(.4).timeout
	_bouton("Créer le serveur").pressed.emit()
	var salon := {"fantomes": true, "cylindree": 500.0, "adresse": "ws://localhost:45557", "mode": "Course",
		"piste_id": "empire", "arene": "Empire Balzamik", "nom": "Salon de test"}
	var course := await _recevoir_post(serveur, salon)
	_verifier(course == _payload_attendu("Course", 0, "").merged({"rattrapage": true, "fantomes": true, "piste": "empire", "cylindree": 500.0}),
		"Le POST Course doit envoyer le circuit sélectionné et les paramètres du salon : %s" % course)
	_verifier(grille.ecran == "pilotes" and grille.selection == salon and grille.adresse_en_attente == salon.adresse,
		"Le POST Course doit utiliser le salon renvoyé pour le choix du pilote.")
	serveur.stop()


func _bouton(texte: String) -> Button:
	for bouton in grille.page.find_children("*", "Button", true, false):
		if bouton.text.ends_with(texte):
			return bouton
	return null


func _selecteur(titre: String, fleche := "›") -> Button:
	for bouton in grille.page.find_children("*", "Button", true, false):
		if bouton.tooltip_text == titre and bouton.text == fleche:
			return bouton
	return null


func _payload_attendu(mode: String, bots: int, secret := "secret") -> Dictionary:
	var donnees := {"nom": "Salon de test", "mode": mode, "bots": float(bots), "bots_niveau": "difficile", "max": 4.0,
		"pilotes_uniques": false, "objets": Array(grille.objets), "mot_de_passe": secret}
	if mode == "Course":
		donnees.erase("objets")
	return donnees


func _recevoir_post(serveur: TCPServer, salon: Dictionary) -> Dictionary:
	var limite := Time.get_ticks_msec() + 3000
	var client: StreamPeerTCP
	var requete := ""
	while Time.get_ticks_msec() < limite:
		if client == null and serveur.is_connection_available():
			client = serveur.take_connection()
			requete = ""
		if client != null:
			client.poll()
			if client.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				client = null
				continue
			var taille := client.get_available_bytes()
			if taille <= 0:
				await process_frame
				continue
			requete += client.get_utf8_string(taille)
			var fin_entetes := requete.find("\r\n\r\n")
			if fin_entetes >= 0 and requete.length() > fin_entetes + 4:
				var corps := JSON.new()
				if corps.parse(requete.substr(fin_entetes + 4)) == OK and corps.data is Dictionary:
					_verifier(requete.begins_with("POST /api/salons HTTP/1.1"), "Créer doit envoyer un POST à l’annuaire.")
					var reponse := JSON.stringify(salon)
					client.put_data(("HTTP/1.1 201 Created\r\nConnection: close\r\nContent-Type: application/json\r\nContent-Length: %d\r\n\r\n%s"
						% [reponse.to_utf8_buffer().size(), reponse]).to_utf8_buffer())
					while grille.occupe and Time.get_ticks_msec() < limite:
						await process_frame
					return corps.data
		await process_frame
	_verifier(false, "Le POST et la réponse de création doivent aboutir sur le serveur de test.")
	return {}


func _controle(texte: String) -> Control:
	for enfant in grille.page.find_children("*", "Control", true, false):
		if enfant is Label or enfant is Button:
			if enfant.is_visible_in_tree() and enfant.text == texte:
				return enfant
	return null


func _carte(indice: int) -> Button:
	return grille.badges_pris[indice].get_parent()


func _taper(bouton: Button) -> void:
	for appui in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = bouton.get_global_rect().get_center()
		event.pressed = appui
		_envoyer(event)


func _manette(bouton: JoyButton) -> void:
	for appui in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = bouton
		event.pressed = appui
		_envoyer(event)


func _envoyer(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs.append(message)
