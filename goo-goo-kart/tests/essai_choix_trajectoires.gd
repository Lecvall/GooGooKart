extends SceneTree
## Sur une copie importée, avec et sans --fantomes-physiques après -- :
## godot --headless --audio-driver Dummy -s tests/essai_choix_trajectoires.gd -- \
##   --mode course --piste res://modes/course/hmigo/hmigo.tscn --cylindree 1000 --speedrun --fantomes --bots 1

var erreurs: Array[String] = []
var controles := 0

func _initialize() -> void:
	essayer.call_deferred()

func verifier(condition: bool, message: String) -> void:
	controles += 1
	if not condition:
		erreurs.append(message)

func verifier_mode(kart: Kart, lecture: bool, contexte: String) -> void:
	verifier(kart.trajectoire_active() == lecture and kart.simule() != lecture
		and kart.is_physics_processing() != lecture and not kart.rejoue, contexte)

func creer(piste_solo := "") -> Node:
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.solo = true
	partie.piste_solo = piste_solo
	root.add_child(partie)
	partie.set_physics_process(false)
	return partie

func essayer() -> void:
	seed(441)
	RenderingServer.render_loop_enabled = false
	root.get_node("Compte").url_api = "http://127.0.0.1:1/api"
	var hybride := "--fantomes-physiques" not in OS.get_cmdline_user_args()
	var partie := creer()
	await process_frame
	var course: Node = partie.course
	partie._commencer(true)
	var id: int = partie.id_bot_or
	var or_kart: Kart = partie.get_node("Karts/" + str(id))
	var diamant: Kart = partie.get_node("Karts/" + str(partie.ids_bots_medailles.diamant))
	var pilote := or_kart.commandes
	verifier(course.defi_or == id and id < 0 and course.pilotes[1].has("trace"), "Défi et record humain")
	verifier_mode(partie.get_node("Karts/1"), false, "Humain")
	verifier_mode(partie.get_node("Karts/" + str(partie._bots()[0])), false, "Bot ordinaire")
	verifier_mode(or_kart, hybride, "Grille native")
	verifier_mode(diamant, hybride, "Diamant natif")
	# Le mauvais emplacement d'un seul kart ne prive pas les autres de lecture.
	partie.places[id] = 2
	course.demander_recommencer()
	verifier_mode(or_kart, false, "Autre case")
	verifier_mode(diamant, hybride, "Repli local à Or")
	partie.places[id] = 0
	var porte: Marker3D = course.piste.portes[1]
	var pose := porte.transform
	porte.position.x += 1.0
	course.demander_recommencer()
	verifier_mode(diamant, false, "Porte modifiée")
	porte.transform = pose
	course.tours += 1
	course.demander_recommencer()
	verifier_mode(or_kart, false, "Nombre de tours modifié")
	course.tours -= 1
	Engine.physics_ticks_per_second = 120
	course.demander_recommencer()
	verifier_mode(or_kart, false, "Pas simulé incompatible")
	Engine.time_scale = 2.0
	course.demander_recommencer()
	verifier_mode(or_kart, hybride, "Pas de 1/60 s à vitesse double")
	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	or_kart.position.x += 2.0
	partie.fin_ms = 0
	course.avancer()
	verifier_mode(or_kart, false, "Déplacement pendant le décompte")
	verifier_mode(diamant, hybride, "Feu vert")
	course.demander_recommencer()
	partie.fin_ms = 0
	course.avancer()
	verifier_mode(or_kart, hybride, "Relance après repli")
	verifier(or_kart.commandes == pilote and course.pas == 1, "Pilote conservé, pas zéro mesuré")
	if or_kart.trajectoire_active():
		course._lire_trajectoire(or_kart, or_kart.trajectoire.nombre_pas())
		verifier_mode(or_kart, false, "Fin de trace sans arrivée")
		verifier(course.pilotes[id].temps == 0, "Aucun temps injecté")
	course.replacer(course.pilotes[partie.ids_bots_medailles.diamant])
	verifier_mode(diamant, false, "Replacement imprévu")
	partie._depart(id)
	await process_frame
	var releve: Kart = partie.get_node("Karts/" + str(partie.id_bot_or))
	verifier(partie.id_bot_or != id and course.defi_or == 0, "Relève hors défi")
	verifier_mode(releve, false, "Relève en pleine course")
	course.demander_recommencer()
	verifier_mode(releve, hybride, "Relève sur la grille suivante")
	partie._commencer()
	verifier(partie.phase == "balade", "Balade")
	verifier_mode(releve, false, "Conduite libre avant la grille")
	partie.free()
	await process_frame
	# Le choix solo précède la création des karts et prime sur les options CLI.
	var piste := "res://modes/course/piste_test.tscn"
	partie = creer(piste)
	await process_frame
	partie._commencer(true)
	verifier(partie.course.chemin == piste and partie.get_node("Karts/1").en_course, "Piste initiale en solo")
	verifier_mode(partie.get_node("Karts/" + str(partie.id_bot_or)), false, "Piste hors catalogue")
	partie.free()
	await process_frame
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(2.5).timeout
	# Le mixeur Dummy garde les flux Ogg quelques cycles en mode accéléré.
	OS.delay_msec(150)
	await process_frame
	print("CHOIX TRAJECTOIRES hybride=", hybride, " contrôles=", controles, " erreurs=", erreurs)
	quit(0 if erreurs.is_empty() else 1)
