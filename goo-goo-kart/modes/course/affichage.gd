extends RefCounted

static func temps(ms: int) -> String:
	return "%02d:%02d.%03d" % [ms/60000, ms/1000%60, ms%1000]

static func actualiser(hud: CanvasLayer, partie: Node, donnees: Dictionary) -> void:
	var course = partie.course
	var maintenant: int = course.chrono + Time.get_ticks_msec() - course.reception if partie.phase == "en_cours" else 0
	var final: bool = partie.phase == "scores"
	donnees.cylindree = course.cylindree
	donnees.merge({"rang":"—","total":course.lignes.size(),"tour":"— / %d" % course.tours,"temps":temps(maintenant),"record":"—","tour_ecoule":""})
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
			if e.temps:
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
		var grille: GridContainer = hud.get_node("%Lignes")
		for enfant in grille.get_children():
			grille.remove_child(enfant)
			enfant.queue_free()
		grille.columns = 5
		for entete in ["Rang","Pilote","Total","Meilleur tour","Points"]:
			hud._cellule(entete,Color.WHEAT,HORIZONTAL_ALIGNMENT_CENTER)
		var rang := 0
		for e: Dictionary in partie.resultat.get("lignes",[]):
			rang += 1
			var valeurs := [str(rang),e.pseudo,temps(e.temps) if e.temps else "Abandon",temps(e.meilleur) if e.meilleur else "—",str(e.points)]
			for i in valeurs.size():
				hud._cellule(valeurs[i],Color.WHITE,HORIZONTAL_ALIGNMENT_CENTER,280 if i == 1 else 0)
		hud._afficher_humpty(partie.resultat.get("position_humpty", -1), 1)
	elif not final:
		hud.tableau_final_affiche = false
