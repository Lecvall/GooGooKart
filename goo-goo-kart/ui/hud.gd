extends CanvasLayer

signal quitter

const Pilotes := preload("res://karts/pilotes.gd")

const CAPACITE_FIL := 5
const DUREE_LIGNE := 4.0
const COLONNES := 3

const GRILLE_POPUPS := 5
const NB_POPUPS := GRILLE_POPUPS * GRILLE_POPUPS
const INTERVALLE_ENTREE_POPUP := .045
const INTERVALLE_SORTIE_POPUP := .03
const DUREE_OUVERTURE_POPUP := .22
const DUREE_FERMETURE_POPUP := .18
const POPUP := preload("res://effets/popup.tscn")
const FENETRE := preload("res://effets/ecran_mvp.gd")
const PIXEL := preload("res://effets/mine_ecran.tscn")
const TIRAGE := preload("res://effets/aleatoire_hud.tscn")
const FLASH := preload("res://effets/kart_flash.tscn")
const PAUPIERES := preload("res://effets/pommes_ecran.tscn")
var rectangles: Array[Control] = []
var cases_popups: Array = range(NB_POPUPS)
var memes := FENETRE.MEMES.duplicate()
var age_popups := 0.0
var pixel: Control
var tirage_visuel: Control
var flash: ColorRect
var paupieres: Control
var zone_popups := Control.new()
var dernier_tirage := 0
var annonce := ""
var fil: Array[String] = []
var echeances: Array[int] = []
var prochain_affichage := 0
var passages := {}
var dernier_instantane: Array = []
var classement_course: Array = []
const TACTILE := preload("res://ui/hud/commandes_tactiles.gd")
var touches: TACTILE
var pause_menu: Control
var resultats_refonte: Control
var etiquette_arbre := Label.new()
var panneau_arbre := PanelContainer.new()
var jauge_arbre := ProgressBar.new()
@onready var salon_attente: Control = $Interface/Grille.salon

func _ready() -> void:
	var aura_hud := preload("res://ui/hud/aura.gd").new()
	aura_hud.partie = partie
	$Interface.add_child(aura_hud)
	add_to_group("hud_venerarbre")
	panneau_arbre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Interface.add_child(panneau_arbre)
	panneau_arbre.custom_minimum_size.x = 216
	panneau_arbre.add_theme_stylebox_override("panel", preload("res://ui/refonte/en_jeu/style.gd").boite(Color("082e2bf2"), 14))
	var colonne := VBoxContainer.new()
	panneau_arbre.add_child(colonne)
	etiquette_arbre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiquette_arbre.add_theme_font_size_override("font_size", 16)
	etiquette_arbre.add_theme_color_override("font_color", Color("d5ed85"))
	var ligne := HBoxContainer.new()
	colonne.add_child(ligne)
	var icone := TextureRect.new()
	icone.texture = preload("res://ui/hud/venerarbre.png")
	icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icone.custom_minimum_size = Vector2(42, 42)
	ligne.add_child(icone)
	ligne.add_child(etiquette_arbre)
	jauge_arbre.max_value = 15
	jauge_arbre.show_percentage = false
	jauge_arbre.custom_minimum_size = Vector2(180, 7)
	colonne.add_child(jauge_arbre)
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_menu = preload("res://ui/hud/menu_pause.gd").new()
	pause_menu.hud = self
	$Interface.add_child(pause_menu)
	pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var admin := preload("res://ui/hud/admin.gd").new()
	admin.hud = self
	$Interface.add_child(admin)
	admin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resultats_refonte = preload("res://ui/refonte/en_jeu/resultats.gd").new()
	resultats_refonte.hud = self
	$Interface.add_child(resultats_refonte)
	$Interface.move_child(resultats_refonte, pause_menu.get_index())
	resultats_refonte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not partie.revue.is_empty():
		# La revue remplace tout l'affichage de conduite par son propre bandeau.
		for enfant in $Interface.get_children():
			if enfant != pause_menu and enfant != admin:
				enfant.hide()
				# L'aura et la grille se réaffichent seules : les figer aussi.
				enfant.process_mode = Node.PROCESS_MODE_DISABLED
		var bandeau := preload("res://ui/hud/revue.gd").new()
		bandeau.hud = self
		$Interface.add_child(bandeau)
		$Interface.move_child(bandeau, pause_menu.get_index())
		bandeau.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	elif TACTILE.disponible():
		touches = TACTILE.new()
		touches.solo = partie.solo
		$Interface.add_child(touches)
		touches.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		touches.quitter.connect(func(): quitter.emit())
		touches.menu_bascule.connect(basculer_menu_tactile)
		var chargement := get_tree().get_first_node_in_group("ecran_chargement")
		if chargement:
			touches.hide()
			chargement.tree_exited.connect(touches.show)
		$Interface/Grille.tactile = true
		get_viewport().size_changed.connect(_cadrer)
		_cadrer()
	pixel = PIXEL.instantiate()
	flash = FLASH.instantiate()
	tirage_visuel = TIRAGE.instantiate()
	paupieres = PAUPIERES.instantiate()
	zone_popups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for effet: Control in [pixel, flash, zone_popups, paupieres, tirage_visuel]:
		$Interface.add_child(effet)
		$Interface.move_child(effet, $Interface/Grille.get_index())
		effet.hide()
	zone_popups.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Fenêtres à 75 % d'opacité : la piste reste visible derrière.
	zone_popups.modulate.a = .75
	zone_popups.show()
	for i in NB_POPUPS:
		var rect: Control = POPUP.instantiate()
		zone_popups.add_child(rect)
		rect.hide()
		rectangles.append(rect)

