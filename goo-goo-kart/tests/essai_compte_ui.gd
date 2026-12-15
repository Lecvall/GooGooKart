extends SceneTree
## Serveur exclusivement local, données et captures temporaires fournies par le lanceur.
var compte: Node
var menu: Control
var erreurs := 0
var controles := 0
var dossier := OS.get_environment("GGK_COMPTE_CAPTURES")

func _initialize() -> void:
	essayer.call_deferred()

func verifier(ok: bool, texte: String) -> void:
	controles += 1
	if not ok:
		erreurs += 1
		printerr("ÉCHEC COMPTE : ", texte)

func pause() -> void:
	await create_timer(.8).timeout
	await process_frame

func bouton(racine: Node, texte: String) -> Button:
	for b: Button in racine.find_children("*", "Button", true, false):
		if b.text.contains(texte):
			return b
	return null

func libelle(texte: String) -> Label:
	for l: Label in menu.page.find_children("*", "Label", true, false):
		if l.text.contains(texte):
			return l
	return null

func clic(b: Button) -> void:
	verifier(b != null, "Bouton disponible")
	if not b:
		return
	var point := b.get_global_rect().get_center()
	for presse in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = point
		ev.pressed = presse
		root.push_input(ev, true)
		await process_frame

func action(nom: String) -> void:
	for presse in [true, false]:
		var ev := InputEventAction.new()
		ev.action = nom
		ev.pressed = presse
		root.push_input(ev, true)

func pad(index: JoyButton) -> void:
	for presse in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = index
		ev.pressed = presse
		root.push_input(ev, true)

func photo(nom: String) -> void:
	if dossier.is_empty():
		return
	await RenderingServer.frame_post_draw
	verifier(root.get_texture().get_image().save_png(dossier.path_join(nom + ".png")) == OK, "Capture " + nom)

