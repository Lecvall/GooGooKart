extends SceneTree
## Lancer en headless et en silence avec --solo --mode course --piste
## res://modes/course/aleatoire/aleatoire.tscn --cylindree 1000 --balade 0.
## Course : --fantomes --bots 1. Speedrun : --speedrun --bots 0.
## --fixed-fps 60 accélère cet essai de passage des portes. Aucun chrono n'est publié.
## --fantomes-physiques --guides-requis impose les guides TAS de Diamant et Or à la cylindrée jouée.
## --hybrides-requis impose une trajectoire de poses compatible pour chaque fantôme.

const PISTE := "res://modes/course/aleatoire/aleatoire.tscn"
const FANTOMES := preload("res://partie/fantomes.gd")
const TRACE := preload("res://bots/trace.gd")
const TRAJECTOIRE := preload("res://bots/trajectoire.gd")
var erreurs := 0

func _initialize() -> void:
	essayer.call_deferred()

func verifier(condition: bool, message: String) -> void:
	if not condition:
		printerr(message)
		erreurs += 1

func verifier_ressource(ressource: Resource, chemin: String, requis: bool = false) -> String:
	var disponible := not chemin.is_empty() and ResourceLoader.exists(chemin)
	verifier(disponible or not requis, "Guide requis absent : " + chemin)
	var charge := ressource.resource_path if ressource else ""
	var correcte := (ressource != null and charge == chemin) if disponible else ressource == null
	verifier(correcte, "Guide chargé : %s, attendu : %s" % [charge, chemin])
	if ressource:
		verifier(ressource.get_script() == TRACE, "Ressource hors contrat TAS : " + charge)
	return charge

func verifier_secteurs(tas: Resource, piste: Path3D) -> void:
	var nombre: int = piste.portes.size() * piste.tours
	var structures := tas.get("portes") as PackedInt32Array
	var points := tas.get("points") as PackedVector3Array
	verifier(structures.size() == nombre and tas.secteurs.size() == nombre * 2,
		"Secteurs TAS incomplets : " + tas.resource_path)
	verifier(not points.is_empty() and tas.volant.size() == points.size()
		and tas.boutons.size() == points.size(), "Commandes TAS incomplètes : " + tas.resource_path)
	var precedent := -1
	for secteur in structures.size():
		var etape := structures[secteur]
		if etape <= precedent or etape >= points.size():
			verifier(false, "Index de secteur TAS invalide : %s (%d)" % [tas.resource_path, secteur])
			return
		var porte: Marker3D = piste.grille[0] if secteur == 0 else piste.portes[secteur % piste.portes.size()]
		if points[etape].distance_to(porte.global_position) > piste.largeur + 6.0:
			verifier(false, "Secteur TAS hors du Grand Tirage : %s (%d)" % [tas.resource_path, secteur])
			return
		precedent = etape

func verifier_fantomes(partie: Node) -> Dictionary:
	var ressources := {}
	var course: Node = partie.course
	var cc: int = course.cylindree
	var args := OS.get_cmdline_user_args()
	for medaille: String in partie.ids_bots_medailles:
		var id: int = partie.ids_bots_medailles[medaille]
		var kart: Kart = partie.get_node("Karts/" + str(id))
		var commandes := kart.commandes
		verifier(commandes != null and partie.places[id] == 0, "Commande ou case inadéquate pour " + medaille)
		if not commandes:
			continue
		var chemin := ""
		if medaille == "diamant":
			chemin = "res://bots/diamant_tas/aleatoire_%d.res" % cc
		elif medaille == "or" and cc == 1000:
			chemin = "res://bots/tas/aleatoire_1000.res"
		var grille: Resource = commandes.get("trace_grille")
		var charge := verifier_ressource(grille, chemin, not chemin.is_empty() and "--guides-requis" in args)
		verifier(commandes.get("trace") == grille, "Trace active différente du TAS de grille pour " + medaille)
		verifier(commandes.get("trace_relance") == null, "TAS de relance inattendu pour " + medaille)
		if not chemin.is_empty():
			for suffixe in ["_relance", "_file2", "_file2_relance"]:
				var variante: String = chemin.trim_suffix(".res") + suffixe + ".res"
				verifier(not ResourceLoader.exists(variante), "Variante TAS inattendue : " + variante)
		if grille and grille.get_script() == TRACE:
			verifier_secteurs(grille, course.piste)
		if medaille == "diamant":
			verifier(commandes.get("guide") == null, "Guide géométrique inattendu pour Diamant.")
			verifier(commandes.get("guide_humain") == null, "Guide humain inattendu pour Diamant.")

		var attendu: Resource
		if "--fantomes-physiques" not in args:
			attendu = TRAJECTOIRE.charger("aleatoire", cc, medaille)
			if attendu and not attendu.compatible(course.piste, course.tours):
				attendu = null
		verifier(attendu != null or "--hybrides-requis" not in args, "Trajectoire hybride requise pour " + medaille)
		var hybride = kart.trajectoire
		verifier(kart.trajectoire_active() == (attendu != null), "Mode de pilotage inattendu pour " + medaille)
		if hybride:
			verifier(attendu != null and hybride.circuit == "aleatoire" and hybride.cc == cc
				and hybride.medaille == medaille and hybride.sha256 == attendu.sha256,
				"Trajectoire hybride étrangère pour " + medaille)
		verifier(kart.is_physics_processing() == (attendu == null), "Simulation inattendue pour " + medaille)
		ressources[medaille] = {"tas": charge, "hybride": hybride != null}
	return ressources

