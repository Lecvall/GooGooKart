extends CanvasLayer

signal quitter

const Pilotes := preload("res://karts/pilotes.gd")

const CAPACITE_FIL := 5
const DUREE_LIGNE := 4.0
const COLONNES := 3

const INTERVALLE_POPUP := 0.16
const NB_POPUPS := 25
var rectangles: Array[ColorRect] = []
var age_popups := 0.0
var pixel := ColorRect.new()
var annonce := ""
var fil: Array[String] = []
var echeances: Array[int] = []
var prochain_affichage := 0
var passages := {}
var dernier_instantane: Array = []
var classement_course: Array = []

func _ready() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://partie/pixelisation.gdshader")
	pixel.material = mat
	$Interface.add_child(pixel)
	pixel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pixel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pixel.hide()
	for i in NB_POPUPS:
		var rect := ColorRect.new()
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		$Interface.add_child(rect)
		rect.hide()
		rectangles.append(rect)

func _effets(delta: float) -> void:
	var pouvoirs := partie.get_node("Pouvoirs")
	var id := multiplayer.get_unique_id()
	pixel.visible = pouvoirs.actif(id, "ecran_pixelise")
	var local: Kart = pouvoirs.kart(id)
	annonce = "ORDRE DE RÉMY · " + pouvoirs.ORDRES[local.ordre] if local and local.ordre >= 0 else ""
	if pouvoirs.actif(id, "popups"):
		age_popups += delta
		var taille: Vector2 = $Interface.size
		for i in mini(NB_POPUPS, 1 + floori(age_popups / INTERVALLE_POPUP)):
			var rect := rectangles[i]
			if rect.visible:
				continue
			rect.size = taille * Vector2(randf_range(.15,.43),randf_range(.12,.38))
			rect.position = (taille - rect.size) * Vector2(randf(),randf())
			rect.color = Color.from_hsv(randf(),.7,.98,.93)
			rect.show()
	elif age_popups > 0:
		age_popups = 0
		for rect in rectangles:
			rect.hide()

var partie: Node
var dernier_classement: Array[Dictionary] = []
var dernier_titre := ""
var tableau_final_affiche := false

func _input(evenement: InputEvent) -> void:
	if evenement is InputEventKey and evenement.pressed and not evenement.echo and evenement.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		quitter.emit()

