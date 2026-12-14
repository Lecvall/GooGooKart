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
	verifier(partie.phase == "balade", "Balade au départ")
	course.avancer()
	verifier(partie.phase == "balade", "Des bots seuls ne raccourcissent pas la balade")
	partie._inscrire_kart(1, "Moi", 2)
	course.avancer()
	verifier(course.humains == 1 and course.prets.is_empty(), "Un humain, personne de prêt")
	course.basculer_pret()
	verifier(course.prets == [1], "Prêt après un appui")
	course.basculer_pret()
	verifier(course.prets.is_empty(), "Un second appui annule")
	course.avancer()
	verifier(partie.phase == "balade", "La balade continue sans prêt")
	course.basculer_pret()
	course.avancer()
	verifier(partie.phase == "depart" and course.pilotes.size() == 2, "Tous prêts : mise en grille")
	course.basculer_pret()
	verifier(course.prets == [1], "Plus de bascule hors balade")
	partie._commencer()
	verifier(partie.phase == "balade" and course.prets.is_empty(), "Nouvelle balade, prêts remis à zéro")
	partie.free()
	print("Essai prêt balade : ", "OK" if erreurs == 0 else "%d erreur(s)" % erreurs)
	quit(erreurs)
