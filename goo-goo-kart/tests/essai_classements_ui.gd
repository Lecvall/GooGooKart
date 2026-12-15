extends SceneTree
## Rendu, géométrie et véritables événements du viewport ; annuaire local via le lanceur Python.
const LONG := "WWWWWWWWWWWWWWWWWWWWWWWW"
var menu: Control
var erreurs := 0
var controles := 0
var dossier := OS.get_environment("GGK_UI_CAPTURES")
var avant := not OS.get_environment("GGK_UI_AVANT").is_empty()

func _initialize() -> void:
	essayer.call_deferred()

func verifier(ok: bool, detail: String) -> void:
	controles += 1
	if not ok:
		erreurs += 1
		printerr("ÉCHEC : ", detail)

func attendre() -> void:
	await create_timer(0.9).timeout
	await process_frame
	await process_frame

func photo(nom: String) -> void:
	if dossier.is_empty():
		return
	await RenderingServer.frame_post_draw
	verifier(root.get_texture().get_image().save_png(dossier.path_join(nom + ".png")) == OK, "Capture " + nom)

func bouton(prefixe: String) -> Button:
	for b: Button in menu.page.find_children("*", "Button", true, false):
		if b.text.contains(prefixe):
			return b
	return null

func libelle(prefixe: String) -> Label:
	for l: Label in menu.page.find_children("*", "Label", true, false):
		if l.text.begins_with(prefixe):
			return l
	return null

func cliquer(b: Button) -> void:
	verifier(b != null and not b.disabled, "Bouton disponible")
	if not b:
		return
	var point := b.get_global_rect().get_center()
	var mouvement := InputEventMouseMotion.new()
	mouvement.position = point
	root.push_input(mouvement, true)
	for presse in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = point
		ev.pressed = presse
		root.push_input(ev, true)
		await process_frame

func geometrie(etat: String) -> void:
	var progression := libelle("Défi or indisponible" if menu.pseudo == "Indisponible" else ("Bot or battu :" if root.get_node("Compte").connecte() else "Invité : progression non sauvegardée"))
	verifier(progression != null, etat + " : réponse progression reçue")
	if not progression:
		return
	var rect := progression.get_global_rect()
	var collisions := []
	for n: Control in menu.page.find_children("*", "Control", true, false):
		if n == progression or not n.is_visible_in_tree() or not (n is Button or n is Label):
			continue
		if rect.intersects(n.get_global_rect()):
			collisions.append(n.text)
	if avant:
		print("AVANT ", etat, " : chevauchements ", collisions)
	else:
		verifier(collisions.is_empty(), etat + " : progression séparée de tous les textes et boutons " + str(collisions))
		verifier(root.get_visible_rect().encloses(rect), etat + " : progression dans la fenêtre")
		verifier(progression.get_visible_line_count() == progression.get_line_count(), etat + " : texte complet")
		verifier(rect.end.y <= bouton("Retour").get_global_rect().position.y, etat + " : barre d’actions dégagée")
		verifier(progression.get_parent().get_global_rect().encloses(rect), etat + " : progression dans son cartouche")
		var titre: Rect2 = menu.nom_carte.get_global_rect()
		var identite := bouton("Pseudo verrouillé" if root.get_node("Compte").connecte() else "Changer de pseudo")
		verifier(not titre.intersects(identite.get_global_rect()), etat + " : circuit et pseudo séparés")
		var cellules: Array = menu.page.find_children("*", "Label", true, false)
		for i in cellules.size():
			var a: Label = cellules[i]
			if not a.is_visible_in_tree() or a.text.is_empty():
				continue
			verifier(root.get_visible_rect().encloses(a.get_global_rect()), etat + " : libellé dans la fenêtre " + a.text)
			for j in range(i + 1, cellules.size()):
				var b: Label = cellules[j]
				if b.is_visible_in_tree() and not b.text.is_empty():
					verifier(not a.get_global_rect().intersects(b.get_global_rect()), etat + " : textes séparés " + a.text + " / " + b.text)

func essayer() -> void:
	menu = load("res://ui/grille_depart.gd").new()
	menu.url_annuaire = OS.get_environment("GGK_UI_URL")
	root.get_node("Compte").url_api = menu.url_annuaire.trim_suffix("/salons")
	menu.tactile = false
	root.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await menu.vitrine.prete
	for taille in [Vector2i(1152,648), Vector2i(800,600), Vector2i(640,360)]:
		root.size = taille
		await process_frame
		for pseudo in ["Sans bot", "Camille", LONG, "Indisponible"]:
			await root.get_node("Compte").connexion(pseudo, "MotDePasseLocal12")
			await process_frame
			menu.pseudo = pseudo
			menu.fantomes = pseudo != "Sans bot"
			menu.classements()
			await attendre()
			var etat := "%dx%d-%s" % [taille.x, taille.y, {"Sans bot":"sans-or", "Camille":"or", LONG:"or-debloque-noms-longs", "Indisponible":"indisponible"}[pseudo]]
			geometrie(etat)
			await photo(etat)
	if not avant:
		await actions()
	menu.queue_free()
	await process_frame
	if not avant:
		await autres_classements()
	print("CLASSEMENTS UI %s : %d contrôles, %d erreurs" % ["OK" if not erreurs else "ÉCHEC", controles, erreurs])
	quit(1 if erreurs else 0)