func _process(delta: float) -> void:
	_effets(delta)
	var maintenant := Time.get_ticks_msec()
	if maintenant < prochain_affichage: return
	prochain_affichage = maintenant + 83
	while not echeances.is_empty() and echeances.front() <= maintenant:
		echeances.pop_front()
		fil.pop_front()
	var id := multiplayer.get_unique_id()
	var pouvoirs := partie.get_node("Pouvoirs")
	var pilote: String = pouvoirs.pilotes.get(id, "")
	var fiche := Pilotes.fiche_par_id(pilote)
	var secondes: int = pouvoirs.secondes_recharge(id)
	var duree: int = fiche.get("recharge",0)
	var etats: Dictionary = partie.get_node("Combat").etats
	var etat: Dictionary = etats.get(id,{})
	var pv: int = etat.get("pv",100)
	var donnees := {"pv":pv,"pulse":roundi(4+4*sin(maintenant*.008)) if pv<25 else 0,
		"arme":etat.get("arme",""),"pilote":pilote,"pouvoir":fiche.get("pouvoir","—"),
		"pct":clampi(roundi(100.0*(duree-secondes)/duree),0,100) if duree else -1,"sec":secondes,
		"alerte":annonce,"course":partie.course != null,"lignes":[],"fil":fil.duplicate()}
	if pilote == "aleatoire":
		var tirage := Pilotes.fiche_par_id(pouvoirs.prochain.get(id,&""))
		if not tirage.is_empty(): donnees.pouvoir = tirage.pouvoir
	if partie.course:
		preload("res://modes/course/affichage.gd").actualiser(self,partie,donnees)
		donnees.tableau = %Tableau.visible
		$Interface/Grille.afficher(donnees)
		return
	var restant := ceili(partie._temps_restant_ms()/1000.0)
	var final: bool = partie.phase == "scores"
	donnees.temps = "%02d:%02d" % [restant/60,restant%60]
	if partie.phase == "attente": donnees.temps = "En attente"
	if final: donnees.temps = "Fin · %d s" % restant
	var classement: Array = partie.classement()
	for ligne: Dictionary in classement:
		donnees.lignes.append(ligne_hud(ligne,str(ligne.eliminations)))
	if not final:
		tableau_final_affiche = false
	%Tableau.visible = final or (partie.phase == "en_cours" and Input.is_action_pressed("p1_tableau_scores"))
	donnees.tableau = %Tableau.visible
	$Interface/Grille.afficher(donnees)
	if not %Tableau.visible:
		dernier_titre = ""
		return
	var lignes: Array[Dictionary] = []
	var titre := "Tableau des scores"
	if final:
		titre = partie.resultat.titre
		for ligne: Dictionary in partie.resultat.lignes:
			if etats.has(ligne.id):
				lignes.append(ligne)
	else:
		lignes.assign(classement)
	if titre != dernier_titre or lignes != dernier_classement:
		_afficher_classement(titre, lignes)
	if final and partie.journal and not tableau_final_affiche:
		tableau_final_affiche = true
		var details := PackedStringArray()
		for ligne in lignes:
			details.append("%s %d/%d" % [ligne.pseudo, ligne.eliminations, ligne.morts])
		print("Tableau final reçu : %s | %s" % [titre, ", ".join(details)])

func _afficher_classement(titre: String, lignes: Array[Dictionary]) -> void:
	dernier_titre = titre
	dernier_classement = lignes
	%Titre.text = titre
	for indice in range(COLONNES, %Lignes.get_child_count()):
		%Lignes.get_child(indice).queue_free()
	for ligne in lignes:
		var gagnant: bool = ligne.get("gagnant", false)
		var nom: String = "★ " + ligne.pseudo if gagnant else ligne.pseudo
		var couleur: Color = ligne.couleur
		_cellule(nom, couleur.lightened(0.35), HORIZONTAL_ALIGNMENT_LEFT, 360)
		var couleur_score := Color.WHEAT if gagnant else Color.WHITE
		_cellule(str(ligne.eliminations), couleur_score, HORIZONTAL_ALIGNMENT_CENTER)
		_cellule(str(ligne.morts), couleur_score, HORIZONTAL_ALIGNMENT_CENTER)

func _cellule(texte: String, couleur: Color, alignement: HorizontalAlignment, largeur := 0) -> void:
	var cellule := Label.new()
	cellule.text = texte
	cellule.horizontal_alignment = alignement
	if largeur > 0:
		cellule.custom_minimum_size.x = largeur
		cellule.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cellule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cellule.add_theme_color_override("font_color", couleur)
	%Lignes.add_child(cellule)

func ligne_hud(ligne: Dictionary, score: String) -> Dictionary:
	var pilote := "googoo"
	var kart := partie.get_node_or_null("Karts/"+str(ligne.id)) as Kart
	if kart and kart.skin:
		for fiche: Dictionary in Pilotes.FICHES:
			if fiche.nom == kart.skin.nom:
				pilote = fiche.id
				break
	return {"nom":Pilotes.nom_affiche(ligne.pseudo),"score":score,"moi":ligne.id == multiplayer.get_unique_id(),
		"pilote":pilote}

func ajouter_elimination(texte: String) -> void:
	if fil.size() == CAPACITE_FIL:
		fil.pop_front()
		echeances.pop_front()
	fil.append(texte)
	echeances.append(Time.get_ticks_msec()+int(DUREE_LIGNE*1000))

func vider_fil() -> void:
	fil.clear()
	echeances.clear()
