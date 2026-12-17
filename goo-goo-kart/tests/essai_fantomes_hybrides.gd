extends SceneTree
## Vérifie la lecture sur le vrai chemin de course, avec un lecteur témoin indépendant.
const MEDAILLES := ["diamant", "or", "argent", "bronze"]
const LECTEUR := "res://bots/trajectoire.gd"
const ControlePont := preload("res://tests/controle_pont.gd")
var partie: Node
var course: Node
var karts := {}
var traces := {}
var miroirs := {}
var erreurs: Array[String] = []
var resultat := {}

func _initialize() -> void:
	create_timer(480, true, false, true).timeout.connect(func():
		verifier(false, "Délai du banc dépassé")
		terminer())
	essayer.call_deferred()

func verifier(ok: bool, detail: String) -> void:
	if not ok and detail not in erreurs:
		erreurs.append(detail)

func essayer() -> void:
	seed(441)
	RenderingServer.render_loop_enabled = false
	root.get_node("Compte").url_api = "http://127.0.0.1:9/api"
	partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.solo = true
	root.add_child(partie)
	while partie.phase != "depart":
		await physics_frame
	course = partie.course
	var piste: String = course.chemin.get_file().get_basename()
	var cc: int = course.cylindree
	var args := OS.get_cmdline_user_args()
	var repli := OS.get_environment("GGK_HYBRIDE_REPLI")
	var physiques := piste == "googoo" or "--fantomes-physiques" in args
	var api: Script = load(LECTEUR) if ResourceLoader.exists(LECTEUR) else null
	resultat = {"piste": piste, "cc": cc, "repli": repli, "physiques": physiques, "moteur": Engine.get_version_info().string}
	verifier(Engine.physics_ticks_per_second == 60 and Engine.time_scale == 1.0, "Cadence physique")
	verifier(partie.ids_bots_medailles.size() == 4 and course.nombre_humains() == 1 and course.speedrun, "Effectif Speedrun")
	var defi_attendu: int = partie.id_bot_or if cc == 1000 and piste in ["googoo", "hmigo", "blocus_2", "alpinus", "voie_lardon"] else 0
	verifier(course.defi_or == defi_attendu, "Défi Or limité aux cinq circuits historiques à 1000 cc")
	var humain: Kart = partie.get_node("Karts/1")
	humain.commandes.suspendu = true
	verifier(humain.commandes is PlayerKartInput and humain.simule() and humain.is_physics_processing(), "Physique du joueur")
	verifier(partie.identites.is_empty(), "Compte invité attendu")
	var attendues := {}
	var chargements := {}
	for medaille: String in MEDAILLES:
		var id: int = partie.ids_bots_medailles.get(medaille, 0)
		var kart := partie.get_node_or_null("Karts/" + str(id)) as Kart
		if not kart:
			verifier(false, "Kart absent " + medaille)
			continue
		karts[medaille] = kart
		attendues[medaille] = not physiques and repli not in [medaille, "tours", "catalogue-absent"]
		verifier(kart.fantome and not kart.rejoue and kart.get_meta("bot_medaille") == medaille, "Identité " + medaille)
		var trace = api.charger(piste, cc, medaille) if api else null
		var compatible: bool = trace != null and trace.compatible(course.piste, course.tours)
		chargements[medaille] = {"chargee": trace != null, "compatible": compatible}
		if repli == "tours":
			verifier(trace != null and not compatible, "La trace doit charger puis être incompatible " + medaille)
		elif piste == "googoo" or repli in [medaille, "catalogue-absent"]:
			verifier(trace == null, "La trace doit être refusée " + medaille)
		elif attendues[medaille]:
			verifier(compatible, "Trace valide et compatible requise " + medaille)
		if not attendues[medaille] or not compatible:
			continue
		traces[medaille] = trace
		chargements[medaille].pas = trace.nombre_pas()
		chargements[medaille].sha256 = trace.sha256
		verifier(trace.provenance.get("source_physique", false) and trace.provenance.get("lectures_actives", -1) == 0,
			"Provenance physique " + medaille)
		var miroir := Kart.new()
		miroir.commandes = KartInput.new()
		miroir.add_child(miroir.commandes)
		miroir.collision_layer = 0
		miroir.collision_mask = 0
		root.add_child(miroir)
		miroir.set_physics_process(false)
		miroirs[medaille] = miroir
		trace.appliquer(miroir, 0)
		var premier := etat(miroir)
		verifier(miroir.global_transform.is_equal_approx(course.piste.grille[0].global_transform), "Pose zéro sur la grille " + medaille)
		trace.appliquer(miroir, -1)
		verifier(premier == etat(miroir), "Borne inférieure " + medaille)
		trace.appliquer(miroir, trace.nombre_pas() - 1)
		var dernier := etat(miroir)
		trace.appliquer(miroir, trace.nombre_pas() + 60)
		verifier(dernier == etat(miroir), "Borne supérieure " + medaille)
	resultat.chargements = chargements
	if not erreurs.is_empty():
		await fermer()
		terminer()
		return
	var ids: Dictionary = partie.ids_bots_medailles.duplicate()
	var premier := await mesurer(attendues, not repli.is_empty(), false)
	resultat.premier = premier
	if repli.is_empty():
		relancer(ids)
		var interruption := await mesurer(attendues, false, true)
		resultat.interruption = interruption
		verifier(not interruption.sauts.is_empty(), "Relance après un décollage ou un saut")
		relancer(ids)
		var relance := await mesurer(attendues, false, false)
		resultat.relance = relance
		for medaille: String in traces:
			verifier(premier.portes[medaille] == relance.portes[medaille], "Portes différentes après relance " + medaille)
			verifier(premier.tours[medaille] == relance.tours[medaille], "Tours différents après relance " + medaille)
	await fermer()
	terminer()

