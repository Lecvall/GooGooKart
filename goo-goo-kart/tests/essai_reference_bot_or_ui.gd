extends "res://tests/essai_classements_ui.gd"
## Réutilise les vrais clics, captures et contrôles de collision du menu existant.
const REFERENCE := preload("res://ui/reference_bot_or.gd")
const ATTENDUS := {"googoo":20925, "alpinus":41410, "blocus_2":38349, "voie_lardon":32949, "hmigo":39323}
var cas := 0

func essayer() -> void:
	verifier_insertion()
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
		menu.piste_id = "googoo"
		for pseudo in ["Premier", "Milieu", "Dixieme", "Dernier", "Egalite", "Vide", "Hors top", LONG, "Indisponible"]:
			await rendre(pseudo, 1000, "%dx%d-%s" % [taille.x, taille.y, "noms-longs" if pseudo == LONG else pseudo.to_lower().replace(" ", "-")])
		for cc in [300, 500]:
			await rendre("Egalite", cc, "%dx%d-%dcc" % [taille.x, taille.y, cc])
	root.size = Vector2i(1152,648)
	await process_frame
	for piste: String in ATTENDUS:
		menu.piste_id = piste
		await rendre("Egalite", 1000, "circuit-" + piste)
	root.size = Vector2i(640,360)
	await process_frame
	await navigation_reference()
	menu.queue_free()
	await process_frame
	print("BOT OR UI %s : %d cas, %d contrôles, %d erreurs" % ["OK" if not erreurs else "ÉCHEC", cas, controles, erreurs])
	quit(1 if erreurs else 0)

func verifier_insertion() -> void:
	for piste: String in ATTENDUS:
		verifier(REFERENCE.temps(piste, 1000) == ATTENDUS[piste], piste + " : référence documentée")
		for cc in [300, 500]:
			verifier(REFERENCE.temps(piste, cc) == 0, piste + " : pas de bot en %dcc" % cc)
	verifier(REFERENCE.temps("inconnue", 1000) == 0, "Pas de référence inventée")
	for temps_humains in [[], [21], [19], [20], [19,20,20,21], [10,11,12,13,14,15,16,17,18,19], [21,22,23,24,25,26,27,28,29,30]]:
		var top := []
		for i in temps_humains.size():
			top.append({"rang": i + 1, "temps": temps_humains[i], "pseudo": str(i)})
		var copie := top.duplicate(true)
		var lignes := REFERENCE.lignes(top, 20)
		verifier(top == copie, "Insertion sans mutation des records")
		verifier(lignes.size() == top.size() + 1, "Tous les humains préservés plus une référence")
		var humains := []
		var trouve := false
		for ligne: Dictionary in lignes:
			if ligne.has("humain"):
				humains.append(ligne.humain)
				verifier(int(ligne.humain.temps) > 20 if trouve else int(ligne.humain.temps) <= 20, "Bot après tous les ex æquo et avant les plus lents")
			else:
				verifier(not trouve and not ligne.has("rang"), "Une référence sans rang humain")
				trouve = true
				verifier(ligne.egalite == temps_humains.has(20), "Égalité signalée")
				verifier(ligne.hors_top == (temps_humains.size() == 10 and temps_humains[-1] < 20), "Bot hors top 10 signalé")
		verifier(humains == copie, "Ordre et rangs humains identiques")
		verifier(REFERENCE.lignes(top, 0).size() == top.size(), "Aucun ajout sans référence")

func rendre(pseudo: String, cc: int, nom: String) -> void:
	await root.get_node("Compte").connexion(pseudo, "MotDePasseLocal12")
	await process_frame
	menu.pseudo = pseudo
	menu.cylindree = cc
	menu.classements()
	await attendre()
	cas += 1
	geometrie(nom)
	var bot := libelle("Bot or")
	# La progression commence aussi par Bot or : chercher la cellule exacte.
	bot = null
	for label: Label in menu.page.find_children("*", "Label", true, false):
		if label.text == "Bot or":
			bot = label
	if cc != 1000:
		verifier(bot == null, nom + " : pas de ligne Bot or")
		verifier(libelle("Bronze · Argent · Or : repères") == null, nom + " : pas de légende en 300/500")
	else:
		verifier(bot != null, nom + " : ligne Bot or présente")
		if bot:
			verifier_ligne(bot, pseudo, nom)
		var ecart := libelle("Hors top 10 · ") if pseudo == "Hors top" else null
		if pseudo == "Hors top":
			verifier(ecart != null and ecart.text.contains("00:06.000"), nom + " : écart personnel hors top")
		elif pseudo in ["Egalite", LONG]:
			verifier(libelle("À égalité avec le Bot or") != null, nom + " : égalité personnelle explicite")
		elif pseudo == "Dernier":
			verifier(libelle("Bot or battu de 00:01.500") != null, nom + " : écart personnel négatif")
		elif pseudo == "Premier":
			verifier(libelle("Retard sur le Bot or : 00:01.500") != null, nom + " : écart personnel positif")
		elif pseudo == "Vide":
			verifier(libelle("Aucun temps humain") != null, nom + " : vide explicite et référence conservée")
	await photo(nom)

