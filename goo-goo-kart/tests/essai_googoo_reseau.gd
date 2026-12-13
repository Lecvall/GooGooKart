extends SceneTree
## Trois processus sur le même GOOGOO_PORT. Lancer le serveur avec
## --serveur-essai --mode course --piste res://modes/course/googoo/googoo.tscn
## puis un client sans argument et un autre avec --tardif après « CLIENT TARDIF ».

var partie: Node
var date_limite := 0
var erreur := 0


func _initialize() -> void:
	demarrer.call_deferred()


func demarrer() -> void:
	var args := OS.get_cmdline_user_args()
	var serveur := "--serveur-essai" in args
	var reseau := root.get_node("Reseau")
	if serveur:
		assert(reseau.ouvrir_serveur() == OK)
	else:
		reseau.AUTH.configurer_client(root.multiplayer, "", func(motif): push_error(motif))
	partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = serveur
	root.add_child(partie)
	if serveur:
		partie.set_physics_process(false)
		await scenario()
	else:
		root.multiplayer.connected_to_server.connect(func():
			partie.inscrire.rpc_id(1, "Tardif" if "--tardif" in args else "Premier", 0))
		assert(reseau.rejoindre("127.0.0.1") == OK)
		await observer("--tardif" in args)
		# Laisser le serveur publier le départ du spectateur au pilote encore connecté.
		if "--tardif" not in args:
			await create_timer(0.35).timeout
	# Arrêter la réception avant de libérer les cibles des RPC de position.
	root.multiplayer.multiplayer_peer.close()
	partie.queue_free()
	await process_frame
	quit(erreur)


func scenario() -> void:
	date_limite = Time.get_ticks_msec() + 15000
	await attendre(func(): return partie.places.size() == 1, "inscription initiale")
	var course: Node = partie.course
	course.commencer()
	partie._changer_phase("en_cours", 0)
	await create_timer(0.9).timeout
	for etat in [[2, 10.0, 10.0, false, false, 0.0], [3, 0.5, 21.5, false, false, 0.0],
			[3, 3.5, 24.5, true, false, 0.0], [3, 6.0, 27.0, true, true, 2.0]]:
		course.variante.appliquer(etat)
		course.publier()
		await create_timer(0.75).timeout
		if not collision_corrigee(etat[0], etat[3], etat[4]):
			push_error("État serveur incohérent %s" % [etat])
			erreur = 1
	print("CLIENT TARDIF")
	await attendre(func(): return partie.places.size() == 2, "inscription tardive")
	await create_timer(0.8).timeout
	course.commencer()
	await create_timer(0.8).timeout
	print("Serveur : trois états envoyés, arrivée tardive et nouvelle manche")


func observer(tardif: bool) -> void:
	date_limite = Time.get_ticks_msec() + 15000
	for etape in ([5, 1] if tardif else [1, 2, 3, 4, 5, 1]):
		var tour := mini(etape, 3)
		var ferme: bool = etape >= 4
		var fondu: bool = etape == 5
		await attendre(func():
			if not partie.course:
				return false
			var v: Node = partie.course.variante
			return v.phase == tour and v.acces_ferme == ferme and v.pont_fondu == fondu,
			"phase %d reçue" % tour)
		await physics_frame
		await physics_frame
		if not collision_corrigee(tour, ferme, fondu):
			push_error("Collisions ou ralentissement incorrects sur le client en phase %d" % tour)
			erreur = 1
			quit(erreur)
			return
		print("Client : phase %d, fermé %s, pont fondu %s, accès, sol, turbo et flaque vérifiés" % [tour, ferme, fondu])


func attendre(condition: Callable, etiquette: String) -> void:
	while not condition.call():
		if Time.get_ticks_msec() > date_limite:
			push_error("Délai dépassé : " + etiquette)
			erreur = 1
			quit(erreur)
			return
		await create_timer(0.05).timeout


func collision_corrigee(tour: int, ferme: bool, fondu: bool) -> bool:
	var variante: Node = partie.course.variante
	var espace := (partie.course.piste as Path3D).get_world_3d().direct_space_state
	var milieu: Vector3 = variante.PONT.sample_baked(variante.PONT.get_baked_length() * 0.5)
	var sol := espace.intersect_ray(PhysicsRayQueryParameters3D.create(milieu + Vector3.UP, milieu - Vector3.UP * 3, 1))
	var pose: Transform3D = variante.jardin.barrage.transform
	var mur := espace.intersect_ray(PhysicsRayQueryParameters3D.create(
		pose * Vector3(0, 1.0, 2), pose * Vector3(0, 1.0, -2), 1))
	var grille: StaticBody3D = variante.jardin.grille
	var obstacle := espace.intersect_ray(PhysicsRayQueryParameters3D.create(
		grille.transform * Vector3(0, 1, 2), grille.transform * Vector3(0, 1, -2), 1))
	return (sol.is_empty() == fondu and mur.is_empty() != ferme
		and grille.visible == (tour < 3) and obstacle.is_empty() == (tour == 3)
		and variante.jardin.voie_secours.visible == (tour == 3)
		and variante.jardin.barrage.visible == ferme
		and variante.jardin.barrage_sortie.visible == fondu
		and variante.jardin.pont.visible != fondu
		and variante.jardin.gerbe.visible == (tour >= 2)
		and variante.jardin.taches[0].visible == (tour >= 2)
		and variante.jardin.turbo_pont.visible != fondu
		and variante.jardin.turbo_pont.collision_mask == (0 if fondu else 2)
		and variante.ralentit(Vector3(56, 0.15, 5)) == (tour >= 2))