func _cadrer() -> void:
	var taille := get_viewport().get_visible_rect().size
	var rect := TACTILE.zone_sure(taille)
	$Interface.offset_left = rect.position.x
	$Interface.offset_top = rect.position.y
	$Interface.offset_right = rect.end.x - taille.x
	$Interface.offset_bottom = rect.end.y - taille.y

func _effets(delta: float) -> void:
	var pouvoirs := partie.get_node("Pouvoirs")
	var id := multiplayer.get_unique_id()
	$Interface/Grille.visible = not pouvoirs.actif(id, "frappe")
	if touches:
		touches.afficher_visee(pouvoirs.actif(id, "frappe"))
		# Le salon d'attente et les résultats ont leurs propres boutons à ces emplacements.
		touches.visible = not pause_menu.visible and not resultats_refonte.visible and not (salon_attente and salon_attente.visible)
	pixel.visible = pouvoirs.actif(id, "ecran_pixelise")
	var local: Kart = pouvoirs.kart(id)
	annonce = "ORDRE DE RÉMY · " + pouvoirs.ORDRES[local.ordre] if local and local.ordre >= 0 else ""
	if pouvoirs.actif(id, "leve_pied"):
		annonce = "ORDRE DE RÉMY · LÈVE LE PIED !"
	if annonce.is_empty() and pouvoirs.actif(id, "elastique"):
		annonce = "RAMÈNE TA FRAISE !"
	var endormi: bool = local != null and pouvoirs.actif(id, "evanoui")
	if endormi:
		paupieres.show()
		paupieres.set("termine", false)
		paupieres.set("reveil", float(local.coups_reveil) / pouvoirs.COUPS_REVEIL)
	elif paupieres.visible and not paupieres.get("termine"):
		paupieres.call("terminer", local != null and local.coups_reveil >= pouvoirs.COUPS_REVEIL)

	var taille: Vector2 = $Interface.size
	tirage_visuel.scale = Vector2.ONE * minf(.8, taille.y / 675.0)
	var taille_tirage := tirage_visuel.size * tirage_visuel.scale
	tirage_visuel.position = (taille * Vector2(1, .55) - taille_tirage) / 2
	if pouvoirs.debut_tirage != dernier_tirage:
		dernier_tirage = pouvoirs.debut_tirage
		tirage_visuel.call("jouer", pouvoirs.tirage_affiche, Color(Pilotes.fiche_par_id(&"aleatoire").casque))
	if Time.get_ticks_msec() - dernier_tirage > 1750:
		tirage_visuel.hide()
	var age_coup: float = (Time.get_ticks_msec() - partie.get_node("Combat").dernier_coup_local) / 1000.0
	flash.visible = age_coup < .27
	flash.modulate.a = 1 - clampf(age_coup / .27, 0, 1)

	afficher_popups(pouvoirs, id)