func essayer() -> void:
	root.get_node("Compte").free()
	compte = load("res://core/compte.gd").new()
	compte.name = "Compte"
	compte.url_api = OS.get_environment("GGK_COMPTE_URL")
	root.add_child(compte)
	var mode := OS.get_environment("GGK_COMPTE_MODE")
	if mode != "ui":
		await persistance(mode)
		fin()
		return
	await securite()
	root.size = Vector2i(1152,648)
	menu = load("res://ui/grille_depart.gd").new()
	menu.url_annuaire = compte.url_api + "/salons"
	root.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await menu.vitrine.prete
	await pause()
	verifier(not compte.connecte(), "Invité immédiat")
	verifier(libelle("chronos Speedrun et progression\nBot or non sauvegardés") != null, "Avertissement avant jeu")
	var notice := libelle("Compte facultatif")
	verifier(notice.size.x <= 424 and notice.get_line_count() >= 3, "Avertissement replié dans son panneau")
	verifier(notice.get_visible_line_count() == notice.get_line_count(), "Toutes les lignes d'avertissement visibles : " + str([notice.size, notice.get_line_count(), notice.get_visible_line_count()]))
	await photo("accueil-invite")
	await clic(bouton(menu.page, "Classements"))
	await pause()
	verifier(libelle("Classement public") != null, "Classement public invité")
	verifier(libelle("Record personnel   00") == null, "Aucun record attribué au pseudo local")
	verifier(libelle("Invité : progression non sauvegardée") != null, "Aucune ancienne progression invitée")
	await clic(bouton(menu.page, "Connexion / Inscription"))
	await pause()
	var p: Control = menu.modal
	verifier(root.gui_get_focus_owner() == p.champ_pseudo, "Focus pseudo")
	action("ui_down")
	verifier(root.gui_get_focus_owner() == p.champ_secret, "Clavier : pseudo vers mot de passe")
	pad(JOY_BUTTON_B)
	verifier(menu.modal == null, "Manette B ferme le formulaire")
	await pause()
	await clic(bouton(menu.page, "Connexion / Inscription"))
	await pause()
	p = menu.modal
	p.champ_pseudo.text = "ab"
	p.champ_secret.text = "court"
	p._soumettre()
	await pause()
	verifier(not compte.connecte() and p.message.text.contains("3 à 24"), "Validation locale explicite")
	verifier(p.champ_secret.text.is_empty(), "Champ secret effacé après tentative")
	p.champ_pseudo.text = "Erreur"
	p.champ_secret.text = "MotDePasseLocal12"
	p._soumettre()
	await pause()
	verifier(p.message.text == "Pseudo ou mot de passe incorrect.", "Erreur HTTP française affichée")
	await clic(bouton(p, "Créer un compte"))
	await pause()
	p.champ_pseudo.text = "  Camille  "
	p.champ_secret.text = "MotDePasseLocal12"
	p._soumettre()
	await pause()
	verifier(compte.connecte() and compte.pseudo == "Camille", "Inscription et pseudo normalisé")
	verifier(bouton(p, "Se déconnecter") != null, "Déconnexion accessible")
	await photo("compte-connecte")
	await clic(bouton(p, "Retour au jeu"))
	await pause()
	verifier(menu.pseudo == "Camille", "Identité du compte dans le menu")
	verifier(libelle("Record personnel   00:25.000") != null, "Référence personnelle authentifiée")
	menu.cylindree = 1000
	menu.classements()
	await pause()
	verifier(libelle("Bronze · Argent · Or : repères") != null, "Ajout local Bot or conservé")
	await photo("classement-connecte-bot-or")
	menu.liste()
	menu.requete.cancel_request()
	verifier(not menu.champ_pseudo.editable and menu.champ_pseudo.text == "Camille", "Pseudo connecté verrouillé")
	menu._memoriser("Imposteur")
	verifier(menu.pseudo == "Camille", "Pas de modification du pseudo connecté")
	menu.choix_solo = true
	menu.selection = {}
	menu.choix_pilote()
	verifier(libelle("Solo : chronos et progression Bot or non sauvegardés") != null, "Avertissement solo même connecté")
	menu.accueil()
	await pause()
	await clic(bouton(menu.page, "Mon compte"))
	await pause()
	await clic(bouton(menu.modal, "Se déconnecter"))
	await pause()
	verifier(not compte.connecte() and compte.pseudo.is_empty() and menu.pseudo == "Pilote", "Déconnexion sans ancien pseudo")
	verifier(not FileAccess.file_exists(compte._fichier()), "Jeton supprimé à la déconnexion")
	pad(JOY_BUTTON_B)
	await pause()
	# Rendu réel et défilement dans trois tailles, dont le portrait mobile.
	for taille in [Vector2i(1152,648), Vector2i(640,360), Vector2i(390,844)]:
		root.size = taille
		await process_frame
		menu.ouvrir_compte()
		await pause()
		p = menu.modal
		verifier(root.get_visible_rect().encloses(p.panneau.get_global_rect()), "Formulaire dans la fenêtre " + str(taille))
		verifier(p.champ_pseudo.size.x >= 300 and p.champ_pseudo.size.y >= 48, "Champs lisibles " + str(taille))
		await photo("connexion-%dx%d" % [taille.x, taille.y])
		var invite := bouton(p, "Continuer en invité")
		invite.grab_focus()
		await pause()
		verifier(p.vue.get_global_rect().has_point(invite.get_global_rect().get_center()), "Défilement et invité accessible " + str(taille))
		pad(JOY_BUTTON_A)
		verifier(menu.modal == null, "Manette A continue en invité")
		await pause()
	verifier(await compte.connexion("Camille", "MotDePasseLocal12"), "Reconnexion avant expiration")
	compte._jeton = "reseau"
	verifier((await compte.ticket()).is_empty() and compte.connecte(), "Erreur réseau : ticket vide et session conservée")
	compte._jeton = "expire"
	verifier((await compte.ticket()).is_empty() and not compte.connecte(), "Expiration serveur : ticket vide et compte effacé")
	verifier(not FileAccess.file_exists(compte._fichier()) and menu.pseudo == "Pilote", "Expiration sans ancienne identité")
	await pause()
	await photo("session-expiree")
	# Restauration incertaine : aucun départ silencieux en invité.
	compte.restauration = "hors_ligne"
	menu.choix_solo = true
	menu.selection = {}
	menu.choix_pilote()
	menu._valider_pilote(0)
	verifier(menu.modal != null and not menu.occupe, "Départ suspendu pour choix hors ligne explicite")
	await pause()
	await clic(bouton(menu.modal, "Jouer hors ligne"))
	await pause()
	verifier(compte.restauration == "terminee", "Choix hors ligne résout la restauration")
	menu.occupe = false
	menu.queue_free()
	await process_frame
	fin()

