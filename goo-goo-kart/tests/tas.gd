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
var options := OS.get_cmdline_user_args()
var seconde := "--file" in options
var reel := "--reel" in options
var initial := "--initial" in options
var relance := "--relance" in options
var classique := "--classique" in options
var mesure_initiale := false
var candidat: Trace

func _initialize() -> void:
	essayer.call_deferred()

func essayer() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0] not in ["alpinus", "hmigo", "voie_lardon", "googoo", "blocus_2"]:
		push_error("Circuit manquant ou inconnu")
		quit(2)
		return
	var piste := args[0]
	var verifier := "--verifier" in args or "--ecart" in args or reel or initial or classique
	if (seconde and "--candidat" not in args) or (relance and not seconde):
		verifier = true
	if "--candidat" in args:
		var indice := args.find("--candidat") + 1
		if verifier or indice >= args.size() or not args[indice].is_absolute_path():
			push_error("--candidat attend un dossier absolu et un lancement dédié")
			quit(2)
			return
		candidat = load(args[indice].path_join(piste + Trace.suffixe(seconde, relance)).path_join("champion.res"))
		if not candidat:
			quit(2)
			return
	var meilleur: Trace
	var candidats := PROFILS + RAPIDES
	if piste == "hmigo":
		candidats = candidats + MAISON
	for profil: Vector4 in ([Vector4.ZERO] if verifier or candidat else candidats):
		var resultat := await simuler(piste, 1000, profil, meilleur.points.size() if meilleur else 5400)
		if resultat:
			meilleur = resultat
	if initial and mesure_initiale:
		quit()
		return
	if not meilleur:
		push_error("Aucune arrivée valide %s 1000cc" % piste)
		quit(1)
		return
	if not verifier:
		if not trace_valide(meilleur):
			quit(1)
			return
		var code := ResourceSaver.save(meilleur, Trace.chemin(piste, 1000, seconde, relance), ResourceSaver.FLAG_COMPRESS)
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
	partie.charger_course("res://modes/course/%s/%s.tscn" % [piste, piste], cc, not classique)
	var course: Node = partie.course
	course.balade_s = 0
	await physics_frame
	if seconde:
		partie.remplir_bots(1)
	partie.bot_or = true
	partie.remplir_bots(2 if seconde else 1)
	await physics_frame
	if not reel:
		partie.fin_ms = 0
	var id: int = partie.id_bot_or
	var kart: Kart = partie.get_node("Karts/" + str(id))
	if (id >= 0 or not kart.fantome or course.speedrun == classique or course.objets != classique
			or course.cylindree != cc or course.tours != course.piste.tours or Engine.physics_ticks_per_second != 60):
		push_error("Configuration Speedrun inattendue")
		return null
	var grille: Marker3D = course.piste.grille[1 if seconde else 0]
	if not kart.global_position.is_equal_approx(grille.global_position) or kart.velocity != Vector3.ZERO:
		push_error("Départ hors grille ou lancé")
		return null
	var pilote = kart.commandes
	if relance:
		# Laisser le kart poser ses roues avant de relancer via le jeu.
		while not kart.is_on_floor():
			await physics_frame
		partie._commencer(true)
		if not reel:
			partie.fin_ms = 0
		pilote.secours = 0
	if candidat:
		if candidat.secteurs.size() != 2 * course.tours * course.piste.portes.size():
			push_error("Secteurs incompatibles")
			return null
		# Refaire un départ isolé. Les obstacles mobiles doivent être
		# évalués depuis leur état de départ, même après un long entraînement.
		pilote.enregistrer = true
		pilote.trace = Trace.new()
		pilote.trace.secteurs = candidat.secteurs
		pilote.trace.profil = candidat.profil
	elif profil != Vector4.ZERO:
		pilote.enregistrer = true
		pilote.trace = Trace.new()
		pilote.profil = profil
		pilote.trace.profil = profil
	replacements = 0
	kart.replace.connect(func(): replacements += 1)
	var e: Dictionary = course.pilotes[id]
	if not initial and not pilote.enregistrer and not trace_valide(pilote.trace):
		push_error("Trace absente ou commandes invalides")
		return null
	var resultat: Trace
	var portes := PackedInt32Array([0])
	var total: int = course.tours * course.piste.portes.size()
	var tick := -1
	var figures := 0
	var en_vol := false
	while tick < maximum:
		await physics_frame
		if partie.phase == "depart":
			continue
		tick += 1
		if en_vol and not kart.aura.en_vol and kart.aura.message.begins_with("FIGURE"):
			figures += 1
		en_vol = kart.aura.en_vol
		if "--ecart" in options and tick == 10:
			# Perturbation uniquement dans ce test. --file utilise une vraie deuxième place.
			var vers_centre: Vector3 = course.piste.grille[1].position - kart.position
			kart.position += kart.global_basis.x * signf(vers_centre.dot(kart.global_basis.x)) * 4.5
		if replacements or e.abandon:
			print("Replacement ou abandon ", tick, " porte ", e.porte)
			break
		var secteur: int = total if e.temps else (e.tour - 1) * course.piste.portes.size() + e.porte
		if secteur == portes.size():
			portes.append(tick)
		elif secteur != portes.size() - 1:
			push_error("Porte manquée au pas %d" % tick)
			break
		if e.temps:
			print("Arrivée %s %dcc en %.3f s, %d pas, %d portes, %d replacements, %d figures, aura %.0f, secours %d" % [
				piste, cc, tick / 60.0, tick, portes.size() - 1, replacements, figures, kart.aura.points, pilote.secours])
			if reel:
				print("Speedrun %s %d ms, passages %s" % [piste, e.temps, e.passages])
			if reel and absi(e.temps - roundi(tick * 1000.0 / 60)) > 100:
				push_error("Horloge désynchronisée, retirer --fixed-fps pour --reel")
				break
			if not classique and (e.passages.size() != course.tours or e.passages[-1] != e.temps):
				break
			if portes.size() != total + 1:
				break
			if initial:
				mesure_initiale = true
			elif pilote.trace and pilote.trace.portes.size() == total:
				var autre_grille := seconde and not ResourceLoader.exists(Trace.chemin(piste, cc, true)) and not candidat
				var decalage := "--ecart" in options or autre_grille
				if decalage:
					print("Écart final en échantillons ", pilote.trace.points.size() - pilote.curseur)
				var relance_simple: bool = relance and not candidat and not pilote.trace_relance
				if relance_simple or (decalage and pilote.secours > 0 and pilote.curseur >= pilote.trace.points.size() - 10):
					resultat = pilote.trace
				elif (pilote.enregistrer or pilote.secours == 0) and tick == pilote.trace.points.size() and portes.slice(0, total) == pilote.trace.portes:
					resultat = pilote.trace
			break
	if not e.temps and not pilote.enregistrer:
		print("Arrêt ", e.tour, " porte ", e.porte, " position ", kart.position, " pas ", pilote.curseur)
	partie.queue_free()
	await process_frame
	await process_frame
	return resultat

func trace_valide(trace: Trace) -> bool:
	if not trace or trace.points.is_empty():
		return false
	if trace.points.size() != trace.volant.size() or trace.points.size() != trace.boutons.size():
		return false
	var maintien := false
	for i in trace.points.size():
		var bits := trace.boutons[i]
		var appui := (bits & 2) != 0
		var derape := (bits & 1) != 0
		if bits > 7 or not is_finite(trace.volant[i]) or absf(trace.volant[i]) > 1 or not trace.points[i].is_finite():
			return false
		if not trace.secteurs.is_empty() and appui != (derape and not maintien):
			return false
		maintien = derape
	return true
