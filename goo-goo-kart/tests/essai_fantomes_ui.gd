extends "res://tests/essai_classements_ui.gd"
const REFERENCES := preload("res://ui/reference_bot_or.gd")
const CHRONOS := {
	"googoo": [20925,25692,32849], "hmigo": [39323,46823,61539], "blocus_2": [38349,44532,62375],
	"alpinus": [41410,55693,65242], "voie_lardon": [32949,42015,60265],
}

func essayer() -> void:
	verifier_insertion_quatuor()
	menu = load("res://ui/grille_depart.gd").new()
	menu.url_annuaire = OS.get_environment("GGK_UI_URL")
	root.get_node("Compte").url_api = menu.url_annuaire.trim_suffix("/salons")
	root.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await menu.vitrine.prete
	menu.mode = "Course"
	menu.bots_par_mode.Course = 0
	menu.bots_par_mode.Speedrun = 0
	menu.places = 2
	menu.creation()
	await attendre()
	verifier(menu.bouton_fantomes.text.contains("Aucun") and not menu.bouton_fantomes.disabled, "Course : option globale aucun")
	await menu._creer()
	await attendre()
	menu.creation()
	await attendre()
	await cliquer(menu.bouton_fantomes)
	verifier(menu.fantomes and menu.places == 2 and menu.bots_par_mode.Course == 0, "Quatuor Course hors quotas")
	verifier(menu.aide_places.text.contains("Or à 1000cc"), "Récompense Or exclusive")
	await photo("course-quatuor-1152x648")
	await menu._creer()
	await attendre()
	menu.creation()
	await attendre()
	await cliquer(bouton("Speedrun"))
	verifier(menu.speedrun and menu.bouton_fantomes.disabled and menu.bouton_fantomes.button_pressed, "Speedrun : quatuor obligatoire")
	verifier(menu.places == 2 and menu.bots_par_mode.Speedrun == 0, "Speedrun hors quotas")
	await menu._creer()
	await attendre()
	var departs := []
	menu.rejoindre.connect(func(adresse, pseudo): departs.append([adresse, pseudo]))
	menu.classements()
	await attendre()
	await menu._creer(true)
	verifier(departs.size() == 1, "Raccourci privé prêt et connexion émise")
	menu.liste_connue = [{"nom":"Défi quatuor", "adresse":"ws://127.0.0.1:19999", "mode":"Course", "speedrun":true,
		"piste_id":"googoo", "arene":"Circuit GooGoo", "fantomes":true, "joueurs":1, "max":1, "cylindree":1000, "etat":"attente"}]
	menu.liste()
	menu.requete.cancel_request()
	await attendre()
	var salon := menu.lignes.get_child(0) as Button
	verifier(salon.text.contains("Diamant / Or / Argent / Bronze"), "Liste : noms des quatre fantômes")
	await photo("salon-prive-quatuor")
	root.size = Vector2i(640, 360)
	await attendre()
	verifier(root.get_visible_rect().encloses(salon.get_global_rect()), "Liste des salons : ligne complète à 640 × 360")
	var police := salon.get_theme_font("font")
	var hauteur := police.get_height(salon.get_theme_font_size("font_size")) * salon.text.get_slice_count("\n")
	verifier(hauteur <= salon.size.y, "Liste des salons : les trois lignes tiennent dans la carte")
	await photo("salon-prive-quatuor-640x360")
	for taille in [Vector2i(1152,648), Vector2i(844,390), Vector2i(640,360)]:
		root.size = taille
		await process_frame
		menu.creation()
		await attendre()
		verifier(root.get_visible_rect().encloses(menu.bouton_fantomes.get_global_rect()), "Option dans la fenêtre " + str(taille))
		verifier(menu.bouton_fantomes.text == "4 fantômes imposés", "Quatuor visible en petit écran")
		var font: Font = menu.bouton_fantomes.get_theme_font("font")
		var taille_font: int = menu.bouton_fantomes.get_theme_font_size("font_size")
		verifier(font.get_string_size(menu.bouton_fantomes.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille_font).x <= menu.bouton_fantomes.size.x - 24, "Libellé entier dans le bouton")
		verifier(menu.aide_places.get_visible_line_count() == menu.aide_places.get_line_count(), "Les quatre noms et le défi Or tiennent dans l’aide")
		await photo("speedrun-quatuor-%dx%d" % [taille.x, taille.y])
		if taille == Vector2i(640,360):
			menu.piste_id = "googoo"
		menu.cylindree = 1000
		menu.classements()
		await attendre()
		geometrie("quatuor " + str(taille))
		verifier_pied(false, "invité " + str(taille))
		var refs := []
		var rangs := []
		for l: Label in menu.page.find_children("*", "Label", true, false):
			if l.text in ["Bot diamant", "Bot or", "Bot argent", "Bot bronze"]:
				refs.append(l)
			if l.position.x == 22 and l.text.is_valid_int():
				rangs.append(int(l.text))
		verifier(refs.size() == 4 and rangs == [1,2,3,4,5,6,7,8,9,10], "Quatre repères et dix rangs humains inchangés")
		for l: Label in refs:
			verifier(l.get_theme_color("font_color") == REFERENCES.couleur(l.text.trim_prefix("Bot ")), "Couleur distincte de " + l.text)
		await photo("classement-quatuor-%dx%d" % [taille.x, taille.y])
		if taille in [Vector2i(1152,648), Vector2i(640,360)]:
			var compte := root.get_node("Compte")
			verifier(await compte.connexion("Camille", "MotDePasseLocal12"), "Connexion du cas de rendu")
			await attendre()
			geometrie("quatuor connecté " + str(taille))
			verifier_pied(true, "connecté " + str(taille))
			await photo("classement-quatuor-%dx%d-connecte" % [taille.x, taille.y])
			if taille == Vector2i(640,360):
				await photo("chronos-reels-googoo-640x360-connecte")
			await compte.deconnexion()
			await attendre()
		for cc in [300,500]:
			menu.cylindree = cc
			menu.classements()
			await attendre()
			verifier(libelle("Repères hors classement") == null, "Références limitées au 1000cc")
	# Vérifier les quinze vrais chronos fournis, dans le tableau avec dix humains.
	root.size = Vector2i(640,360)
	await process_frame
	for piste: String in CHRONOS:
		menu.piste_id = piste
		menu.cylindree = 1000
		menu.classements()
		await attendre()
		geometrie("vrais chronos " + piste)
		verifier_pied(false, "vrais chronos " + piste)
		var reperes := REFERENCES.reperes(piste, 1000)
		verifier(reperes.size() == 4, "Quatre repères : " + piste)
		for repere: Dictionary in reperes:
			var bot := libelle("Bot " + repere.medaille)
			verifier(bot != null, "Ligne de " + repere.medaille)
			if not bot:
				continue
			var chrono := "En attente" if repere.temps == 0 else String(load("res://modes/course/affichage.gd").temps(repere.temps))
			var cellules := bot.get_parent().find_children("*", "Label", false, false).filter(func(l: Label): return l.position.y == bot.position.y)
			verifier(cellules.size() == 6 and cellules[0].text == "—" and cellules[3].text == chrono, "Repère hors rang, avec le chrono du catalogue ou en attente : " + repere.medaille)
			if repere.medaille != "diamant":
				var indice := ["or", "argent", "bronze"].find(repere.medaille)
				verifier(repere.temps == CHRONOS[piste][indice], "Chrono historique " + piste + " " + repere.medaille)
		await photo("chronos-reels-" + piste + "-640x360")
	menu.queue_free()
	await process_frame
	print("QUATUOR UI %s : %d contrôles, %d erreurs" % ["OK" if not erreurs else "ÉCHEC", controles, erreurs])
	quit(1 if erreurs else 0)

