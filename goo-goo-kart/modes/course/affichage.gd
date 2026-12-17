extends RefCounted

static func temps(ms: int) -> String:
	return "%02d:%02d.%03d" % [ms/60000, ms/1000%60, ms%1000]

static func actualiser(hud: CanvasLayer, partie: Node, donnees: Dictionary) -> void:
	var course = partie.course
	var maintenant: int = course.chrono + Time.get_ticks_msec() - course.reception if partie.phase == "en_cours" else 0
	var final: bool = partie.phase == "scores"
	donnees.cylindree = course.cylindree
	donnees.depart = partie.phase == "depart"
	donnees.speedrun = course.speedrun
	donnees.merge({"rang":"—","total":course.lignes.size(),"tour":"— / %d" % course.tours,"temps":temps(maintenant),"record":"—","tour_ecoule":""})
	var termine := false
	var info := ""
	if partie.phase == "depart":
		hud.passages.clear()
		info = str(maxi(1,ceili(partie._temps_restant_ms()/1000.0)))
	elif partie.phase == "attente": info = "EN ATTENTE"
	elif partie.phase == "balade":
		var touche: String = "Objet" if hud.touches else Commandes.texte("objet").get_slice("   ·   ", 0)
		if course.lancement:
			info = "DÉPART DANS %d" % maxi(1,ceili((course.lancement-Time.get_ticks_msec())/1000.0))
			info += "\nTout le monde est prêt !   ·   %s pour annuler" % touche
		else:
			var pret: bool = hud.multiplayer.get_unique_id() in course.prets
			info = "BALADE · %d/%d PRÊTS" % [course.prets.size(), course.humains]
			info += "\n" + ("Prêt ! On attend les autres   ·   %s pour annuler" if pret else "%s quand tu es prêt") % touche
	elif partie.phase == "en_cours" and maintenant < 900: info = "PARTEZ !"
	elif partie.phase == "en_cours" and course.variante and course.variante.age_phase < 4.0:
		match course.variante.phase:
			2: info = "ÉRUPTION !"
			3: info = "LE PONT FOND !"
	if not is_same(hud.dernier_instantane, course.lignes):
		hud.dernier_instantane = course.lignes
		hud.classement_course = []
		for i in course.lignes.size():
			var e: Dictionary = course.lignes[i]
			var point := Vector2i(e.tour,e.porte)
			# Le serveur publie les portes franchies. Comparer les passages à la même porte.
			if not hud.passages.has(point): hud.passages[point] = {}
			var passages: Dictionary = hud.passages[point]
			if not passages.has(e.id): passages[e.id] = course.chrono
			var leader: Dictionary = course.lignes[0]
			var ecart := "—"
			if i > 0 and e.temps and leader.temps:
				ecart = "+%.2f" % ((e.temps-leader.temps)/1000.0)
			elif i > 0 and passages.has(leader.id) and point != Vector2i(1,0):
				ecart = "+%.2f" % (maxi(0,passages[e.id]-passages[leader.id])/1000.0)
			hud.classement_course.append(hud.ligne_hud(e,ecart.replace(".",",")))
	donnees.lignes = hud.classement_course
	for i in course.lignes.size():
		var e: Dictionary = course.lignes[i]
		if e.id == hud.multiplayer.get_unique_id():
			donnees.rang = str(i+1) + ("ᵉʳ" if i==0 else "ᵉ")
			donnees.tour = "%d / %d" % [e.tour,course.tours]
			donnees.record = temps(e.meilleur) if e.meilleur else "—"
			if not partie.commandes_locales_suspendues and Input.is_action_pressed("p1_tableau_scores") and not e.temps and partie.phase == "en_cours":
				donnees.tour_ecoule = temps(maxi(0,maintenant-e.debut_tour))
			var reference: Array = course.reference
			if course.record_personnel:
				reference = course.record_personnel.tentative.get("passages", reference)
			var passage: int = e.tour - (1 if e.temps else 2)
			if course.speedrun and passage >= 0 and passage < reference.size():
				var delta := int(e.debut_tour) - int(reference[passage])
				donnees.ecart_record = "RECORD PERSO   %+.3f s" % (delta / 1000.0)
			if e.temps:
				termine = true
				donnees.temps = temps(e.temps)
				if not final: info = "ARRIVÉE"
			elif e.inverse and partie.phase == "en_cours": info = "MAUVAIS SENS"
	if not info.is_empty() and (info != "MAUVAIS SENS" or donnees.alerte.is_empty()):
		donnees.alerte = info
	if hud.get_node("%Chrono").text != info: hud.get_node("%Chrono").text = info
	hud.get_node("%Tableau").visible = final
	if final and not hud.tableau_final_affiche:
		hud.tableau_final_affiche = true
		hud.get_node("%Titre").text = "Résultats de la course"
		if not partie.sauvegardes_autorisees:
			hud.get_node("%Titre").text += " • Invité : victoires non sauvegardées"
		if not course.recompense.is_empty():
			var r: Dictionary = course.recompense
			if r.get("enregistree", false):
				var noms: Array[String] = []
				for medaille: String in r.get("victoires", []):
					noms.append(preload("res://karts/livrees/joueur.gd").MEDAILLES.get(medaille, medaille))
				hud.get_node("%Titre").text += "\nVictoires enregistrées : " + ", ".join(noms)
			elif r.get("session_invalide", false):
				hud.get_node("%Titre").text += "\nSession expirée ou déconnectée : victoire non sauvegardée"
			elif r.get("erreur", false):
				hud.get_node("%Titre").text += "\nVictoire non sauvegardée : service indisponible"
		var grille: GridContainer = hud.get_node("%Lignes")
		for enfant in grille.get_children():
			grille.remove_child(enfant)
			enfant.queue_free()
		var resultats: Array = partie.resultat.get("lignes", [])
		if course.speedrun:
			if termine:
				_afficher_speedrun(hud,course.bilan,grille,donnees.temps, resultats.size() == 1)
			else:
				hud.get_node("%Titre").text = "Speedrun • Course non terminée"
			if resultats.size() == 1:
				return
		grille.columns = 5
		for entete in ["Rang","Pilote","Temps total","Meilleur tour","Points"]:
			hud._cellule(entete,Color.WHEAT,HORIZONTAL_ALIGNMENT_CENTER)
		var rang := 0
		for e: Dictionary in resultats:
			rang += 1
			var couleur := preload("res://partie/fantomes.gd").couleur(e)
			var valeurs := [str(rang) if e.temps else "—",e.pseudo,temps(e.temps) if e.temps else "Non classé",temps(e.meilleur) if e.meilleur else "—",str(e.points)]
			for i in valeurs.size():
				hud._cellule(valeurs[i],couleur,HORIZONTAL_ALIGNMENT_CENTER,280 if i == 1 else 0)
		hud._afficher_humpty(partie.resultat.get("position_humpty", -1), 1)
	elif not final:
		hud.tableau_final_affiche = false

