extends SceneTree
## Trois processus sur le même GOOGOO_PORT. Lancer le serveur avec
## --serveur-essai --mode course --piste res://modes/course/googoo/googoo.tscn
## puis un client sans argument et un autre avec --tardif après « CLIENT TARDIF ».

var partie: Node
var date_limite := 0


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
	partie.queue_free()
	await process_frame
	quit()


func scenario() -> void:
	date_limite = Time.get_ticks_msec() + 15000
	await attendre(func(): return partie.places.size() == 1, "inscription initiale")
	var course: Node = partie.course
	course.commencer()
	partie._changer_phase("en_cours", 0)
	await create_timer(0.9).timeout
	var variante: Node = course.variante
	variante.appliquer([2, 10.0, 10.0, false, false, 0.0])
	course.publier()
	await create_timer(0.9).timeout
	variante.appliquer([3, 5.0, 26.0, true, true, 2.0])
	course.publier()
	print("CLIENT TARDIF")
	await attendre(func(): return partie.places.size() == 2, "inscription tardive")
	await create_timer(0.8).timeout
	course.commencer()
	await create_timer(0.8).timeout
	print("Serveur : trois états envoyés, arrivée tardive et nouvelle manche")


func observer(tardif: bool) -> void:
	date_limite = Time.get_ticks_msec() + 15000
	for tour in ([3, 1] if tardif else [1, 2, 3, 1]):
		await attendre(func(): return partie.course and partie.course.variante.phase == tour, "phase %d reçue" % tour)
		await physics_frame
		await physics_frame
		if not collision_corrigee(tour):
			push_error("Collisions ou ralentissement incorrects sur le client en phase %d" % tour)
			quit(1)
			return
		print("Client : phase %d, barrière, sol du pont et flaque vérifiés" % tour)


func attendre(condition: Callable, etiquette: String) -> void:
	while not condition.call():
		if Time.get_ticks_msec() > date_limite:
			push_error("Délai dépassé : " + etiquette)
			quit(1)
			return
		await create_timer(0.05).timeout


func collision_corrigee(tour: int) -> bool:
	var variante: Node = partie.course.variante
	var espace := (partie.course.piste as Path3D).get_world_3d().direct_space_state
	var milieu: Vector3 = variante.PONT.sample_baked(variante.BARRIERE + 7.0)
	var sol := espace.intersect_ray(PhysicsRayQueryParameters3D.create(milieu + Vector3.UP, milieu - Vector3.UP * 3, 1))
	var pose: Transform3D = variante.jardin.barrage.transform
	var mur := espace.intersect_ray(PhysicsRayQueryParameters3D.create(
		pose * Vector3(0, 1.0, 2), pose * Vector3(0, 1.0, -2), 1))
	return (sol.is_empty() == (tour == 3) and mur.is_empty() == (tour < 3)
		and variante.ralentit(Vector3(56, 0.15, 5)) == (tour >= 2))
