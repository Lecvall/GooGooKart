extends SceneTree
## Captures physiques homologuées ; jamais utilisé comme pilote dans le jeu.
const Trajectoire := preload("res://bots/trajectoire.gd")
const MEDAILLES := ["diamant", "or", "argent", "bronze"]
class SondeCapture extends Node:
	var banc: SceneTree
	func _physics_process(_delta: float) -> void:
		banc.capturer_pas()
var partie: Node
var course: Node
var karts := {}
var traces := {}
var portes := {}
var remises := {}
var evenements := {}
var erreurs: Array[String] = []
var doublure: Kart
var actif := false
var erreur_pose := 0.0
var erreur_etat := 0.0

func _initialize() -> void:
	create_timer(330).timeout.connect(func(): quit(2))
	lancer.call_deferred()

func verifier(ok: bool, message: String) -> void:
	if not ok and message not in erreurs:
		erreurs.append(message)

func capturer_pas() -> void:
	if not actif or partie.phase not in ["depart", "en_cours"]:
		return
	if partie.phase == "depart" and Time.get_ticks_msec() < partie.fin_ms:
		return
	var pas: int = 0 if partie.phase == "depart" else course.pas
	for m: String in karts:
		var kart: Kart = karts[m]
		var e: Dictionary = course.pilotes[int(str(kart.name))]
		if e.temps:
			continue
		var trace: Resource = traces[m]
		verifier(trace.nombre_pas() == pas, "pas manquant ou dupliqué: " + m)
		trace.ajouter(kart, evenements[m].saut, evenements[m].impact)
		evenements[m] = {"saut": false, "impact": -1.0}
		trace.appliquer(doublure, pas)
		erreurs_fidelite(kart)

func erreurs_fidelite(kart: Kart) -> void:
	erreur_pose = maxf(erreur_pose, kart.global_position.distance_to(doublure.global_position))
	for i in 3:
		erreur_pose = maxf(erreur_pose, kart.global_basis[i].distance_to(doublure.global_basis[i]))
	erreur_etat = maxf(erreur_etat, kart.velocity.distance_to(doublure.velocity))
	for champ in ["vitesse_avant", "vitesse_laterale", "volant", "turbo_restant", "charge", "descente"]:
		erreur_etat = maxf(erreur_etat, absf(float(kart.get(champ)) - float(doublure.get(champ))))
	for champ in ["direction", "gaz", "frein"]:
		erreur_etat = maxf(erreur_etat, absf(float(kart.commandes.get(champ)) - float(doublure.commandes.get(champ))))
	for champ in ["derape", "sens_derapage", "au_sol", "palier", "hors_piste", "paralyse", "evanoui", "inverse"]:
		verifier(kart.get(champ) == doublure.get(champ), "état visuel différent: " + champ)
	for champ in ["points", "age", "duree", "retour"]:
		erreur_etat = maxf(erreur_etat, absf(float(kart.aura.get(champ)) - float(doublure.aura.get(champ))))
	for champ in ["en_vol", "figure", "anneau", "message"]:
		verifier(kart.aura.get(champ) == doublure.aura.get(champ), "état aura différent: " + champ)
	for champ in ["derapage", "derapage_appui", "objet_appui", "retour_appui"]:
		verifier(kart.commandes.get(champ) == doublure.commandes.get(champ), "commande différente: " + champ)

func preparer() -> void:
	seed(441)
	RenderingServer.render_loop_enabled = false
	root.get_node("Compte").url_api = "http://127.0.0.1:1/api"
	verifier("--fantomes-physiques" in OS.get_cmdline_user_args(), "capture physique explicite requise")
	partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.solo = true
	root.add_child(partie)
	while partie.phase != "depart":
		await physics_frame
	course = partie.course
	verifier(course.cylindree in [300, 500, 1000] and course.speedrun, "mode de capture incorrect")
	verifier(partie.identites.is_empty(), "aucun compte autorisé en capture")
	# Le rendu est déjà coupé. Éviter aussi les animations et le HUD en solo.
	partie.hud.process_mode = Node.PROCESS_MODE_DISABLED
	for kart: Kart in partie.get_node("Karts").get_children():
		for chemin in ["KartRig", "KartEffets", "Pseudo"]:
			kart.get_node(chemin).process_mode = Node.PROCESS_MODE_DISABLED
		if not kart.fantome:
			kart.commandes.suspendu = true