func securite() -> void:
	for url in ["https://googookart.davidtom.ovh/api", "http://127.0.0.1:1234/api", "http://localhost/api", "http://[::1]:123/api"]:
		verifier(compte.hote_autorise(url), "Hôte autorisé " + url)
	for url in ["http://googookart.davidtom.ovh/api", "https://googookart.davidtom.ovh.evil/api", "https://evil@googookart.davidtom.ovh/api", "https://googookart.davidtom.ovh:444/api", "http://127.0.0.1.evil/api", "https://evil/api"]:
		verifier(not compte.hote_autorise(url), "Hôte refusé " + url)
	var base: String = compte.url_api
	compte.url_api = "https://evil.invalid/api"
	verifier(not await compte.connexion("Camille", "MotDePasseLocal12"), "Refus avant émission des secrets")
	compte.url_api = base
	var redirection: Dictionary = await compte.demander("/redirection")
	verifier(not redirection.ok and redirection.code == 302, "Redirection refusée")
	verifier(await compte.attendre_restauration(), "Invité certain immédiatement déterminé")

func persistance(mode: String) -> void:
	if mode == "connexion":
		verifier(await compte.connexion("Camille", "MotDePasseLocal12"), "Connexion native persistante")
		verifier(FileAccess.file_exists(compte._fichier()), "Fichier session créé")
		var chemin: String = ProjectSettings.globalize_path(compte._fichier())
		verifier((FileAccess.get_unix_permissions(chemin) & 511) == 384, "Fichier mode 0600")
		verifier((FileAccess.get_unix_permissions(chemin.get_base_dir()) & 511) == 448, "Dossier mode 0700")
	else:
		verifier(compte.restauration == "verification", "Restauration visible dès démarrage")
		var determine: bool = await compte.attendre_restauration()
		if mode == "hors_ligne":
			verifier(not determine and compte.restauration == "hors_ligne", "Panne réseau : session non résolue")
			verifier(FileAccess.file_exists(compte._fichier()), "Session conservée après panne")
			compte.jouer_hors_ligne()
			verifier(await compte.attendre_restauration() and not compte.connecte(), "Choix invité hors ligne explicite")
		elif mode == "revoquee":
			verifier(determine and not compte.connecte(), "401 : session invitée certaine")
			verifier(not FileAccess.file_exists(compte._fichier()), "401 : fichier effacé")
		else:
			verifier(determine and compte.connecte() and compte.pseudo == "Camille", "Session restaurée après redémarrage")
			verifier(not (await compte.ticket()).is_empty(), "Ticket authentifié")
			if mode == "deconnexion":
				verifier(await compte.deconnexion(), "Révocation à la déconnexion")
				verifier(not FileAccess.file_exists(compte._fichier()), "Suppression stockage après déconnexion")

func fin() -> void:
	print("COMPTE UI %s : %d contrôles, %d erreurs" % ["OK" if not erreurs else "ÉCHEC", controles, erreurs])
	quit(1 if erreurs else 0)
