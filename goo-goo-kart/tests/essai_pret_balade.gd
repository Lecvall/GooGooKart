extends SceneTree
## godot --headless --fixed-fps 60 -s tests/essai_pret_balade.gd

var erreurs := 0

func _initialize() -> void:
	essayer.call_deferred()

func verifier(ok: bool, texte: String) -> void:
	if not ok:
		erreurs += 1
		push_error(texte)

func essayer() -> void:
	var partie: Node = (load("res://partie/partie.tscn") as PackedScene).instantiate()
	root.add_child(partie)
	partie.set_physics_process(false)
	partie.serveur = true
	partie.charger_course("res://modes/course/piste_test.tscn")
	await physics_frame
	await physics_frame
	var course: Node = partie.course
	partie._inscrire_kart(-1, "Bot", 0)
	partie._commencer()
	course.avancer()
	verifier(partie.phase == "depart", "Des bots seuls partent sans balade")
	partie._inscrire_kart(1, "Moi", 2)
	partie._commencer()
	partie.fin_ms = 0
	course.avancer()
	verifier(partie.phase == "balade" and course.humains == 1 and course.prets.is_empty(), "Balade sans limite de temps")
	course.basculer_pret()
	verifier(course.prets == [1], "Prêt après un appui")
	course.avancer()
	var reste: int = course.lancement - Time.get_ticks_msec()
	verifier(partie.phase == "balade" and reste > 9000 and reste <= 10000, "Tous prêts : décompte de 10 s")
	course.basculer_pret()
	course.avancer()
	verifier(course.prets.is_empty() and course.lancement == 0, "Une annulation arrête le décompte")
	course.basculer_pret()
	course.avancer()
	course.lancement = Time.get_ticks_msec() - 1
	course.avancer()
	verifier(partie.phase == "depart" and course.pilotes.size() == 2, "Fin du décompte : mise en grille")
	partie._commencer()
	verifier(partie.phase == "balade" and course.prets.is_empty() and course.lancement == 0, "Nouvelle balade remise à zéro")
	partie.free()
	print("Essai prêt balade : ", "OK" if erreurs == 0 else "%d erreur(s)" % erreurs)
	quit(erreurs)
