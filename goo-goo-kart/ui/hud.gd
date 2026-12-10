extends CanvasLayer

signal quitter

const Pilotes := preload("res://karts/pilotes.gd")

const CAPACITE_FIL := 5
const DUREE_LIGNE := 4.0
const COLONNES := 3

const INTERVALLE_POPUP := 0.16
const NB_POPUPS := 25
const POPUP := preload("res://effets/popup.tscn")
const BULLE := preload("res://effets/remy_bulle.tscn")
const PIXEL := preload("res://effets/mine_ecran.tscn")
const TIRAGE := preload("res://effets/aleatoire_hud.tscn")
const FLASH := preload("res://effets/kart_flash.tscn")
var rectangles: Array[Control] = []
var age_popups := 0.0
var pixel: Control
var ordre: Control
var tirage_visuel: Control
var flash: ColorRect
var dernier_ordre := -1
var dernier_tirage := 0

func _ready() -> void:
	pixel = PIXEL.instantiate()
	ordre = BULLE.instantiate()
	tirage_visuel = TIRAGE.instantiate()
	flash = FLASH.instantiate()
	for interface: Control in [pixel, ordre, tirage_visuel, flash]:
		$Interface.add_child(interface)
		interface.hide()
	for i in NB_POPUPS:
		var rect: Control = POPUP.instantiate()
		$Interface.add_child(rect)
		rect.hide()
		rectangles.append(rect)

func _effets(delta: float) -> void:
	var pouvoirs := partie.get_node("Pouvoirs")
	var id := multiplayer.get_unique_id()
	var fiche := Pilotes.fiche_par_id(pouvoirs.pilotes.get(id, &""))
	if not fiche.is_empty():
		var secondes: int = pouvoirs.secondes_recharge(id)
		var titre: String = fiche.pouvoir
		var recharge := Pilotes.texte_recharge(fiche)
		if not recharge.is_empty():
			var statut := "%d s" % secondes if secondes > 0 else "Prêt"
			titre = "F / Y · %s · %s" % [titre, statut]
		%Pouvoir.text = titre
		var effet: String = fiche.effet
		if fiche.id == &"aleatoire":
			var tirage := Pilotes.fiche_par_id(pouvoirs.prochain.get(id, &""))
			if not tirage.is_empty():
				effet += "\nTirage annoncé · " + tirage.pouvoir
		%Effet.text = effet
		%Effet.visible = not effet.is_empty()
		%Recharge.text = recharge
		%Recharge.visible = not recharge.is_empty()
	pixel.visible = pouvoirs.actif(id, "ecran_pixelise")
	var local: Kart = pouvoirs.kart(id)
	var commande := local.ordre if local else -1
	var taille: Vector2 = $Interface.size
	ordre.position = Vector2((taille.x - ordre.size.x) / 2, taille.y * .30)
	if commande != dernier_ordre:
		dernier_ordre = commande
		if commande >= 0:
			ordre.call("jouer", pouvoirs.ORDRES[commande], Color.WHITE)
		else:
			ordre.hide()
	tirage_visuel.position = Vector2((taille.x - tirage_visuel.size.x) / 2, taille.y * .21)
	if pouvoirs.debut_tirage != dernier_tirage:
		dernier_tirage = pouvoirs.debut_tirage
		tirage_visuel.call("jouer", pouvoirs.tirage_affiche, Color("#dcb8ff"))
	if Time.get_ticks_msec() - dernier_tirage > 1750:
		tirage_visuel.hide()
	var age_coup: float = (Time.get_ticks_msec() - partie.get_node("Combat").dernier_coup_local) / 1000.0
	flash.visible = age_coup < .27
	flash.modulate.a = 1 - clampf(age_coup / .27, 0, 1)
	if pouvoirs.actif(id, "popups"):
		age_popups += delta
		for i in mini(NB_POPUPS, 1 + floori(age_popups / INTERVALLE_POPUP)):
			var rect := rectangles[i]
			if rect.visible:
				continue
			rect.size = taille * Vector2(randf_range(.15,.43),randf_range(.12,.38))
			rect.position = (taille - rect.size) * Vector2(randf(),randf())
			rect.call("jouer", ["ALERTE !", "MESSAGE", "SURPRISE !"][i % 3], Color.from_hsv(randf(),.66,.97,.94))
			rect.pivot_offset = rect.size / 2
			rect.scale = Vector2.ONE * .71
			var rebond := rect.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			rebond.tween_property(rect, "scale", Vector2.ONE, .22)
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
	var etats: Dictionary = partie.get_node("Combat").etats
	var etat: Dictionary = etats.get(multiplayer.get_unique_id(), {})
	var pv: int = etat.get("pv", 100)
	var arme: String = etat.get("arme", "")
	%PV.text = "%d / 100 PV" % pv
	%Sante.value = pv
	%Arme.text = "Arme · %s" % ("Aucune" if arme.is_empty() else arme)
	%Eliminations.text = "Éliminations · %d" % etat.get("eliminations", 0)
	if partie.course:
		preload("res://modes/course/affichage.gd").actualiser(self, partie)
		return
	var secondes := ceili(partie._temps_restant_ms() / 1000.0)
	var final: bool = partie.phase == "scores"
	match partie.phase:
		"attente":
			%Chrono.text = "En attente de joueurs"
		"en_cours":
			%Chrono.text = "%02d:%02d" % [floori(secondes / 60.0), secondes % 60]
		"scores":
			%Chrono.text = "Fin de manche · %d s" % secondes
	if not final:
		tableau_final_affiche = false
	%Tableau.visible = final or (partie.phase == "en_cours" and Input.is_action_pressed("p1_tableau_scores"))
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
		lignes = partie.classement()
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
		_cellule(nom, couleur.lightened(0.35), HORIZONTAL_ALIGNMENT_LEFT)
		var couleur_score := Color.WHEAT if gagnant else Color.WHITE
		_cellule(str(ligne.eliminations), couleur_score, HORIZONTAL_ALIGNMENT_CENTER)
		_cellule(str(ligne.morts), couleur_score, HORIZONTAL_ALIGNMENT_CENTER)

func _cellule(texte: String, couleur: Color, alignement: HorizontalAlignment) -> void:
	var cellule := Label.new()
	cellule.text = texte
	cellule.horizontal_alignment = alignement
	cellule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cellule.add_theme_color_override("font_color", couleur)
	%Lignes.add_child(cellule)

func ajouter_elimination(texte: String) -> void:
	if %Fil.get_child_count() == CAPACITE_FIL:
		_retirer_ligne(%Fil.get_child(0))
	var ligne := Label.new()
	ligne.text = texte
	ligne.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ligne.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ligne.add_theme_color_override("font_shadow_color", Color.BLACK)
	ligne.add_theme_constant_override("shadow_offset_x", 1)
	ligne.add_theme_constant_override("shadow_offset_y", 2)
	%Fil.add_child(ligne)
	var minuteur := Timer.new()
	minuteur.one_shot = true
	ligne.add_child(minuteur)
	minuteur.timeout.connect(_retirer_ligne.bind(ligne))
	minuteur.start(DUREE_LIGNE)

func vider_fil() -> void:
	for ligne: Label in %Fil.get_children():
		_retirer_ligne(ligne)

func _retirer_ligne(ligne: Label) -> void:
	%Fil.remove_child(ligne)
	ligne.queue_free()
