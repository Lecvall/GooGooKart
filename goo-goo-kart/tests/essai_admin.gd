extends SceneTree

var echecs := 0

func verifier(condition: bool, texte: String) -> void:
	if not condition:
		echecs += 1
		push_error(texte)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var ancien := OS.get_environment("GOOGOOKART_ADMIN")
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	root.add_child(partie)
	await physics_frame
	await physics_frame
	partie.phase = "en_cours"
	partie._inscrire_kart(-101, "Admin essai", 0)
	var admin = partie.get_node("Admin")
	OS.set_environment("GOOGOOKART_ADMIN", "")
	verifier(not admin.authentifier(42, "secret-essai"), "Admin réseau désactivé sans variable")
	OS.set_environment("GOOGOOKART_ADMIN", "secret-essai")
	verifier(not admin.authentifier(42, ""), "Code absent refusé")
	verifier(not admin.authentifier(42, "faux"), "Code erroné refusé")
	verifier(admin.authentifier(42, "secret-essai"), "Bon code accepté")
	verifier(admin.authentifier(42, ""), "Autorisation conservée pendant la session")
	for i in 5:
		admin.authentifier(43, "faux")
	verifier(not admin.authentifier(43, "secret-essai"), "Blocage après cinq essais")
	partie.serveur = false
	partie.solo = true
	verifier(admin.authentifier(1, ""), "Solo sans code")
	partie.places[1] = 7
	partie.phase = "attente"
	# Un seul pilote, serveur en ligne : accès protégé même en attente.
	partie._depart(-101)
	partie.places.erase(1)
	partie.serveur = true
	partie.solo = false
	partie._inscrire_kart(1, "Admin seul", 0)
	admin.derniers.clear()
	admin.traiter(1, "arbre", "")
	verifier(not partie.get_node("Venerarbre").possede(1), "Sans code, arbre refusé en attente")
	admin.derniers.clear()
	admin.traiter(1, "arbre", "secret-essai")
	var v = partie.get_node("Venerarbre")
	verifier(v.possede(1) and partie.places.size() == 1, "Arbre donné seul en ligne en attente")
	v._physics_process(0.1)
	verifier(v.possede(1), "Charge conservée en attente")
	var controle = load("res://ui/venerarbre_controles.gd").new()
	controle.gestionnaire = v
	root.add_child(controle)
	var activation := InputEventKey.new()
	activation.keycode = KEY_V
	activation.physical_keycode = KEY_V
	activation.pressed = true
	controle._input(activation)
	verifier(v.est_actif(1) and is_equal_approx(v.secondes_restantes(1), 15.0), "V active pour 15 secondes en attente")
	verifier(not admin.executer(1, "arbre"), "Déjà à pied refusé")
	for i in 151:
		v._physics_process(0.1)
	verifier(not v.est_actif(1) and partie.get_node("Karts/1").is_physics_processing(), "Retour au kart après 15 secondes en attente")
	controle.free()
	verifier(admin.executer(1, "bouclier") and admin.executer(1, "recharge"), "Bouclier et recharge en attente")
	var maximum_avant: int = partie.maximum
	partie.maximum = partie.places.size()
	verifier(not admin.executer(1, "ajouter_bot"), "Refuser un ajout au salon complet")
	partie.maximum = maximum_avant
	verifier(admin.executer(1, "ajouter_bot"), "Ajouter un bot en attente")
	verifier(admin.executer(1, "retirer_bot"), "Retirer un bot en attente")
	verifier(partie.places.has(1), "Le retrait conserve l'humain")
	partie.serveur = false
	partie.solo = true
	partie._inscrire_kart(-101, "Admin essai", 0)
	partie.phase = "en_cours"
	verifier(admin.executer(-101, "invincible"), "Activer invincibilité")
	var combat = partie.get_node("Combat")
	combat.blesser(-101, -101, 100, "essai")
	verifier(combat.etats[-101].pv == 100, "Coup sans dégâts")
	var kart = partie.get_node("Karts/-101")
	kart.position.y = -100
	combat._tuer_par_decor(-101, "chute")
	verifier(combat.etats[-101].pv == 100 and kart.position.y > -100, "Chute replace sans perte de PV")
	verifier(admin.executer(-101, "invisible"), "Activer invisibilité")
	verifier(not kart.get_node("Pseudo").visible and not admin.ciblable(-101), "Autre joueur ne voit ni nom ni cible")
	verifier(admin.executer(-101, "invisible") and kart.get_node("Pseudo").visible, "Désactivation restitue le rendu")
	admin.reinitialiser()
	verifier(admin.executer(-101, "arbre"), "Charge arbre accordée")
	var arbre = partie.get_node("Venerarbre")
	verifier(arbre.possede(-101), "Une charge disponible")
	arbre.activer(-101)
	verifier(arbre.est_actif(-101) and not arbre.possede(-101), "Activation consomme la charge comme V")
	verifier(admin.executer(-101, "bouclier"), "Objet accordé")
	verifier(partie.get_node("Combat").etats[-101].arme == "Bouclier", "Bouclier présent")
	var pouvoirs = partie.get_node("Pouvoirs")
	pouvoirs.recharge[-101] = Time.get_ticks_msec() + 60000
	# Le RPC de fiche vise un joueur réel ; vérifie la recharge avec son identifiant local.
	pouvoirs.pilotes[1] = "googoo"
	pouvoirs.prochain[1] = "googoo"
	partie.get_node("Combat").etats[1].pv = 100
	verifier(admin.executer(1, "recharge") and pouvoirs.secondes_recharge(1) == 0, "Recharge immédiate")
	partie.process_mode = Node.PROCESS_MODE_DISABLED
	partie.places[1] = 0
	var hud = load("res://ui/hud.tscn").instantiate()
	hud.partie = partie
	root.add_child(hud)
	var panneau: Control
	for enfant in hud.get_node("Interface").get_children():
		if enfant.get_script() == load("res://ui/hud/admin.gd"):
			panneau = enfant
	verifier(panneau != null and not panneau.visible, "Panneau initialement caché")
	var touche := InputEventKey.new()
	touche.keycode = KEY_F10
	touche.pressed = true
	touche.ctrl_pressed = true
	touche.shift_pressed = true
	panneau._input(touche)
	verifier(panneau.visible, "Ctrl Maj F10 ouvre le panneau")
	await process_frame
	await process_frame
	verifier(panneau.vue.size.y > 100, "Le contenu possède une hauteur visible après ouverture")
	verifier(panneau.boutons.size() == 7, "Les sept actions solo sont construites")
	await capturer("solo", panneau)
	verifier(admin.executer(1, "invincible") and admin.executer(1, "invisible"), "Bascules personnelles")
	panneau.actualiser_actions()
	panneau.vue.scroll_vertical = 10000
	await capturer("bascules_actives", panneau)
	admin.oublier(1)
	verifier(not admin.protege(1) and admin.ciblable(1), "Déconnexion efface les modes")
	for mode in ["bataille", "course"]:
		partie.course = Node.new() if mode == "course" else null
		for phase in ["attente", "en_cours"]:
			partie.phase = phase
			panneau.actualiser_actions()
			verifier(panneau.boutons.arbre.disabled == false, "Disponibilité arbre " + mode + phase)
			verifier(panneau.boutons.bouclier.disabled == false, "Disponibilité bouclier " + mode + phase)
		if partie.course:
			partie.course.free()
			partie.course = null
	partie.phase = "attente"
	partie.serveur = true
	admin.autorises.erase(1)
	OS.set_environment("GOOGOOKART_ADMIN", "")
	admin.publier_statut(1)
	verifier(panneau.message.text == "Admin désactivé sur ce serveur", "Serveur sans secret explicite")
	await capturer("sans_secret", panneau)
	OS.set_environment("GOOGOOKART_ADMIN", "secret-essai")
	admin.publier_statut(1)
	verifier(panneau.code.is_inside_tree() and panneau.code.has_focus(), "Champ de code focalisé")
	await capturer("avec_secret_avant", panneau)
	admin.derniers.clear()
	admin.traiter(1, "", "incorrect")
	verifier(panneau.message.text.contains("refusé"), "Refus visible")
	await capturer("avec_secret_refus", panneau)
	admin.derniers.clear()
	admin.traiter(1, "", "secret-essai")
	verifier(admin.valide and panneau.boutons.size() == 7, "Actions après authentification")
	await capturer("avec_secret_apres", panneau)
	var echap := InputEventKey.new()
	echap.keycode = KEY_ESCAPE
	echap.pressed = true
	panneau._input(echap)
	verifier(not panneau.visible, "Échap ferme le panneau")
	panneau.ouvrir()
	var retour := InputEventJoypadButton.new()
	retour.button_index = JOY_BUTTON_B
	retour.pressed = true
	panneau._input(retour)
	verifier(not panneau.visible, "B ferme le panneau")
	panneau.hide()
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	tap.position = hud.get_node("Interface/Chrono").get_global_rect().get_center()
	for i in 5:
		panneau._input(tap)
	verifier(panneau.visible, "Cinq taps sur le chrono ouvrent le panneau")
	verifier(not admin.executer(-101, "inconnue"), "Catalogue fermé côté serveur")
	partie.hud = hud
	admin.annonce("Admin essai : commande")
	verifier(hud.fil.has("Admin essai : commande"), "Transparence dans le fil")
	partie.hud = null
	hud.free()
	# Vraie piste : pouvoirs et bots sans restriction de mode ou de phase.
	partie.serveur = true
	partie._depart(-101)
	# La caméra de spectateur est hors du périmètre de cet essai serveur.
	for enfant in partie.get_node("Karts/1").get_children():
		if enfant is Camera3D:
			enfant.free()
	v.reinitialiser()
	partie.process_mode = Node.PROCESS_MODE_INHERIT
	partie.set_physics_process(false)
	v.set_physics_process(false)
	partie.charger_course(load("res://modes/course/course.gd").PISTE_TEST)
	await physics_frame
	await physics_frame
	for phase in ["attente", "depart", "en_cours", "scores"]:
		partie.phase = phase
		var point: Marker3D = partie.course.piste.grille[partie.places[1]]
		partie.get_node("Karts/1").global_transform = point.global_transform
		verifier(admin.executer(1, "arbre"), "Charge arbre Course " + phase)
		v.demander_activation()
		verifier(v.est_actif(1), "Activation arbre Course " + phase)
		v._physics_process(0.1)
		verifier(v.est_actif(1), "Transformation conservée Course " + phase)
		v.terminer(1)
		verifier(admin.executer(1, "bouclier") and admin.executer(1, "recharge"), "Bouclier/recharge Course " + phase)
		verifier(admin.executer(1, "ajouter_bot"), "Ajout bot Course " + phase)
		var bot: int = partie._bots()[0]
		if phase in ["depart", "en_cours"]:
			verifier(partie.course.pilotes.has(bot), "Bot inscrit au classement en cours")
		partie.get_node("Karts/" + str(bot)).commandes.lire(0.016)
		verifier(admin.executer(1, "retirer_bot"), "Retrait bot Course " + phase)
	OS.set_environment("GOOGOOKART_ADMIN", ancien)
	partie.free()
	await process_frame
	await process_frame
	print("Essai admin : %d échec(s)" % echecs)
	quit(0 if echecs == 0 else 1)

func capturer(nom: String, panneau: Control) -> void:
	await process_frame
	await process_frame
	verifier(panneau.vue.size.y > 100, "Contenu visible : " + nom)
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var dossier := "/tmp/claude-1000/s/649980178419/scratchpad/rendus/admin"
	DirAccess.make_dir_recursive_absolute(dossier)
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))