static func personnage(id: String) -> String:
	var fiche := preload("res://karts/pilotes.gd").fiche_par_id(id)
	return fiche.get("nom_court", fiche.get("nom", id))

static func nom_record(e: Dictionary) -> String:
	return ("Ancien · " if e.get("historique", false) else "") + e.pseudo

static func record_du_compte(e: Dictionary, pseudo: String) -> bool:
	return not e.get("historique", false) and e.pseudo == pseudo

static func _afficher_speedrun(hud: CanvasLayer, bilan: Dictionary, grille: GridContainer, total: String, solo: bool) -> void:
	var titre: Label = hud.get_node("%Titre")
	if bilan.get("invite", false):
		titre.text = total + " • Invité : temps non enregistré"
		return
	if bilan.get("session_invalide", false):
		titre.text = total + " • Session expirée ou déconnectée : temps non enregistré"
		return
	if bilan.is_empty() or bilan.has("erreur"):
		titre.text = total + (" • Classement indisponible" if bilan.has("erreur") else " • Enregistrement…")
		return
	titre.text = "%s   ·   Rang %d\n%s   ·   Meilleur tour   %s" % [
		"Nouveau record personnel !" if bilan.record else "Speedrun", bilan.rang,
		temps(bilan.temps), temps(bilan.meilleur)]
	if not solo:
		return
	grille.columns = 5
	for entete in ["Top 10","Pseudo","Pilote","Total","Meilleur tour"]:
		hud._cellule(entete,Color.WHEAT,HORIZONTAL_ALIGNMENT_CENTER)
	for e: Dictionary in bilan.top:
		var couleur := Color("#d6ff4b") if record_du_compte(e, bilan.personnel.pseudo) else Color.WHITE
		var valeurs := [str(int(e.rang)),nom_record(e),personnage(e.pilote),temps(e.temps),temps(e.meilleur)]
		for i in valeurs.size():
			hud._cellule(valeurs[i],couleur,HORIZONTAL_ALIGNMENT_CENTER,180 if i == 1 else 0)
