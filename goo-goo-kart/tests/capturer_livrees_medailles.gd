extends SceneTree
## Rendu réel, circuit et éclairage du jeu, sans serveur ni données de compte.
## godot --path goo-goo-kart --audio-driver Dummy --resolution 1920x1080 --fixed-fps 60 -s res://tests/capturer_livrees_medailles.gd -- /tmp/livrees
const PILOTES := preload("res://karts/pilotes.gd")
const KART := preload("res://karts/kart.tscn")
const MEDAILLES := ["or", "argent", "bronze", "diamant"]
const NOMS := ["Original", "Cryo-rallye", "Fonderie", "Cristal"]
const COULEURS := [Color("ffce4d"), Color("a6ddfa"), Color("e6a079"), Color("52efff")]
const DESCRIPTIONS := [
	"Finition or historique, conservée intégralement.",
	"Acier froid brossé, doubles bandes marine et filets glacés.",
	"Bronze cuivré, bande chocolat, patine vert-de-gris et rivets.",
	"Facettes cyan et bleu profond, arêtes de cristal, losange sur le nez.",
]
var dossier: String
var piste: Path3D
var camera: Camera3D
var scene: Node3D
var titrage: CanvasLayer
var karts: Array[Kart] = []
var erreurs := 0


func _initialize() -> void:
	executer.call_deferred()


func texte(contenu: String, position: Vector2, taille: int, couleur := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = contenu
	label.position = position
	label.add_theme_font_override("font", preload("res://ui/hud/LiberationSans-Bold.ttf"))
	label.add_theme_font_size_override("font_size", taille)
	label.add_theme_color_override("font_color", couleur)
	label.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.04, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 3)
	titrage.add_child(label)
	return label


func titres(titre: String, sous_titre: String) -> void:
	for enfant in titrage.get_children():
		enfant.free()
	texte("GOOGOOKART  /  ATELIER DES FANTÔMES", Vector2(64, 42), 22, Color("e5e9f4"))
	texte(titre, Vector2(60, 75), 48)
	texte(sous_titre, Vector2(64, 140), 23, Color("e5e9f4"))
	texte("Circuit GooGoo  •  Éclairage du jeu  •  Compatibility / GLES3", Vector2(64, 1018), 20)


func creer_kart(finition: String, indice: int, pose: Transform3D) -> Kart:
	var kart := KART.instantiate() as Kart
	kart.skin = PILOTES.skin(indice)
	kart.en_course = true
	kart.fantome = true
	kart.collision_layer = Kart.CALQUE_FANTOME
	kart.collision_mask = 1
	kart.transform = pose
	var rig := kart.get_node("KartRig") as KartRig
	rig.dore = finition == "or"
	rig.medaille = finition if finition != "or" else ""
	scene.add_child(kart)
	kart.set_physics_process(false)
	karts.append(kart)
	return kart


func nettoyer() -> void:
	for kart in karts:
		kart.free()
	karts.clear()


func cadrer(pose: Transform3D, recul: Vector3, cible: Vector3, fov := 38.0) -> void:
	camera.fov = fov
	camera.global_position = pose * recul
	camera.look_at(pose * cible)


func photo(nom: String) -> void:
	for i in 4:
		await process_frame
		await RenderingServer.frame_post_draw
	var erreur := root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))
	if erreur != OK:
		erreurs += 1
	print("CAPTURE ", nom, " : ", erreur)


