extends Node

var partie
var kart: Kart
var age := 0.0
var recule := false
var lance := false
var captures := {}
var dossier := ""
var depart: Vector3
var verifie := false
var precedent := Vector3.ZERO
var pas_max := 0.0
var decompte := PackedStringArray()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--captures-course")
	if i >= 0 and i+1 < args.size():
		dossier = args[i+1]

func capture(nom: String) -> void:
	if dossier.is_empty() or captures.has(nom):
		return
	captures[nom] = true
	var vue_grille: Camera3D
	var habituelle := get_viewport().get_camera_3d()
	if nom == "grille":
		var grille: Array = partie.course.piste.grille
		var point: Transform3D = grille[3].global_transform
		vue_grille = Camera3D.new()
		add_child(vue_grille)
		vue_grille.global_position = point * Vector3(12,14,12)
		vue_grille.look_at(point.origin)
		vue_grille.current = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dossier.path_join(nom+".png"))
	if vue_grille:
		habituelle.current = true
		vue_grille.queue_free()

func _physics_process(delta: float) -> void:
	if not partie.course or not is_instance_valid(kart):
		return
	var c = partie.course
	var a: bool = kart.get_node("Pseudo").text == "A"
	if partie.phase == "depart":
		var affiche: String = partie.hud.get_node("%Chrono").text
		if affiche in ["3","2","1"] and affiche not in decompte:
			decompte.append(affiche)
		if not verifie:
			depart = kart.position
			verifie = true
		if kart.position.distance_to(depart) > 0.01 or not kart.course_bloquee:
			push_error("Déplacement avant le départ")
		if partie._temps_restant_ms() < 2000:
			capture("grille")
		lance = false
		return
	if partie.phase == "scores":
		capture("resultats")
		if partie.hud.tableau_final_affiche and not captures.has("tableau_trace"):
			var grille: GridContainer = partie.hud.get_node("%Lignes")
			var nombre := grille.get_child_count() / grille.columns - 1
			print("Déplacement maximal par pas : %.3f m" % pas_max)
			print("Tableau course affiché : %d pilotes" % nombre)
			captures.tableau_trace = true
		return
	if partie.phase != "en_cours":
		return
	if not lance:
		print("Grille immobile ",verifie," · décompte ", ",".join(decompte))
		lance = true
		age = 0
		recule = a
		precedent = kart.position
	pas_max = maxf(pas_max, kart.position.distance_to(precedent))
	precedent = kart.position
	if not captures.has("popups_trace"):
		for fenetre: Control in partie.hud.rectangles:
			if fenetre.is_visible_in_tree():
				captures.popups_trace = true
				print("Fenêtre d’effet visible en course")
				capture("popups")
				break
	age += delta
	if kart.course_bloquee:
		return
	var longueur: float = c.piste.curve.get_baked_length()
	# Reculer derrière le dernier checkpoint, le franchir puis couper la ligne
	# sans passer le premier. Le serveur doit encore attendre le checkpoint 1.
	# Comme un vrai client, ne piloter que les entrées, jamais la pose.
	var distance: float = c.abscisse(kart.position)
	if recule and distance < c.piste.distances[-1] - 2.0:
		recule = false
	var avance := -4.0 if recule else 7.0
	var cible: Vector3 = c.piste.to_global(c.piste.curve.sample_baked(fposmod(distance + avance, longueur)))
	if a:
		# Prendre la file extérieure, même si B a déjà pris les cubes centraux.
		cible -= c.piste.repere(distance + avance).basis.x * 3.2
	var local := kart.to_local(cible)
	var angle := atan2(local.x, local.z if recule else -local.z)
	Input.action_release("p1_accelerer" if recule else "p1_freiner")
	Input.action_press("p1_freiner" if recule else "p1_accelerer", 1.0 if a else 0.65)
	Input.action_release("p1_gauche" if angle > 0 else "p1_droite")
	Input.action_press("p1_droite" if angle > 0 else "p1_gauche", minf(1, absf(angle) * 2.6))
	for e: Dictionary in c.lignes:
		if e.id == multiplayer.get_unique_id():
			if a and not recule and distance > 3 and distance < 12 and not captures.has("raccourci"):
				captures.raccourci = true
				if e.tour != 1 or e.porte != 0:
					push_error("Raccourci accepté")
				else:
					print("Dernier checkpoint et ligne franchis sans valider le tour")
			if e.inverse:
				if not captures.has("inverse_trace"):
					print("Mauvais sens détecté")
					captures.inverse_trace = true
				if age > 1:
					capture("mauvais-sens")
			elif e.meilleur > 0 and not e.temps:
				capture("hud")
			if e.tour == 2 and not captures.has("tour_trace"):
				captures.tour_trace = true
				print("Tour 2 validé")
			if partie.get_node("Combat").etats.get(e.id,{}).get("arme","") == "Salve de pop-ups":
				partie.get_node("Combat").demander_tir(kart)