func rouler(partie: Node, ids: Array) -> Dictionary:
	var course: Node = partie.course
	var arrivees := {}
	partie.fin_ms = 0
	for _pas in range(60 * 260):
		await physics_frame
		if partie.phase != "en_cours":
			continue
		for id in ids:
			var e: Dictionary = course.pilotes[id]
			if e.temps > 0 and not arrivees.has(id):
				arrivees[id] = course.pas
		if arrivees.size() == ids.size():
			break

	var resultats := {}
	for id in ids:
		var kart: Kart = partie.get_node("Karts/" + str(id))
		var e: Dictionary = course.pilotes[id]
		var pseudo: String = kart.get_node("Pseudo").text
		var arrive: bool = not e.abandon and arrivees.has(id)
		verifier(arrive and (not course.speedrun or e.passages.size() == course.tours),
			"%s ne termine pas le tracé." % pseudo)
		resultats[pseudo] = {"portes": course.tours * course.piste.portes.size() if arrive else 0,
			"pas_arrivee": arrivees.get(id), "passages": e.passages.size()}
	verifier(course.pilotes[1].temps == 0, "Le kart humain doit rester immobile.")
	return resultats

func essayer() -> void:
	seed(441)
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.solo = true
	root.add_child(partie)
	await physics_frame
	var course: Node = partie.course
	if not course or course.chemin != PISTE:
		printerr("La scène jouée doit être celle du Grand Tirage.")
		quit(2)
		return
	var karts := partie.get_node("Karts")
	var humain: Kart = karts.get_node("1")
	var ids: Dictionary = partie.ids_bots_medailles.duplicate()
	var effectif: int = 1 if course.speedrun else 2
	verifier(ids.size() == FANTOMES.MEDAILLES.size() and partie.effectif() == effectif,
		"Quatuor et bot ordinaire doivent respecter le quota humain.")
	var bots := []
	for kart: Kart in karts.get_children():
		var id := int(str(kart.name))
		if id == 1:
			continue
		bots.append(id)
		if not ids.values().has(id):
			verifier(kart.commandes != null and kart.is_physics_processing(), "Bot ordinaire sans simulation : %d" % id)

	await physics_frame
	verifier(partie.phase == "depart" and humain.course_bloquee, "Décompte et verrouillage de grille attendus.")
	verifier(course.defis_medailles.size() == (4 if course.cylindree == 1000 else 0),
		"Le Grand Tirage compte dans les défis à 1000 cc.")
	var depart := verifier_fantomes(partie)
	var arrivees := await rouler(partie, bots)
	verifier_fantomes(partie)
	var relance := {}
	if course.speedrun:
		partie.recommencer_speedrun()
		verifier(partie.phase == "depart" and course.bilan.is_empty(),
			"La relance Speedrun doit remettre en grille et effacer le bilan.")
		verifier(course.pilotes.values().all(func(e): return e.porte == 0 and e.passages.is_empty()),
			"La relance doit effacer les portes et les passages.")
		relance.ressources = verifier_fantomes(partie)
		relance.arrivees = await rouler(partie, bots)
		verifier_fantomes(partie)
	verifier(not course.recompense.get("enregistree", false), "Un invité ne gagne aucune médaille.")
	print("GRAND TIRAGE KARTS ", JSON.stringify({"speedrun": course.speedrun, "relance": relance,
		"cylindree": course.cylindree, "tours": course.tours, "arrivees": arrivees,
		"ressources": depart, "erreurs": erreurs}))
	partie.queue_free()
	await process_frame
	quit(int(erreurs > 0))
