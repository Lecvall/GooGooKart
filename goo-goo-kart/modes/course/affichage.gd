extends RefCounted

static func temps(ms: int) -> String:
	return "%d:%02d.%02d" % [ms/60000, ms/1000%60, ms%1000/10]

static func actualiser(hud: CanvasLayer, partie: Node) -> void:
	var course = partie.course
	var chrono: Label = hud.get_node("%Chrono")
	hud.get_node("%Eliminations").hide()
	var panneau := hud.get_node_or_null("ClassementCourse") as Label
	if not panneau:
		panneau = Label.new()
		panneau.name = "ClassementCourse"
		panneau.position = Vector2(18,70)
		panneau.add_theme_constant_override("outline_size",5)
		hud.add_child(panneau)
	var texte := PackedStringArray()
	var maintenant: int = course.chrono + Time.get_ticks_msec() - course.reception
	var info := "Spectateur"
	var final: bool = partie.phase == "scores"
	for i in course.lignes.size():
		var e: Dictionary = course.lignes[i]
		var rang := "%d%s" % [i+1, "ʳᵉ" if i == 0 else "ᵉ"]
		texte.append("%s  %s" % [rang,e.pseudo])
		if e.id == hud.multiplayer.get_unique_id():
			info = "%s/%d   Tour %d/%d\n%s   Tour %s   Record %s" % [rang,course.lignes.size(),e.tour,course.tours,temps(maintenant),temps(maxi(0,maintenant-e.debut_tour)),temps(e.meilleur) if e.meilleur else "—"]
			if e.temps:
				info = "Arrivée · %s · %s   Spectateur" % [rang,temps(e.temps)]
			elif e.inverse:
				info += "\nMAUVAIS SENS"
	match partie.phase:
		"attente": chrono.text = "En attente de joueurs"
		"depart": chrono.text = str(maxi(1,ceili(partie._temps_restant_ms()/1000.0)))
		"en_cours": chrono.text = ("PARTEZ !\n" if maintenant < 900 else "") + info
		"scores": chrono.text = "Résultats · %d s" % ceili(partie._temps_restant_ms()/1000.0)
	panneau.text = "\n".join(texte)

	hud.get_node("%Tableau").visible = final
	panneau.visible = not final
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
			for valeur in [str(rang),e.pseudo,temps(e.temps) if e.temps else "Abandon",temps(e.meilleur) if e.meilleur else "—",str(e.points)]:
				hud._cellule(valeur,Color.WHITE,HORIZONTAL_ALIGNMENT_CENTER)
	elif not final:
		hud.tableau_final_affiche = false