func afficher_popups(pouvoirs: Node, id: int) -> void:
	var salve: Dictionary = {}
	for e: Dictionary in pouvoirs.effets.values():
		if e.type == "popups" and e.cible == id:
			salve = e
			break
	if not salve.is_empty() and salve.restant > 0:
		if age_popups == 0:
			cases_popups.shuffle()
			memes.shuffle()
		age_popups = maxf(.001, salve.age)
		var marge := Vector2(14, 12)
		var espace := (zone_popups.size - 2 * marge).max(Vector2.ONE)
		var debut_sorties: float = pouvoirs.DUREES.popups - DUREE_FERMETURE_POPUP - (NB_POPUPS - 1) * INTERVALLE_SORTIE_POPUP
		for i in NB_POPUPS:
			var rect := rectangles[i]
			var entree := i * INTERVALLE_ENTREE_POPUP
			var sortie := debut_sorties + i * INTERVALLE_SORTIE_POPUP
			if age_popups < entree or age_popups >= sortie + DUREE_FERMETURE_POPUP:
				rect.hide()
				continue
			if not rect.visible:
				# Chaque fenêtre garde les proportions de son mème.
				var meme: Texture2D = memes[i % memes.size()]
				var cote := sqrt(espace.x * espace.y) * randf_range(.2, .3)
				var racine := sqrt(meme.get_width() / float(meme.get_height()))
				rect.set("image", meme)
				var taille_image := Vector2(cote * racine, cote / racine)
				var facteur := minf(1.0, minf(espace.x / taille_image.x,
					maxf(1.0, espace.y - FENETRE.BANDEAU) / taille_image.y))
				rect.size = taille_image * facteur + Vector2(0, FENETRE.BANDEAU)
				var numero: int = cases_popups[i]
				var case_popup := Vector2(numero % GRILLE_POPUPS, floori(numero / float(GRILLE_POPUPS)))
				# La grille répartit les ancrages sur l'écran. Les fenêtres sont plus
				# grandes que leurs cases et se recouvrent pendant la salve.
				var ancrage := (case_popup + Vector2(randf(), randf())) / GRILLE_POPUPS
				rect.position = marge + (espace - rect.size).max(Vector2.ZERO) * ancrage
				rect.call("jouer", ["ALERTE !", "MESSAGE", "SURPRISE !"][i % 3], Color.from_hsv(randf(),.66,.97,.94))
				rect.set_process(false)
			var age_secousse := minf(0.2, age_popups - entree)
			if rect.get("age") != age_secousse:
				rect.set("age", age_secousse)
				rect.queue_redraw()
			rect.pivot_offset = rect.size / 2
			# Horloge de la salve : entrées ET sorties accélèrent sans tween résiduel.
			var ouverture := clampf((age_popups - entree) / DUREE_OUVERTURE_POPUP, 0, 1)
			var fermeture := clampf((age_popups - sortie) / DUREE_FERMETURE_POPUP, 0, 1)
			rect.scale = Vector2.ONE * lerpf(.71, 1.0, ouverture) * (1.0 - fermeture)
	else:
		age_popups = 0
		for rect in rectangles:
			rect.hide()

var partie: Node
var dernier_classement: Array[Dictionary] = []
var dernier_titre := ""
var derniere_position_humpty := -1
var tableau_final_affiche := false

func basculer_menu_tactile(ouvert: bool) -> void:
	touches.menu_ouvert = false
	touches._adapter()
	pause_menu.basculer(ouvert)

const DUREE_RELANCE := 0.4
var maintien_relance := -1.0
var jauge_relance: ProgressBar

func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_APPLICATION_FOCUS_OUT:
		maintien_relance = -1.0

func _input(evenement: InputEvent) -> void:
	preload("res://ui/refonte/depart/rappel.gd").observer(evenement)
	if resultats_refonte and resultats_refonte.notifications.traiter(evenement):
		get_viewport().set_input_as_handled()
		return
	if evenement.is_action_pressed("p1_quitter") and not evenement.is_echo() and pause_menu.capture.is_empty():
		maintien_relance = -1.0
		get_viewport().set_input_as_handled()
		if partie.phase == "scores" and not pause_menu.visible and partie.revue.is_empty():
			resultats_refonte.confirmer_sortie()
		else:
			pause_menu.basculer(not pause_menu.visible)
	elif evenement is InputEventJoypadButton and evenement.button_index == JOY_BUTTON_DPAD_LEFT:
		if not evenement.pressed:
			maintien_relance = -1.0
		elif _relance_disponible() and not pause_menu.visible:
			maintien_relance = 0.0
			get_viewport().set_input_as_handled()
	elif _raccourci_recommencer(evenement):
		get_viewport().set_input_as_handled()
		# L'action de replacement est aussi lue par la physique : cet appui
		# clavier appartient entièrement à la nouvelle tentative.
		maintien_relance = -1.0
		Input.action_release("p1_retour")
		partie.recommencer_speedrun()

func _relance_disponible() -> bool:
	return partie.course != null and partie.course.peut_recommencer() and pause_menu.capture.is_empty() \
		and (not pause_menu.visible or pause_menu.retour.is_empty())