func verifier_pied(connecte: bool, etat: String) -> void:
	var principal := libelle("Camille   ·   Record personnel" if connecte else "Connectez-vous pour comparer")
	verifier(principal != null, etat + " : pied adapté au compte")
	if not principal:
		return
	var panneau: Control = principal.get_parent()
	var pieds := []
	var humains := 0
	var reperes := 0
	for l: Label in panneau.find_children("*", "Label", false, false):
		if l.position.y >= principal.position.y:
			pieds.append(l)
			verifier(panneau.size.y - l.position.y - l.size.y >= 12, etat + " : au moins 12 pixels intérieurs sous le pied")
			verifier(l.get_visible_line_count() == l.get_line_count(), etat + " : pied intégralement visible")
		if l.position.x == 22 and l.text.is_valid_int():
			humains += 1
		if l.text in ["Bot diamant", "Bot or", "Bot argent", "Bot bronze"]:
			reperes += 1
	verifier(pieds.size() == (2 if connecte else 1), etat + " : une seule invitation à se connecter, ou record et écart")
	if pieds.size() == 2:
		verifier(not pieds[0].get_global_rect().intersects(pieds[1].get_global_rect()), etat + " : record et écart séparés " + str([pieds[0].get_rect(), pieds[1].get_rect()]))
	verifier(humains == 10 and reperes == 4, etat + " : les quatorze lignes conservées")

func verifier_insertion_quatuor() -> void:
	var top := []
	for i in 10:
		top.append({"rang": i + 1, "pseudo": str(i), "temps": 100 + i * 10})
	var copie := top.duplicate(true)
	for references in [[{"medaille":"diamant", "temps":80}, {"medaille":"or", "temps":100}, {"medaille":"argent", "temps":150}, {"medaille":"bronze", "temps":200}],
		[{"medaille":"diamant", "temps":150}, {"medaille":"or", "temps":150}, {"medaille":"argent", "temps":150}, {"medaille":"bronze", "temps":150}],
		[{"medaille":"diamant", "temps":0}, {"medaille":"or", "temps":80}, {"medaille":"argent", "temps":0}, {"medaille":"bronze", "temps":0}]]:
		var lignes := REFERENCES.lignes_medailles(top, references)
		verifier(lignes.size() == 14 and top == copie, "Insertion sans éviction ni mutation")
		var humains := []
		for ligne: Dictionary in lignes:
			if ligne.has("humain"):
				humains.append(ligne.humain)
			elif ligne.reference > 0:
				for precedent: Dictionary in lignes.slice(0, lignes.find(ligne)):
					if precedent.has("humain"):
						verifier(int(precedent.humain.temps) <= ligne.reference, "Référence après humains ex aequo")
		verifier(humains == copie, "Ordre des dix humains préservé")
