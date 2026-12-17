extends SceneTree
## Enregistre la course d'un kart humain (conduit ici par un bot) comme le
## serveur Speedrun, puis la rejoue en revue : mêmes passages, à une étape près.
## godot --headless --path goo-goo-kart -s tests/essai_trace_record.gd -- \
##   --mode course --piste res://modes/course/googoo/googoo.tscn --speedrun --cylindree 1000 --balade 0 --bots 0
## Variable GGK_TRACE_SORTIE : fichier où écrire la course enregistrée (JSON de /api/trace).
## Variables GGK_TICKET et GOOGOO_PORT_ANNUAIRE : envoyer le record à un annuaire temporaire.
## Variable GGK_CONDUCTEUR : or (défaut), argent ou bronze. GGK_VITESSE : 4 (défaut) ou 1.
const TraceCourse := preload("res://modes/course/trace_course.gd")
var erreurs := 0
var controles := 0

func _initialize() -> void:
	create_timer(300, true, false, true).timeout.connect(func():
		printerr("ÉCHEC : délai dépassé")
		quit(2))
	_essayer.call_deferred()

func verifier(ok: bool, detail: String) -> void:
	controles += 1
	if not ok:
		erreurs += 1
		printerr("ÉCHEC : ", detail)

func _partie(revue := "", trace := {}) -> Node:
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.solo = true
	partie.pilote_solo = 2
	partie.revue = revue
	partie.revue_trace = trace
	# Comme le menu : la caméra part sur le record.
	if not trace.is_empty():
		partie.revue_medaille = "humain"
	root.add_child(partie)
	while not partie.has_node("Karts/1"):
		await process_frame
	return partie

## Étapes physiques (course.pas) de chaque passage de ligne du kart 1, jusqu'à son arrivée.
func _passages(partie: Node, limite_s: float) -> Array:
	var course = partie.course
	var etapes := []
	var limite := Time.get_ticks_msec() + int(limite_s * 1000)
	while Time.get_ticks_msec() < limite and is_instance_valid(partie):
		await physics_frame
		var e: Dictionary = course.pilotes.get(1, {})
		# Seul humain en Speedrun : son arrivée ouvre les résultats dans le même tick.
		if partie.phase in ["en_cours", "scores"] and not e.is_empty():
			# La mesure a eu lieu à l'étape pas - 1 du même tick.
			while etapes.size() < e.passages.size():
				etapes.append(course.pas - 1)
			if e.temps:
				break
	return etapes

