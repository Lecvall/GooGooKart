extends SceneTree
## Génération ou vérification, un circuit à la fois (voir modes/course/LISEZMOI.md).
const Trace := preload("res://bots/trace.gd")
# Gain et limite de la corde, turbo restant au saut, palier visé.
const PROFILS := [
	Vector4(3.2, 6.8, 1.7, 2),
	Vector4(2.2, 5, 0.70, 1),
	Vector4(1.7, 4.3, 0.85, 1),
	Vector4(2.4, 5.6, 1.35, 2),
	Vector4(0.9, 3.2, 1.8, 3),
	Vector4(1.3, 4, 0.85, 2),
	Vector4(0.42, 1.6, 0.15, 3),
]
const RAPIDES := [
	Vector4(1.6, 4.0, 2.0, 1),
	Vector4(2.6, 5.2, 2.0, 1),
	Vector4(1.2, 3.2, 2.0, 2),
	Vector4(2.3, 5.5, 2.0, 2),
	Vector4(0.7, 2.0, 2.0, 1),
]
# Autour du meilleur profil rapide de la maison, resserrer le pas.
const MAISON := [
	Vector4(2.0, 5.2, 2.0, 2),
	Vector4(2.2, 5.2, 2.0, 2),
	Vector4(2.3, 5.0, 2.0, 2),
	Vector4(2.3, 6.0, 2.0, 2),
	Vector4(2.4, 5.6, 2.0, 2),
	Vector4(2.5, 5.8, 2.0, 2),
	Vector4(2.6, 6.2, 2.0, 2),
	Vector4(2.8, 6.4, 2.0, 2),
	Vector4(3.2, 6.4, 2.0, 2),
	Vector4(2.3, 5.5, 2.0, 3),
]
var replacements := 0
var perturber := "--ecart" in OS.get_cmdline_user_args()

func _initialize() -> void:
	essayer.call_deferred()

func essayer() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0] not in ["hmigo", "voie_lardon", "googoo", "blocus_2"]:
		push_error("Circuit manquant ou inconnu")
		quit(2)
		return
	var piste := args[0]
	var verifier := "--verifier" in args or perturber
	var meilleur: Trace
	var candidats := PROFILS + RAPIDES
	if piste == "hmigo":
		candidats = candidats + MAISON
	for profil: Vector4 in ([Vector4.ZERO] if verifier else candidats):
		var resultat := await simuler(piste, 1000, profil, meilleur.points.size() if meilleur else 20000)
		if resultat:
			meilleur = resultat
	if not meilleur:
		push_error("Aucune arrivée valide %s 1000cc" % piste)
		quit(1)
		return
	if not verifier:
		var code := ResourceSaver.save(meilleur, Trace.chemin(piste, 1000), ResourceSaver.FLAG_COMPRESS)
		if code != OK:
			push_error(error_string(code))
			quit(1)
			return
	print("Référence TAS %s 1000cc %.3f s %s" % [piste, meilleur.points.size()/60.0, meilleur.profil])
	quit()

func simuler(piste: String, cc: int, profil: Vector4, maximum: int) -> Trace:
	seed(441)
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.joueurs_min = 1
	root.add_child(partie)
	partie.charger_course("res://modes/course/%s/%s.tscn" % [piste, piste], cc)
	var course: Node = partie.course
	course.balade_s = 0
	await physics_frame
	partie.bot_or = true
	partie.remplir_bots(1)
	await physics_frame
	partie.fin_ms = 0
	var kart: Kart = partie.get_node("Karts/-1")
	var pilote = kart.commandes
	if profil != Vector4.ZERO:
		pilote.enregistrer = true
		pilote.trace = Trace.new()
		pilote.profil = profil
		pilote.trace.profil = profil
	replacements = 0
	kart.replace.connect(func(): replacements += 1)
	var e: Dictionary = course.pilotes[-1]
	var resultat: Trace
	for tick in range(maximum + 1):
		await physics_frame
		if perturber and tick == 10:
			# Décalage transversal vers l'autre file de départ.
			var vers_centre: Vector3 = course.piste.grille[1].position - kart.position
			kart.position += kart.global_basis.x * signf(vers_centre.dot(kart.global_basis.x)) * 4.5
		if replacements:
			print("Replacement ", tick, " porte ", e.porte)
			break
		if e.temps:
			print("Arrivée %s %dcc en %.3f s, %d pas, %d portes, %d replacements" % [
				piste, cc, tick / 60.0, tick, course.piste.portes.size() * course.tours, replacements])
			if not pilote.enregistrer:
				print("Pas en pilotage de secours : ", pilote.secours)
			if pilote.trace and pilote.trace.portes.size() == course.tours * course.piste.portes.size():
				if perturber:
					if pilote.secours > 0 and pilote.curseur >= pilote.trace.points.size() - 10:
						resultat = pilote.trace
				elif pilote.enregistrer or (tick == pilote.trace.points.size() and pilote.secours == 0):
					resultat = pilote.trace
			break
	if not e.temps and not pilote.enregistrer:
		print("Arrêt ", e.tour, " porte ", e.porte, " position ", kart.position, " pas ", pilote.curseur)
	partie.queue_free()
	await process_frame
	await process_frame
	return resultat
