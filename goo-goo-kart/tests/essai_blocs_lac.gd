extends SceneTree
## godot --headless --path goo-goo-kart --fixed-fps 60 -s res://tests/essai_blocs_lac.gd

class Pilote extends KartInput:
	func lire(_delta: float) -> void:
		gaz = 1.0

var lac := preload("res://arenes/lac/lac.tscn").instantiate()
var kart := preload("res://karts/kart.tscn").instantiate() as Kart
var erreurs := 0


func _initialize() -> void:
	essayer.call_deferred()


func verifier(ok: bool, message: String) -> void:
	if not ok:
		erreurs += 1
		printerr(message)


func essayer() -> void:
	root.add_child(lac)
	kart.commandes = Pilote.new()
	kart.add_child(kart.commandes)
	root.add_child(kart)
	await physics_frame
	var bloc := lac.get_node("Blocs/Bloc2") as Node3D
	# Le kart vise le bout de la grande face du bloc tourné. Vérifier la
	# collision indépendamment de la casse, qui peut supprimer le mur avant le choc.
	lancer(bloc, Vector3(0.5, 0.01, 5.6), Vector3(0.6, 0, -0.8), 14.0)
	var contact := KinematicCollision3D.new()
	verifier(kart.test_move(kart.global_transform, kart.velocity * 0.4, contact)
			and bloc.is_ancestor_of(contact.get_collider()) and -kart.velocity.dot(contact.get_normal()) > 10.0,
			"La trajectoire doit heurter franchement la face réelle.")
	var capteur := bloc.get_node("Declencheur") as Area3D
	var entre := false
	for i in 24:
		await physics_frame
		if not entre and capteur.overlaps_body(kart):
			entre = true
			var rayon := (bloc.global_position - kart.global_position).slide(Vector3.UP).normalized()
			verifier(kart.velocity.dot(rayon) < 10.0, "Le test vers le centre aurait dû manquer ce choc.")
	verifier(entre and lac.blocs_brises == 2 and not bloc.visible, "Impact de biais manqué sur le bloc 2.")
	lac.reinitialiser_decor()
	verifier(lac.blocs_brises == 0 and bloc.visible and capteur.monitoring, "Remise à zéro incomplète.")

	# À 45° le kart standard roule à 14 m/s mais sa composante normale
	# n'atteint que 9,9 m/s. Commencer lentement dans le capteur puis accélérer.
	lancer(bloc, Vector3(1.7, 0.01, 3.35), Vector3(1, 0, -1).normalized(), 3.0)
	for i in 3:
		await physics_frame
	verifier(capteur.overlaps_body(kart) and not lac.blocs_brises, "Entrée lente dans le capteur.")
	kart.velocity = -kart.global_basis.z * 14.0
	for i in 10:
		await physics_frame
	verifier(lac.blocs_brises == 2, "Impact à 45° manqué après accélération dans le capteur.")
	lac.reinitialiser_decor()

	# Premier déplacement déjà au contact, avant la mise à jour des chevauchements.
	lancer(bloc, Vector3(0, 0.001, 2.95), Vector3.FORWARD, 14.0)
	await physics_frame
	verifier(kart.velocity.dot(bloc.global_basis.z) > 0.0, "Le kart doit déjà avoir rebondi.")
	await physics_frame
	verifier(lac.blocs_brises == 2, "La vitesse après rebond a masqué le choc.")
	lac.reinitialiser_decor()

	lancer(bloc, Vector3(0, 0.01, 3.5), Vector3.FORWARD, 4.0)
	for i in 14:
		await physics_frame
	verifier(lac.blocs_brises == 0 and kart.velocity.length() < 4.0, "Le bloc doit arrêter un kart lent.")
	lancer(bloc, Vector3(0, 0.01, 3.0), Vector3.BACK, 14.0)
	for i in 8:
		await physics_frame
	verifier(lac.blocs_brises == 0, "Casse en s’éloignant du bloc.")
	lancer(bloc, Vector3(-7, 0.01, 2.65), Vector3.RIGHT, 14.0)
	for i in 60:
		await physics_frame
	verifier(lac.blocs_brises == 0, "Casse en longeant la face sans la toucher.")

	bloc = lac.get_node("Blocs/Bloc1")
	lancer(bloc, Vector3(6, 0.01, 0), Vector3.LEFT, 14.0)
	for i in 12:
		await physics_frame
	verifier(lac.blocs_brises == 1, "Impact manqué sur la petite face du bloc 1.")
	kart.free()
	lac.free()
	print("Blocs du Lac gelé : %d erreur(s)" % erreurs)
	quit(int(erreurs > 0))


func lancer(bloc: Node3D, origine: Vector3, direction: Vector3, vitesse: float) -> void:
	var cap := bloc.global_basis * direction
	kart.reapparaitre(Transform3D(Basis.looking_at(cap), bloc.to_global(origine)))
	kart.velocity = cap * vitesse