func _raccourci_recommencer(ev: InputEvent) -> bool:
	if not ev is InputEventKey or ev.is_echo() or not ev.is_action_pressed("p1_retour") or not _relance_disponible():
		return false
	# Les anciennes préférences peuvent contenir un doublon : la commande
	# remappée ailleurs reste prioritaire sur le raccourci de redémarrage.
	for action: String in Commandes.CLAVIER:
		if action != "retour" and ev.is_action(Commandes.nom_action(action)):
			return false
	return true

func _actualiser_relance(delta: float) -> void:
	if maintien_relance >= 0.0:
		if not _relance_disponible() or pause_menu.visible:
			maintien_relance = -1.0
		else:
			maintien_relance += delta
			if maintien_relance >= DUREE_RELANCE:
				maintien_relance = -1.0
				partie.recommencer_speedrun()
			elif not jauge_relance:
				var s := preload("res://ui/refonte/en_jeu/style.gd")
				jauge_relance = ProgressBar.new()
				jauge_relance.mouse_filter = Control.MOUSE_FILTER_IGNORE
				jauge_relance.show_percentage = false
				jauge_relance.max_value = DUREE_RELANCE
				jauge_relance.step = 0.0
				jauge_relance.add_theme_stylebox_override("background", s.boite(s.SOMBRE, 5))
				jauge_relance.add_theme_stylebox_override("fill", s.boite(s.CITRON, 5))
				$Interface.add_child(jauge_relance)
				jauge_relance.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
				jauge_relance.offset_left = -108
				jauge_relance.offset_right = 108
				jauge_relance.offset_top = -65
				jauge_relance.offset_bottom = -57
	if jauge_relance:
		jauge_relance.visible = maintien_relance >= 0.0
		jauge_relance.value = maxf(0.0, maintien_relance)

func _process(delta: float) -> void:
	_actualiser_relance(delta)
	if not partie.revue.is_empty():
		return
	_actualiser_arbre()
	if get_tree().paused:
		return
	if touches:
		touches.afficher_fin(partie.phase == "scores")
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
		"arme":etat.get("arme",""),"pilote":pilote,"pouvoir":Pilotes.nom_pouvoir(fiche, partie.course != null) if not fiche.is_empty() else "—",
		"pct":clampi(roundi(100.0*(duree-secondes)/duree),0,100) if duree else -1,"sec":secondes,
		"alerte":annonce,"course":partie.course != null,"lignes":[],"fil":fil.duplicate()}
	if pilote == "aleatoire":
		var tirage := Pilotes.fiche_par_id(pouvoirs.prochain.get(id,&""))
		if not tirage.is_empty(): donnees.pouvoir = Pilotes.nom_pouvoir(tirage, partie.course != null)
	if partie.course:
		donnees.objets = partie.course.objets
		donnees.charges = etat.get("charges", 0)
		donnees.verrou = "SILLAGE VERROUILLÉ" if etat.get("cible", 0) else ""
		for autre: Dictionary in etats.values():
			if autre.get("cible", 0) == id:
				donnees.verrou = "DANS TON SILLAGE" if donnees.verrou.is_empty() else "DOUBLE ASPIRATION"
				break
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
	%Tableau.visible = final or (partie.phase == "en_cours" and not partie.commandes_locales_suspendues
		and Input.is_action_pressed("p1_tableau_scores"))
	donnees.tableau = %Tableau.visible
	$Interface/Grille.afficher(donnees)
	if not %Tableau.visible:
		dernier_titre = ""
		return
	var lignes: Array[Dictionary] = []
	var titre := "Tableau des scores"
	var position_humpty := -1
	if final:
		titre = partie.resultat.titre
		position_humpty = partie.resultat.get("position_humpty", -1)
		for ligne: Dictionary in partie.resultat.lignes:
			if etats.has(ligne.id):
				lignes.append(ligne)
	else:
		lignes.assign(classement)
	if titre != dernier_titre or lignes != dernier_classement or position_humpty != derniere_position_humpty:
		_afficher_classement(titre, lignes, position_humpty)
	if final and partie.journal and not tableau_final_affiche:
		tableau_final_affiche = true
		var details := PackedStringArray()
		for ligne in lignes:
			details.append("%s %d/%d" % [ligne.pseudo, ligne.eliminations, ligne.morts])
		print("Tableau final reçu : %s | %s" % [titre, ", ".join(details)])

