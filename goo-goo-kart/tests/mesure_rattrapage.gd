extends SceneTree
## nice -n 10 godot --headless --fixed-fps 60 -s tests/mesure_rattrapage.gd
func _initialize() -> void:
	mesurer.call_deferred()

func mesurer() -> void:
	for cc in [150, 1000]:
		for objets in [false, true]:
			var ecart := 0.0
			var groupes := 0.0
			var victoires := 0
			var n := 0
			for piste in ["hmigo", "voie_lardon", "blocus_2", "googoo"]:
				for essai in 4:
					var temps := await courir(piste, cc, objets, essai)
					print(piste, " ", cc, " ", objets, " ", essai, " ", temps)
					if temps.has(0):
						quit(1)
						return
					ecart += (temps.max() - temps.min()) / 60.0
					if essai < 2:
						groupes += (temps.max() - temps.min()) / 60.0
					victoires += int(temps[-1] == temps.min())
					n += 1
			print("Moyenne %d %s %.3f s · dernier de grille vainqueur %d/%d" % [cc, objets, ecart/n, victoires, n])
			print("Groupés %.3f s · décalés %.3f s" % [2*groupes/n, 2*(ecart-groupes)/n])
	quit()

func courir(piste: String, cc: int, objets: bool, essai: int) -> Array:
	seed(441 + essai % 2)
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.joueurs_min = 1
	root.add_child(partie)
	partie.charger_course("res://modes/course/%s/%s.tscn" % [piste,piste], cc, false, objets)
	partie.get_node("Combat").hasard.seed = 770 + essai % 2
	var course: Node = partie.course
	course.balade_s = 0
	course.tours = 1
	await physics_frame
	partie.remplir_bots(3)
	await physics_frame
	partie.fin_ms = 0
	await physics_frame
	var temps := [0,0,0]
	for i in 3:
		var k: Kart = partie.get_node("Karts/" + str(-1-i))
		k.commandes.niveau = 2 - i
		if essai >= 2 and i > 0:
			k.set_physics_process(false)
	for tick in range(1, 12001):
		if essai >= 2 and tick in [120,240]:
			partie.get_node("Karts/-2" if tick == 120 else "Karts/-3").set_physics_process(true)
		await physics_frame
		for i in 3:
			if not temps[i] and course.pilotes[-1-i].temps:
				temps[i] = tick
		if not temps.has(0):
			break
	partie.queue_free()
	await process_frame
	await process_frame
	return temps