func fermer() -> void:
	for miroir: Kart in miroirs.values():
		miroir.queue_free()
	miroirs.clear()
	traces.clear()
	multiplayer_poll = false
	for lecteur in root.find_children("*", "AudioStreamPlayer", true, false) + root.find_children("*", "AudioStreamPlayer3D", true, false):
		lecteur.stop()
		lecteur.stream = null
	partie.queue_free()
	karts.clear()
	partie = null
	course = null
	await process_frame
	await process_frame
	root.multiplayer.multiplayer_peer.close()
	root.multiplayer.auth_callback = Callable()
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(2.5).timeout
	OS.delay_msec(100)
	await process_frame

func relancer(ids: Dictionary) -> void:
	verifier(course.peut_recommencer(), "Relance permise")
	partie.recommencer_speedrun()
	verifier(partie.phase == "depart" and partie.ids_bots_medailles == ids, "Relance réelle et mêmes identités")
	if resultat.piste == "aleatoire":
		verifier(course.defi_or == 0 and course.recompense.is_empty(), "Aucun défi Or après relance du Grand Tirage")
	for medaille: String in karts:
		var id: int = ids[medaille]
		var e: Dictionary = course.pilotes[id]
		var kart: Kart = karts[medaille]
		verifier(is_same(kart, partie.get_node("Karts/" + str(id))), "Le kart existe encore " + medaille)
		verifier(e.tour == 1 and e.porte == 0 and e.temps == 0 and e.passages.is_empty(), "État de course remis à zéro " + medaille)
		verifier(not kart.aura.en_vol and not kart.aura.figure, "État de saut remis à zéro " + medaille)

func etat(kart: Kart) -> Array:
	return [kart.global_transform, kart.velocity, kart.vitesse_avant, kart.volant, kart.au_sol,
		kart.derape, kart.sens_derapage, kart.palier, kart.turbo_restant, kart.charge,
		kart.aura.en_vol, kart.aura.figure, kart.commandes.direction, kart.commandes.gaz,
		kart.commandes.frein, kart.commandes.derapage, kart.commandes.derapage_appui]

