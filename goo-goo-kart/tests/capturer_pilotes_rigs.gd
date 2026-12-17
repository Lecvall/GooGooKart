## Rendu GL Compatibility avec --fixed-fps 30 et un dossier absolu après --.
extends SceneTree

const PILOTES := preload("res://karts/pilotes.gd")
const A_PIED := preload("res://effets/pilote_a_pied.gd")
const FACE := Basis(Vector3.UP, PI)

var dossier: String
var erreurs := 0


func _initialize() -> void:
	executer.call_deferred()


func verifier(ok: bool, detail: String) -> void:
	if not ok:
		erreurs += 1
		push_error(detail)


func photo(nom: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var fichier := dossier.path_join(nom + ".png")
	verifier(root.get_texture().get_image().save_png(fichier) == OK, "Écriture de " + nom)


func galerie() -> void:
	var accueil := preload("res://tests/atelier_pilotes.tscn").instantiate()
	root.add_child(accueil)
	await photo("01-galerie")
	accueil.ouvrir(7)
	accueil.atelier.choisir(2)
	await photo("02-atelier")
	accueil.retour()
	accueil.free()


func menu() -> void:
	var grille = load("res://ui/grille_depart.gd").new()
	grille.url_annuaire = "http://127.0.0.1:1/salons"
	root.add_child(grille)
	grille.size = root.get_visible_rect().size
	await grille.vitrine.prete
	for i in 36:
		await process_frame
	await photo("03-accueil")
	grille.choix_pilote()
	for i in PILOTES.FICHES.size():
		grille._consulter_pilote(i)
		await process_frame
		verifier(grille.pilote_apercu == i, "Portrait de " + PILOTES.id(i))
	for i in 28:
		await process_frame
	await photo("04-portraits")
	grille.free()


func vitrines() -> void:
	# La vitrine de production est réservée à GooGoo. Injecter les huit scènes
	# dans des copies locales pour tester le mouvement réel du regard sur chacune.
	for i in PILOTES.FICHES.size():
		var vitrine = load("res://ui/vitrine/vitrine.gd").new()
		vitrine.reglages = vitrine.reglages.duplicate()
		vitrine.reglages.modele = PILOTES.FICHES[i].modele
		root.add_child(vitrine)
		vitrine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await vitrine.prete
		vitrine.kart.show()
		var tete: Node3D = vitrine.tete
		var avant := tete.basis
		for image in 3:
			await RenderingServer.frame_post_draw
		var source := vitrine.kart.get_node("Body/Driver/Personnage") as Node3D
		var os := source.find_child("Skeleton3D", true, false) as Skeleton3D
		var pivot := source.transform * os.get_bone_global_pose(os.find_bone("Tete"))
		verifier(not avant.is_equal_approx(tete.basis), "Regard mobile de " + PILOTES.id(i))
		verifier(pivot.is_equal_approx(tete.transform * Transform3D(FACE, Vector3.ZERO)),
				"Pivot de vitrine de " + PILOTES.id(i))
		print("Vitrine • ", PILOTES.id(i), " • ", tete.rotation)
		vitrine.free()


func circuit() -> void:
	var piste = load("res://modes/course/googoo/googoo.tscn").instantiate()
	root.add_child(piste)
	var camera := Camera3D.new()
	piste.add_child(camera)
	camera.current = true
	camera.fov = 34.0
	var depart: Transform3D = piste.repere(10.0)
	for groupe in 2:
		var karts: Array[Kart] = []
		for i in 4:
			var indice := groupe * 4 + i
			var kart := preload("res://karts/kart.tscn").instantiate() as Kart
			kart.skin = PILOTES.skin(indice)
			kart.en_course = true
			kart.couleur = Color(PILOTES.FICHES[indice].casque)
			kart.transform = depart.translated_local(Vector3((1.5-i)*2.1, .14, 0))
			var entree := KartInput.new()
			entree.gaz = .65
			kart.add_child(entree)
			kart.commandes = entree
			piste.add_child(kart)
			karts.append(kart)
		for i in 66:
			await physics_frame
		for kart in karts:
			kart.set_physics_process(false)
			var avance := (depart.affine_inverse() * kart.global_position).z
			verifier(kart.au_sol and avance < -2, "Avance de " + kart.skin.nom)
			print(kart.skin.nom, " • ", -avance, " m • sol ", kart.au_sol)
		var centre := karts[1].global_position.lerp(karts[2].global_position, .5)
		camera.global_position = centre + depart.basis * Vector3(1.6, 2.5, -8.8)
		camera.look_at(centre + Vector3.UP * .68)
		await photo("05-circuit" if groupe == 0 else "06-circuit")
		for kart in karts:
			kart.free()
	# Les corps rigides utilisent les mêmes visages et accessoires que Vénérarbre.
	for i in PILOTES.FICHES.size():
		var corps := A_PIED.new()
		corps.configurer(i)
		piste.add_child(corps)
		corps.global_transform = depart.translated_local(Vector3((3.5-i)*1.12, .02, 0))
		corps.animer(0, false, .24)
	camera.global_position = depart * Vector3(0, 1.75, -9.5)
	camera.look_at(depart * Vector3(0, .86, 0))
	await photo("07-a-pied")
	piste.free()


func executer() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().is_empty():
		printerr("Un affichage et un dossier de captures sont nécessaires.")
		quit(2)
		return
	dossier = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dossier)
	await galerie()
	await menu()
	await vitrines()
	await circuit()
	await process_frame
	print("Captures communes • %d erreur(s)" % erreurs)
	quit(int(erreurs > 0))