func executer() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().is_empty():
		printerr("Un affichage et un dossier de captures sont nécessaires.")
		quit(2)
		return
	dossier = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dossier)
	var taille := (OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "1920x1080").split("x")
	root.size = Vector2i(int(taille[0]), int(taille[1]))
	root.content_scale_size = Vector2i(1920, 1080)
	scene = Node3D.new()
	root.add_child(scene)
	piste = preload("res://modes/course/googoo/googoo.tscn").instantiate()
	scene.add_child(piste)
	camera = Camera3D.new()
	scene.add_child(camera)
	camera.current = true
	titrage = CanvasLayer.new()
	root.add_child(titrage)
	var pose: Transform3D = piste.repere(10.0)
	# Une même scène, une même pose, une même lumière pour les quatre finitions.
	for i in MEDAILLES.size():
		creer_kart(MEDAILLES[i], 6, pose.translated_local(Vector3((i - 1.5) * 2.05, 0.03, 0)))
	cadrer(pose, Vector3(2.0, 3.4, -9.4), Vector3(0, 0.55, 0), 42.0)
	titres("Or, Argent, Bronze et Diamant", "Carbo-man  •  Transparence du fantôme : 0,22")
	for i in MEDAILLES.size():
		var point := camera.unproject_position(karts[i].global_position + Vector3(0, 0.02, -1.65))
		texte(MEDAILLES[i].to_upper() + "  /  " + NOMS[i].to_upper(), point - Vector2(160, 0), 24, COULEURS[i])
	await photo("01-comparatif-carbo")
	nettoyer()
	for i in MEDAILLES.size():
		var finition: String = MEDAILLES[i]
		creer_kart(finition, 6, pose.translated_local(Vector3.UP * 0.03))
		cadrer(pose, Vector3(2.5, 1.8, -3.2), Vector3(0, 0.55, -0.02), 36.0)
		titres("Bot " + finition + " · " + NOMS[i], DESCRIPTIONS[i])
		texte("CARBO-MAN  /  TRANSPARENCE 0,22", Vector2(64, 965), 24, COULEURS[i])
		await photo("02-" + finition + "-carbo")
		nettoyer()
	# Profil arrière pour vérifier les bandes sur la carrosserie en poursuite.
	for i in 2:
		creer_kart(["argent", "diamant"][i], 6, pose.translated_local(Vector3((i - 0.5) * 2.5, 0.03, 0)))
	cadrer(pose, Vector3(-2.2, 2.6, 6.0), Vector3(0, 0.55, 0), 39.0)
	titres("Argent et Diamant · Vue de poursuite", "Motifs de flancs et armatures contrastées  •  Pilote et pneus conservés  •  Transparence 0,22")
	await photo("03-poursuite-carbo")
	nettoyer()
	# Trois planches avec les huit modèles réellement instanciés.
	pose = piste.repere(24.0)
	for finition in ["argent", "bronze", "diamant"]:
		for i in PILOTES.FICHES.size():
			creer_kart(finition, i, pose.translated_local(Vector3((i % 4 - 1.5) * 2.15, 0.03, floorf(i / 4.0) * 3.2)))
		cadrer(pose, Vector3(3.0, 5.0, -9.0), Vector3(0, 0.65, 1.4), 47.0)
		titres("Bot " + finition + " · Les huit pilotes", "GooGoo · Aléatoire · Hmigo · Rémy · Margeniol II · Vinaigre · Carbo-man · DJ Alpinus  /  Transparence 0,22")
		await photo("04-" + finition + "-tous-pilotes")
		nettoyer()
	# Conduite réelle : quatre karts avec la physique standard, même accélérateur.
	pose = piste.repere(10.0)
	var departs: Array[Vector3] = []
	for i in MEDAILLES.size():
		var kart := creer_kart(MEDAILLES[i], 6, pose.translated_local(Vector3((i - 1.5) * 2.4, 0.15, 0)))
		var entree := KartInput.new()
		entree.gaz = 0.65
		kart.add_child(entree)
		kart.commandes = entree
		kart.set_physics_process(true)
		departs.append(kart.position)
	for i in 100:
		await physics_frame
	for i in MEDAILLES.size():
		var avance := departs[i].distance_to(karts[i].position)
		print("PISTE ", MEDAILLES[i], " : avance=", avance, " au_sol=", karts[i].au_sol, " vitesse=", karts[i].vitesse_avant)
		if avance < 5.0 or not karts[i].au_sol:
			erreurs += 1
		karts[i].set_physics_process(false)
	var suivi := Transform3D(karts[1].basis, karts[1].position)
	cadrer(suivi, Vector3(2.4, 3.3, -8.3), Vector3(0, 0.55, 0), 41.0)
	titres("Quatre fantômes en piste", "Conduite réelle  •  Physique standard  •  Même accélérateur  •  Transparence 0,22")
	await photo("05-course-reelle-carbo")
	print("LIVRÉES RENDU : ", erreurs, " échecs. Captures : ", dossier)
	scene.queue_free()
	await process_frame
	await capturer_depart_commun()
	quit(int(erreurs > 0))