func mesurer(attendues: Dictionary, court: bool, apres_saut: bool) -> Dictionary:
	var portes := {}
	var tours := {}
	var arriver := {}
	var mesures := {}
	var dernier_secteur := {}
	var precedent := {}
	var sol_vu := {}
	var saut := {}
	var horloge_avant := Time.get_ticks_msec()
	var total: int = course.piste.portes.size() * course.tours
	for medaille: String in karts:
		var kart: Kart = karts[medaille]
		portes[medaille] = []
		tours[medaille] = []
		dernier_secteur[medaille] = 0
		precedent[medaille] = kart.global_position
		sol_vu[medaille] = false
		mesures[medaille] = {"poses": 0, "ecart_m": 0.0, "pas_etat_different": 0,
			"deplacement_m": 0.0, "barrieres_fermees": 0, "charge_max": 0.0,
			"pilote": kart.commandes.get_script().resource_path}
	partie.fin_ms = 0
	var pas := -1
	while pas < 18000 and arriver.size() < karts.size():
		horloge_avant = Time.get_ticks_msec()
		await physics_frame
		if partie.phase == "depart":
			continue
		pas = course.pas - 1
		var horloge_apres := Time.get_ticks_msec()
		for medaille: String in karts:
			var kart: Kart = karts[medaille]
			var lire: bool = attendues[medaille]
			var cle: String = ("relance" if apres_saut else "course") + "/" + medaille
			var active: bool = kart.call("trajectoire_active") if kart.has_method("trajectoire_active") else false
			verifier(active == lire and kart.simule() != lire and kart.is_physics_processing() != lire, "Mode effectif " + cle)
			verifier(not kart.rejoue, "État replay humain réservé " + cle)
			var m: Dictionary = mesures[medaille]
			var e: Dictionary = course.pilotes[int(str(kart.name))]
			if not arriver.has(medaille):
				var secteur: int = total if e.temps else (e.tour - 1) * course.piste.portes.size() + e.porte
				if secteur != dernier_secteur[medaille]:
					verifier(secteur == dernier_secteur[medaille] + 1 and not e.abandon, "Une porte dans l’ordre " + cle)
					portes[medaille].append(pas)
					dernier_secteur[medaille] = secteur
				if tours[medaille].size() != e.passages.size():
					tours[medaille].append(pas)
				if e.temps:
					verifier(int(e.temps) + course.debut >= horloge_avant and int(e.temps) + course.debut <= horloge_apres, "Chrono pris sur l’horloge serveur " + cle)
					verifier(e.passages.size() == course.tours and e.passages[-1] == e.temps and course.limite == 0, "Arrivée serveur et tours " + cle)
					arriver[medaille] = {"pas": pas, "ms_monotones_banc_accelere": e.temps}
				if lire and traces.has(medaille):
					var miroir: Kart = miroirs[medaille]
					traces[medaille].appliquer(miroir, pas)
					# Le classement peut figer le kart au tick de l'arrivée ou au
					# prochain envoi. Sa pose finale reste celle de la trace.
					miroir.course_bloquee = e.temps > 0 and kart.course_bloquee
					m.poses += 1
					m.ecart_m = maxf(m.ecart_m, kart.global_position.distance_to(miroir.global_position))
					var obtenu := etat(kart)
					var attendu := etat(miroir)
					if obtenu != attendu:
						m.pas_etat_different += 1
						if not m.has("premier_ecart"):
							m.premier_ecart = {"pas": pas, "mesure": str(obtenu), "attendu": str(attendu)}
					miroir.course_bloquee = false
			var distance := kart.global_position.distance_to(precedent[medaille])
			if course.variante and not arriver.has(medaille):
				m.barrieres_fermees += ControlePont.franchissements(course.variante, precedent[medaille], kart.global_position)
			precedent[medaille] = kart.global_position
			m.deplacement_m += distance
			m.charge_max = maxf(m.charge_max, kart.charge)
			verifier(kart.global_transform.is_finite(), "Pose finie " + cle)
			if kart.au_sol:
				sol_vu[medaille] = true
			elif pas > 30 and sol_vu[medaille] and (kart.aura.en_vol or kart.commandes.derapage or kart.velocity.dot(kart.up_direction) > 1.5) and not saut.has(medaille):
				saut[medaille] = {"pas": pas, "aura": kart.aura.en_vol}
		if (court and pas >= 120) or (apres_saut and (not saut.is_empty() or pas >= 1800)) or partie.phase == "scores":
			break
	for medaille: String in karts:
		var m: Dictionary = mesures[medaille]
		verifier(m.deplacement_m > 1.0, "Mouvement visible " + medaille)
		if course.variante and medaille != "diamant":
			verifier(m.barrieres_fermees == 0, "Pont fermé respecté " + medaille)
		if traces.has(medaille):
			verifier(m.poses > 30 and m.ecart_m <= 0.00001 and m.pas_etat_different == 0, "Poses et états fidèles à 60 Hz " + medaille)
		if court or apres_saut:
			continue
		verifier(arriver.has(medaille) and portes[medaille].size() == total, "Toutes les portes et l’arrivée " + medaille)
		if traces.has(medaille):
			verifier(portes[medaille] == Array(traces[medaille].portes_pas), "Portes aux pas de la source physique " + medaille)
			verifier(tours[medaille] == Array(traces[medaille].passages_pas), "Tours aux pas de la source physique " + medaille)
	for i in MEDAILLES.size() - 1:
		var rapide: String = MEDAILLES[i]
		var lent: String = MEDAILLES[i + 1]
		if arriver.has(rapide) and arriver.has(lent):
			verifier(arriver[rapide].pas < arriver[lent].pas, "Ordre des arrivées " + rapide + "/" + lent)
	return {"portes": portes, "tours": tours, "arrivees": arriver, "mesures": mesures, "sauts": saut, "dernier_pas": pas}

func terminer() -> void:
	resultat.erreurs = erreurs
	print("HYBRIDE ", JSON.stringify(resultat))
	quit(0 if erreurs.is_empty() else 1)