func _essayer() -> void:
	# Par défaut quatre fois plus vite, au même pas de 1/60 s que la revue accélérée.
	# Le chrono officiel suit l'horloge réelle : GGK_VITESSE=1 pour des temps réalistes.
	var vitesse := int(OS.get_environment("GGK_VITESSE")) if OS.get_environment("GGK_VITESSE").is_valid_int() else 4
	Engine.physics_ticks_per_second = 60 * vitesse
	Engine.time_scale = vitesse
	root.get_node("Reseau").pseudo = "Camille"
	var conducteur := OS.get_environment("GGK_CONDUCTEUR")
	if conducteur.is_empty():
		conducteur = "or"

	# 1. Course d'origine, enregistrée par le serveur.
	var partie: Node = await _partie()
	var course = partie.course
	verifier(course.speedrun and partie.revue.is_empty(), "Speedrun ordinaire")
	var kart: Kart = partie.get_node("Karts/1")
	var bot: KartInput
	if conducteur == "or":
		bot = preload("res://bots/or.gd").new()
	else:
		bot = preload("res://bots/medaille.gd").new()
		bot.medaille = conducteur
	kart.remove_child(kart.commandes)
	kart.commandes = bot
	kart.add_child(bot)
	# Avec GGK_TICKET, le record et sa trace partent vers l'annuaire temporaire.
	await preload("res://tests/compte_essai.gd").identifier(partie)
	var origine := await _passages(partie, 120)
	var e: Dictionary = course.pilotes.get(1, {})
	verifier(e.get("temps", 0) > 0, "Le kart humain arrive")
	if not OS.get_environment("GGK_TICKET").is_empty():
		var attente := Time.get_ticks_msec() + 6000
		while course.bilan.is_empty() and Time.get_ticks_msec() < attente:
			await process_frame
		verifier(course.bilan.get("record", false), "Record enregistré avec sa trace : " + JSON.stringify(course.bilan).left(200))
	verifier(e.has("trace") and e.get("trace_close", false), "Trace close à l'arrivée")
	var base64: String = course._trace_finale(e)
	verifier(not base64.is_empty(), "Trace à envoyer")
	var octets := Marshalls.base64_to_raw(base64)
	var lue = TraceCourse.depuis(octets)
	verifier(lue != null, "Trace relisible")
	var echantillons: int = lue.nombre() if lue else 0
	var derniere_etape: int = origine[-1] if not origine.is_empty() else 0
	verifier((echantillons - 1) * TraceCourse.PAS >= derniere_etape and (echantillons - 2) * TraceCourse.PAS < derniere_etape,
		"Dernier échantillon juste après la ligne (%d échantillons, arrivée à l'étape %d)" % [echantillons, derniere_etape])
	var drapeaux := {}
	for n in echantillons:
		var octet: int = octets[TraceCourse.ENTETE + n * TraceCourse.TAILLE + 24]
		var bits := {"DERAPE": TraceCourse.DERAPE, "SOL": TraceCourse.SOL, "TURBO": TraceCourse.TURBO,
			"MAINTENU": TraceCourse.MAINTENU, "APPUI": TraceCourse.APPUI, "VOL": TraceCourse.VOL, "FIGURE": TraceCourse.FIGURE}
		for nom: String in bits:
			if octet & bits[nom]:
				drapeaux[nom] = drapeaux.get(nom, 0) + 1
	print("TRACE ", JSON.stringify({"conducteur": conducteur, "echantillons": echantillons, "octets": octets.size(),
		"base64": base64.length(), "passages": e.get("passages"), "etapes": origine, "drapeaux": drapeaux}))
	var record := {"piste": course.chemin.get_file().get_basename(), "cylindree": course.cylindree, "pseudo": "Camille",
		"pilote": str(partie.get_node("Pouvoirs").pilotes[1]), "temps": e.temps, "meilleur": e.meilleur,
		"passages": e.passages.duplicate(), "trace": octets}
	var sortie := OS.get_environment("GGK_TRACE_SORTIE")
	if not sortie.is_empty():
		var copie := record.duplicate()
		copie.trace = base64
		var fichier := FileAccess.open(sortie, FileAccess.WRITE)
		fichier.store_string(JSON.stringify(copie))
		fichier.close()
	partie.free()
	await process_frame

	# 2. Revue : le kart local suit la trace, la course le mesure.
	var revue: Node = await _partie(record.piste, record)
	var local: Kart = revue.get_node("Karts/1")
	verifier(not local.is_physics_processing(), "Kart rejoué sans physique propre")
	verifier(local.get_node("Pseudo").text == "Camille", "Pseudo du record")
	verifier(revue.course.cylindree == record.cylindree, "Même cylindrée")
	var rejoue := await _passages(revue, 120)
	print("REJOUÉ ", JSON.stringify({"origine": origine, "revue": rejoue}))
	verifier(rejoue.size() == origine.size(), "Même nombre de passages (%d / %d)" % [rejoue.size(), origine.size()])
	for i in mini(rejoue.size(), origine.size()):
		verifier(absi(int(rejoue[i]) - int(origine[i])) <= 1, "Passage %d à une étape près (%d / %d)" % [i + 1, rejoue[i], origine[i]])
	# Après l'arrivée du record, la revue continue : ni limite, ni tableau final.
	for i in 30:
		await physics_frame
	verifier(revue.phase == "en_cours" and revue.course.limite == 0, "La revue continue après l'arrivée du record")
	verifier(local.global_position.distance_to(lue._position(echantillons - 1)) < 0.01, "Kart arrêté sur le dernier échantillon")
	var bandeau: Control
	for n in revue.hud.find_children("*", "Control", true, false):
		if n.get_script() and n.get_script().resource_path == "res://ui/hud/revue.gd":
			bandeau = n
	verifier(bandeau != null and bandeau.ordre == ["humain", "or", "argent", "bronze", "diamant"], "Le bandeau liste le record et les quatre bots")
	if bandeau:
		verifier(bandeau.suivi == "humain" and bandeau.commandes.kart == local, "Record suivi par défaut")
		verifier(bandeau._total("humain") == record.temps, "Temps officiel du record (%d / %d)" % [bandeau._total("humain"), record.temps])
		verifier(bandeau._meilleur_tour("humain") == record.meilleur, "Meilleur tour officiel")
		bandeau.changer(1)
		verifier(bandeau.suivi == "or" and local.get_node("Pseudo").visible, "Pseudo du record visible quand un bot est suivi")
	revue.free()
	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	await process_frame
	print("TRACE RECORD %s : %d contrôles, %d erreurs" % ["OK" if not erreurs else "ÉCHEC", controles, erreurs])
	quit(0 if not erreurs else 1)