func _afficher_classement(titre: String, lignes: Array[Dictionary], position_humpty := -1) -> void:
	dernier_titre = titre
	dernier_classement = lignes
	derniere_position_humpty = position_humpty
	%Titre.text = titre
	var grille: GridContainer = %Lignes
	for enfant in grille.get_children().slice(COLONNES):
		grille.remove_child(enfant)
		enfant.queue_free()
	for ligne in lignes:
		var gagnant: bool = ligne.get("gagnant", false)
		var nom: String = "★ " + ligne.pseudo if gagnant else ligne.pseudo
		var couleur: Color = ligne.couleur
		_cellule(nom, couleur.lightened(0.35), HORIZONTAL_ALIGNMENT_LEFT, 360)
		var couleur_score := Color.WHEAT if gagnant else Color.WHITE
		_cellule(str(ligne.eliminations), couleur_score, HORIZONTAL_ALIGNMENT_CENTER)
		_cellule(str(ligne.morts), couleur_score, HORIZONTAL_ALIGNMENT_CENTER)
	_afficher_humpty(position_humpty, 0)

func _afficher_humpty(position: int, colonne_nom: int) -> void:
	if position < 0:
		return
	var grille: GridContainer = %Lignes
	var debut := grille.get_child_count()
	var insertion := mini((position + 1) * grille.columns, debut)
	for colonne in grille.columns:
		var texte := "Humpty Dumpty" if colonne == colonne_nom else "—"
		var alignement := HORIZONTAL_ALIGNMENT_LEFT if colonne_nom == 0 and colonne == 0 else HORIZONTAL_ALIGNMENT_CENTER
		_cellule(texte, Color.WHEAT, alignement)
		grille.move_child(grille.get_child(debut + colonne), insertion + colonne)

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
	var medaille := preload("res://partie/fantomes.gd").medaille(ligne)
	return {"nom":ligne.pseudo if not medaille.is_empty() else Pilotes.nom_affiche(ligne.pseudo),
		"score":score,"moi":ligne.id == multiplayer.get_unique_id(),
		"pilote":pilote, "bot_medaille":medaille, "couleur":preload("res://partie/fantomes.gd").couleur(ligne)}

func ajouter_elimination(texte: String) -> void:
	if fil.size() == CAPACITE_FIL:
		fil.pop_front()
		echeances.pop_front()
	fil.append(texte)
	echeances.append(Time.get_ticks_msec()+int(DUREE_LIGNE*1000))

func vider_fil() -> void:
	fil.clear()
	echeances.clear()

func _actualiser_arbre() -> void:
	panneau_arbre.visible = not partie.course
	if partie.course:
		return
	var commandes := get_node("/root/Commandes")
	var gestionnaire := partie.get_node_or_null("Venerarbre")
	if not gestionnaire or not gestionnaire.has_method("possede"):
		panneau_arbre.hide()
		return
	var id := multiplayer.get_unique_id()
	var actif: bool = gestionnaire.est_actif(id)
	var charge: bool = gestionnaire.possede(id)
	if touches:
		touches.configurer_arbre(actif, charge and not actif)
		if pause_menu.visible or get_tree().paused: touches._relacher()
	for controle in gestionnaire.get_children():
		if controle.get_script() == preload("res://ui/venerarbre_controles.gd"):
			controle.tactile = touches
	panneau_arbre.visible = (actif or charge) and not pause_menu.visible
	jauge_arbre.visible = actif
	jauge_arbre.value = gestionnaire.secondes_restantes(id) if actif else 0
	etiquette_arbre.text = "Vénérarbre"
	if actif:
		etiquette_arbre.text += " · %.1f s" % jauge_arbre.value
	elif charge:
		etiquette_arbre.text += "\nPrêt · " + commandes.texte("venerarbre")
	# Même repère logique que les cartes du HUD, y compris avec le zoom du canevas.
	var e: float = $Interface/Grille.cadre.scale.x
	panneau_arbre.scale = Vector2.ONE * e * 1.45
	panneau_arbre.position = Vector2(80 if touches else 48, 270 if touches else 282) * e
	var camera := get_viewport().get_camera_3d()
	if gestionnaire.arbre_visible and camera and not actif and not charge and not pause_menu.visible:
		var direction: Vector3 = gestionnaire.position_arbre - camera.global_position
		var angle := wrapf(atan2(-direction.x, -direction.z) - camera.global_rotation.y, -PI, PI)
		var fleche := "↑" if absf(angle) < .35 else ("←" if angle > 0 else "→")
		# Le repère reste accessible sans masquer la route au centre de l’écran.
		panneau_arbre.visible = true
		etiquette_arbre.text = "Vénérarbre  %s %d m" % [fleche, roundi(direction.length())]