func actions() -> void:
	# Petite fenêtre : changer le circuit, la classe, le pseudo, revenir et lancer.
	menu.pseudo = LONG
	menu.classements()
	await attendre()
	await cliquer(bouton("La Voie Lardon"))
	await attendre()
	verifier(menu.piste_id == "blocus_2", "Clic : circuit suivant")
	await cliquer(bouton("300cc"))
	await attendre()
	verifier(menu.cylindree == 500, "Clic : cylindrée suivante")
	await root.get_node("Compte").deconnexion()
	await attendre()
	await cliquer(bouton("Changer de pseudo"))
	await create_timer(0.3).timeout
	verifier(menu.modal != null, "Clic : ouverture pseudo")
	var champ: LineEdit = root.gui_get_focus_owner()
	champ.text = "Camille"
	var valider: Button
	for b: Button in menu.modal.find_children("*", "Button", true, false):
		if b.text.contains("Valider"):
			valider = b
	await cliquer(valider)
	await attendre()
	verifier(menu.pseudo == "Camille" and not menu.modal, "Clic : validation pseudo")
	await cliquer(bouton("Retour"))
	await attendre()
	verifier(menu.ecran == "accueil", "Clic : retour accueil")
	await cliquer(bouton("Classements"))
	await attendre()
	verifier(menu.ecran == "classements", "Clic : rouvrir classements")
	# Vérifier aussi la navigation manette entre le sélecteur et l’action du pseudo.
	for action in ["ui_left", "ui_down", "ui_down"]:
		for presse in [true, false]:
			var ev := InputEventAction.new()
			ev.action = action
			ev.pressed = presse
			root.push_input(ev, true)
	verifier(root.gui_get_focus_owner() == bouton("Changer de pseudo"), "Navigation : accès pseudo")
	menu.piste_id = "googoo"
	menu.classements()
	await attendre()
	var departs := []
	menu.rejoindre.connect(func(adresse, pseudo): departs.append([adresse, pseudo]))
	await cliquer(bouton("Contre-la-montre"))
	await create_timer(1.0).timeout
	verifier(departs == [["ws://127.0.0.1:19999", "Camille"]], "Clic : contre-la-montre prêt et connexion émise")

func autres_classements() -> void:
	# Même scène et même code d’affichage qu’en partie, sans rouler ni publier de temps.
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.solo = true
	partie.maximum = 1
	partie.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(partie)
	await process_frame
	var hud: CanvasLayer = partie.hud
	hud.set_process(false)
	# Isoler les tableaux réels : les autres modules du HUD évoluent en parallèle.
	for enfant in hud.get_node("Interface").get_children():
		if enfant is CanvasItem and enfant != hud.get_node("%Tableau"):
			enfant.process_mode = Node.PROCESS_MODE_DISABLED
			enfant.hide()
	var kart: Node3D = partie.get_node("Karts/1")
	var camera := Camera3D.new()
	partie.add_child(camera)
	camera.current = true
	camera.position = kart.to_global(Vector3(3, 2, -5))
	camera.look_at(kart.global_position + Vector3.UP * 0.6)
	partie.phase = "scores"
	var affichage = load("res://modes/course/affichage.gd")
	for taille in [Vector2i(1152,648), Vector2i(640,360)]:
		root.size = taille
		await process_frame
		for or_actif in [false, true]:
			var lignes := [
				{"id":1, "pseudo":LONG, "temps":104456, "meilleur":34098, "points":10, "tour":3, "porte":0, "bot_or":false},
				{"id":-1, "pseudo":"Bot or" if or_actif else "Bot Rémy Gerbe-bille", "temps":108456, "meilleur":35098, "points":8, "tour":3, "porte":0, "bot_or":or_actif}]
			partie.course.speedrun = false
			partie.course.lignes = lignes
			partie.resultat = {"lignes":lignes}
			hud.tableau_final_affiche = false
			affichage.actualiser(hud, partie, {"alerte":""})
			await process_frame
			await process_frame
			var nom := "fin-course-%dx%d-%s" % [taille.x, taille.y, "or" if or_actif else "sans-or"]
			verifier_tableau(hud, nom)
			var grille: GridContainer = hud.get_node("%Lignes")
			verifier(grille.get_child(11).get_theme_color("font_color") == (Color.GOLD if or_actif else Color.WHITE), nom + " : couleur du bot")
			await photo(nom)
		# Speedrun solo : le top 10 ne contient que les joueurs humains.
		partie.course.speedrun = true
		partie.course.lignes.resize(1)
		partie.resultat.lignes = partie.course.lignes
		var top := []
		for i in 10:
			top.append({"rang":i + 1, "pseudo":LONG + str(i), "pilote":"remy", "temps":104456, "meilleur":34098})
		partie.course.bilan = {"record":true, "rang":3, "temps":104456, "meilleur":34098, "top":top, "personnel":{"pseudo":LONG + "2"}}
		hud.tableau_final_affiche = false
		affichage.actualiser(hud, partie, {"alerte":""})
		await process_frame
		await process_frame
		var nom := "fin-speedrun-%dx%d-noms-longs" % [taille.x, taille.y]
		verifier_tableau(hud, nom)
		await photo(nom)
	for lecteur in root.find_children("*", "AudioStreamPlayer", true, false) + root.find_children("*", "AudioStreamPlayer3D", true, false):
		lecteur.stop()
		lecteur.stream = null
	await create_timer(.15).timeout
	partie.queue_free()
	await process_frame
	await process_frame

func verifier_tableau(hud: CanvasLayer, nom: String) -> void:
	var tableau: Control = hud.get_node("%Tableau/Panneau")
	verifier(tableau.is_visible_in_tree() and root.get_visible_rect().encloses(tableau.get_global_rect()), nom + " : tableau dans la fenêtre")
	var labels := tableau.find_children("*", "Label", true, false)
	for i in labels.size():
		var a: Label = labels[i]
		verifier(tableau.get_global_rect().encloses(a.get_global_rect()), nom + " : cellule dans le tableau")
		for j in range(i + 1, labels.size()):
			var b: Label = labels[j]
			verifier(not a.get_global_rect().intersects(b.get_global_rect()), nom + " : cellules séparées")