func capturer_depart_commun() -> void:
	# Fabrique réelle de Partie : noms, couleurs et décalages de l'intégration.
	var partie: Node3D = load("res://partie/partie.tscn").instantiate()
	root.add_child(partie)
	partie.set_physics_process(false)
	partie.charger_course("res://modes/course/googoo/googoo.tscn", 150, false, false)
	partie.course.set_process(false)
	# La planche évalue le rendu sans ouvrir un salon ou un compte.
	partie.get_node("Karts").child_entered_tree.disconnect(partie._apparition)
	var pose: Transform3D = partie.course.piste.grille[0].transform
	var joueur := partie._creer_kart([1, "Joueur GooGoo", 0, pose, 0, true, false, ""]) as Kart
	partie.get_node("Karts").add_child(joueur)
	joueur.set_physics_process(false)
	joueur.get_node("Synchronisation").set_physics_process(false)
	var fantomes: Array[Kart] = []
	for i in MEDAILLES.size():
		var finition: String = MEDAILLES[i]
		var kart := partie._creer_kart([-101 - i, "Bot " + finition, 0, pose, 6, true, finition == "or", finition]) as Kart
		partie.get_node("Karts").add_child(kart)
		kart.set_physics_process(false)
		kart.get_node("Synchronisation").set_physics_process(false)
		fantomes.append(kart)
		var nom := kart.get_node("Pseudo/Nom") as Label3D
		var attendu := "Bot " + finition + " · Fantôme"
		var couleur: Color = partie.Fantomes.COULEURS[finition]
		couleur.a = nom.modulate.a
		if nom.text != attendu or not nom.modulate.is_equal_approx(couleur) or not is_equal_approx(kart.get_node("Pseudo").position.y, 1.65 + i * 0.34):
			erreurs += 1
			printerr("ÉCHEC ÉTIQUETTE ", finition, " texte=", nom.text, " couleur=", nom.modulate)
	titres("Départ commun · Le joueur reste visible", "Quatre fantômes superposés  •  Atténuation locale de proximité  •  Noms réels et décalages de Partie")
	await photo("06-depart-commun-joueur-degage")
	verifier_etiquettes(fantomes, "départ commun")
	for kart in fantomes:
		var mat: Material = kart.get_node("KartRig").modele.get_node("Body/Carrosserie").get_active_material(0)
		var alpha: float = mat.albedo_color.a if mat is BaseMaterial3D else mat.get_shader_parameter("opacite_fantome")
		print("DÉPART ", kart.get_node("Pseudo").text, " alpha=", alpha)
		if alpha > 0.05:
			erreurs += 1
	var positions := [Vector3(-3.15, 0, -7), Vector3(-1, 0, -7), Vector3(1, 0, -7), Vector3(3.15, 0, -7)]
	for i in MEDAILLES.size():
		fantomes[i].global_transform = pose.translated_local(positions[i])
		fantomes[i].reset_physics_interpolation()
	await create_timer(0.7).timeout
	await RenderingServer.frame_post_draw
	titres("Quatre fantômes ensemble · Vue du joueur", "Or, argent, bronze, diamant  •  Opacité rétablie dès l'éloignement  •  Même caméra et éclairage de jeu")
	await photo("07-quatre-fantomes-vue-joueur")
	verifier_etiquettes(fantomes, "éloignement")
	for kart in fantomes:
		var mat: Material = kart.get_node("KartRig").modele.get_node("Body/Carrosserie").get_active_material(0)
		var alpha: float = mat.albedo_color.a if mat is BaseMaterial3D else mat.get_shader_parameter("opacite_fantome")
		if alpha < 0.77:
			erreurs += 1
	print("DÉPART COMMUN : ", erreurs, " échecs cumulés ; noms/couleurs/décalages réels et opacité réversible.")
	partie.queue_free()
	await process_frame

func verifier_etiquettes(fantomes: Array[Kart], etape: String) -> void:
	var vue := root.get_camera_3d()
	var rects: Array[Rect2] = []
	for kart in fantomes:
		var etiquette := kart.get_node("Pseudo") as Node3D
		var nom := etiquette.get_node("Nom") as Label3D
		var fond := etiquette.get_node("Fond") as Sprite3D
		var demi_taille := Vector2(fond.scale.x, fond.scale.y) * fond.pixel_size * etiquette.scale.x * 0.5
		var centre := etiquette.global_position
		var gauche := vue.unproject_position(centre - vue.global_basis.x * demi_taille.x + vue.global_basis.y * demi_taille.y)
		var droite := vue.unproject_position(centre + vue.global_basis.x * demi_taille.x - vue.global_basis.y * demi_taille.y)
		var boite := Rect2(gauche, droite - gauche)
		if not nom.is_visible_in_tree() or not root.get_visible_rect().encloses(boite):
			erreurs += 1
			printerr("ÉCHEC ", etape, " : étiquette hors cadre ", nom.text)
		for precedente in rects:
			if boite.intersects(precedente):
				erreurs += 1
				printerr("ÉCHEC ", etape, " : chevauchement ", nom.text)
		rects.append(boite)