func lancer() -> void:
	await preparer()
	var provenance: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("GGK_TRAJECTOIRE_PROVENANCE")))
	var signature := Trajectoire.geometrie(course.piste)
	for kart: Kart in partie.get_node("Karts").get_children():
		if not kart.fantome:
			continue
		var m: String = kart.get_meta("bot_medaille", "")
		verifier(m in MEDAILLES and not karts.has(m), "identité fantôme incorrecte")
		verifier(not kart.trajectoire_active(), "tentative de capture d'une lecture")
		verifier(partie.places[int(str(kart.name))] == 0, "case commune requise")
		karts[m] = kart
		var trace := Trajectoire.new()
		trace.circuit = course.chemin.get_file().get_basename()
		trace.cc = course.cylindree
		trace.medaille = m
		trace.tours = course.tours
		trace.portes_par_tour = course.piste.portes.size()
		trace.empreinte_piste = signature
		trace.provenance = provenance.duplicate(true)
		trace.provenance["pilote"] = kart.commandes.get_script().resource_path
		trace.provenance["source_physique"] = true
		trace.provenance["lectures_actives"] = 0
		traces[m] = trace
		portes[m] = 0
		remises[m] = 0
		evenements[m] = {"saut": false, "impact": -1.0}
		kart.saut.connect(func(): evenements[m].saut = true)
		kart.atterrissage.connect(func(force: float): evenements[m].impact = force)
		kart.replace.connect(func():
			if not course.pilotes[int(str(kart.name))].temps:
				remises[m] += 1)
	verifier(karts.size() == 4 and course.nombre_humains() == 1, "un humain et quatre fantômes requis")
	doublure = Kart.new()
	doublure.stats = karts.or.stats
	doublure.commandes = KartInput.new()
	doublure.add_child(doublure.commandes)
	doublure.collision_layer = 0
	doublure.collision_mask = 0
	root.add_child(doublure)
	doublure.set_physics_process(false)
	var sonde := SondeCapture.new()
	sonde.banc = self
	sonde.process_physics_priority = -100
	root.add_child(sonde)
	var arrivees := {}
	actif = true
	partie.fin_ms = 0
	while course.pas < 18000 and arrivees.size() < 4:
		await physics_frame
		if partie.phase == "depart":
			continue
		for m: String in karts:
			var trace: Resource = traces[m]
			var e: Dictionary = course.pilotes[int(str(karts[m].name))]
			var secteur: int = trace.tours * trace.portes_par_tour if e.temps else (e.tour - 1) * trace.portes_par_tour + e.porte
			if secteur != portes[m]:
				verifier(secteur == portes[m] + 1, "porte sautée: " + m)
				trace.portes_pas.append(course.pas - 1)
			portes[m] = secteur
			while trace.passages_pas.size() < e.passages.size():
				trace.passages_pas.append(course.pas - 1)
			if e.temps and not arrivees.has(m):
				arrivees[m] = course.pas - 1
			verifier(not e.abandon, "abandon: " + m)
	actif = false
	verifier(arrivees.size() == 4, "arrivée manquante")
	for i in MEDAILLES.size() - 1:
		if arrivees.has(MEDAILLES[i]) and arrivees.has(MEDAILLES[i+1]):
			verifier(arrivees[MEDAILLES[i]] < arrivees[MEDAILLES[i+1]], "ordre inversé: " + MEDAILLES[i])
	verifier(erreur_pose == 0 and erreur_etat < 0.0001, "fidélité du lecteur insuffisante")
	for m: String in traces:
		var trace: Resource = traces[m]
		verifier(remises[m] == 0, "replacement physique: " + m)
		verifier(portes[m] == trace.tours * trace.portes_par_tour, "portes incomplètes: " + m)
		trace.provenance["valide_physique"] = erreurs.is_empty()
		trace.provenance["replacements_avant_arrivee"] = remises[m]
		trace.provenance["portes_controlees"] = portes[m]
		trace.provenance["arrivees_quatuor_pas"] = arrivees.duplicate()
		trace.sha256 = Trajectoire.empreinte(trace.donnees)
		verifier(trace.valider(), "ressource invalide: " + m)
		trace.appliquer(doublure, -10)
		verifier(doublure.global_transform == trace._transform(0), "borne initiale incorrecte")
		trace.appliquer(doublure, trace.nombre_pas() + 100)
		verifier(doublure.global_transform == trace._transform(trace.duree_pas * Trajectoire.TAILLE), "borne finale incorrecte")
	var empreintes := {}
	for m: String in traces:
		empreintes[m] = traces[m].sha256
	var fichiers := {}
	if erreurs.is_empty():
		DirAccess.make_dir_recursive_absolute("res://bots/trajectoires")
		for m: String in traces:
			var trace: Resource = traces[m]
			var chemin: String = Trajectoire.chemin(trace.circuit, trace.cc, m)
			verifier(ResourceSaver.save(trace, chemin, ResourceSaver.FLAG_COMPRESS) == OK, "enregistrement impossible: " + m)
			fichiers[m] = chemin
	print("CAPTURE_TRAJECTOIRES ", JSON.stringify({"circuit": course.chemin.get_file().get_basename(), "cc": course.cylindree,
		"arrivees_pas": arrivees, "portes": portes, "replacements": remises, "fichiers": fichiers,
		"sha256_donnees": empreintes, "erreur_pose_m": erreur_pose, "erreur_etat": erreur_etat, "empreinte_piste": signature, "valide": erreurs.is_empty(), "erreurs": erreurs}))
	sonde.queue_free()
	doublure.queue_free()
	await terminer()

func terminer() -> void:
	multiplayer_poll = false
	for lecteur in root.find_children("*", "AudioStreamPlayer", true, false) + root.find_children("*", "AudioStreamPlayer3D", true, false):
		lecteur.stop()
		lecteur.stream = null
	partie.queue_free()
	await process_frame
	await process_frame
	root.multiplayer.multiplayer_peer.close()
	root.multiplayer.auth_callback = Callable()
	karts.clear()
	traces.clear()
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(2.5).timeout
	# Le mixeur audio Dummy libère ses flux sur son propre fil.
	OS.delay_msec(250)
	await process_frame
	quit(0 if erreurs.is_empty() else 1)