func verifier_ligne(bot: Label, pseudo: String, nom: String) -> void:
	var labels := bot.get_parent().find_children("*", "Label", false, false)
	var ligne := []
	var rangs := []
	var joueurs := 0
	var avant_bot := 0
	for label: Label in labels:
		if is_equal_approx(label.position.y, bot.position.y):
			ligne.append(label.text)
		if is_equal_approx(label.position.x, 22) and label.text.is_valid_int():
			rangs.append(int(label.text))
			joueurs += 1
			if label.position.y < bot.position.y:
				avant_bot += 1
	verifier(ligne.size() == 6 and ligne[0] == "—", nom + " : six cellules, sans rang humain")
	verifier(ligne.has(load("res://modes/course/affichage.gd").temps(ATTENDUS[menu.piste_id])), nom + " : total de course exact")
	verifier(bot.get_theme_color("font_color") == Color.GOLD, nom + " : couleur dorée")
	verifier(joueurs == (0 if pseudo in ["Vide", "Indisponible"] else 10), nom + " : dix places humaines préservées")
	var attendu: int = {"Premier":0, "Milieu":5, "Dixieme":9, "Dernier":10, "Hors top":10, "Vide":0, "Indisponible":0}.get(pseudo, 6)
	verifier(avant_bot == attendu, nom + " : position de référence attendue " + str(attendu))
	if pseudo in ["Egalite", LONG]:
		verifier(ligne.has("Ex æquo"), nom + " : égalité explicite sur la ligne dorée")
		verifier(rangs == [1,2,3,4,4,4,7,8,9,10], nom + " : rangs humains ex æquo préservés")
	elif pseudo in ["Dernier", "Hors top"]:
		verifier(ligne.has("Hors top 10"), nom + " : référence après les dix humains explicite")

func navigation_reference() -> void:
	menu.piste_id = "googoo"
	menu.pseudo = "Egalite"
	menu.cylindree = 500
	menu.classements()
	await attendre()
	await cliquer(bouton("500cc"))
	await attendre()
	verifier(menu.cylindree == 1000 and libelle("Bronze · Argent · Or : repères") != null, "Navigation : 500 vers 1000 affiche référence")
	await cliquer(bouton("Circuit GooGoo"))
	await attendre()
	verifier(menu.piste_id == "hmigo", "Navigation : changer de circuit en 1000")
	var reference: int = ATTENDUS.hmigo
	var chrono: String = load("res://modes/course/affichage.gd").temps(reference)
	verifier(libelle(chrono) != null, "Navigation : référence actualisée au circuit")
	await cliquer(bouton("1000cc"))
	await attendre()
	verifier(menu.cylindree == 300 and libelle("Bronze · Argent · Or : repères") == null, "Navigation : 1000 vers 300 retire référence")
	await root.get_node("Compte").deconnexion()
	await attendre()
	await cliquer(bouton("Changer de pseudo"))
	await create_timer(.2).timeout
	verifier(menu.modal != null, "Navigation : dialogue pseudo accessible")
	var champ: LineEdit = root.gui_get_focus_owner()
	champ.text = "Hors top"
	var valider: Button
	for b: Button in menu.modal.find_children("*", "Button", true, false):
		if b.text.contains("Valider"):
			valider = b
	await cliquer(valider)
	await attendre()
	verifier(menu.pseudo == "Hors top" and not menu.modal, "Navigation : pseudo validé")
	await cliquer(bouton("Retour"))
	await attendre()
	verifier(menu.ecran == "accueil", "Navigation : retour accueil")
	await cliquer(bouton("Classements"))
	await attendre()
	verifier(menu.ecran == "classements", "Navigation : rouvrir classements")
