extends SceneTree
## Vol d'aura et chute, par les vrais points d'entrée du serveur : Combat.blesser,
## l'impact d'un GooGoo Time de Course, une zone de chute et la sortie du ruban,
## puis le klaxon par le vrai nœud Klaxon de la Partie.
var erreurs := 0
var compteur := 0

func _initialize() -> void:
	executer.call_deferred()

func verifier(ok: bool, texte: String) -> void:
	compteur += 1
	if not ok:
		erreurs += 1
		printerr("AURA VOL ÉCHEC : " + texte)

func executer() -> void:
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	root.add_child(partie)
	partie.set_physics_process(false)
	partie.charger_course("res://modes/course/voie_lardon/voie_lardon.tscn", 300, false, false)
	# Laisser passer le remplissage différé des bots, qui retirerait la victime.
	await process_frame
	partie.nombre_bots = 1
	partie._inscrire_kart(1, "Voleur", 0)
	partie._inscrire_kart(-2, "Victime", 0)
	var course = partie.course
	course.set_process(false)
	while not course.aura_circuits.termine:
		await physics_frame
	var voleur: Kart = partie.get_node("Karts/1")
	var victime: Kart = partie.get_node("Karts/-2")
	for kart in [voleur, victime]:
		kart.set_physics_process(false)
	partie._commencer()
	course.mettre_en_grille()
	partie.phase = "en_cours"
	var combat = partie.get_node("Combat")

	# Coup d'objet : la victime perd 10, le voleur gagne exactement 10.
	voleur.aura.points = 30
	victime.aura.points = 50
	combat.blesser(-2, 1, 20, "knacké")
	verifier(victime.aura.points == 40 and voleur.aura.points == 40, "vol de 10 : %s / %s" % [victime.aura.points, voleur.aura.points])
	verifier(victime.aura.message.begins_with("AURA VOLÉE") and voleur.aura.message.begins_with("VOL D'AURA"), "messages du vol")

	# Abri de 2 s : un deuxième coup immédiat ne vole rien.
	course.pilotes[-2].gel = 0
	combat.blesser(-2, 1, 20, "knacké")
	verifier(victime.aura.points == 40 and voleur.aura.points == 40, "abri après un vol")

	# GooGoo Time de Course, abri levé : vol limité à ce que la victime possède.
	victime.aura._abri_vol_ms = 0
	victime.aura.points = 4
	course.ultis.impact({"type": "missile", "source": 1}, -2)
	verifier(victime.aura.points == 0 and voleur.aura.points == 44, "vol limité aux points restants")

	# Plafond du voleur et victime à zéro.
	victime.aura._abri_vol_ms = 0
	voleur.aura.points = 95
	victime.aura.points = 60
	course.ultis.impact({"type": "missile", "source": -2}, 1)
	verifier(voleur.aura.points == 85 and victime.aura.points == 70, "vol dans l'autre sens")
	victime.aura._abri_vol_ms = 0
	voleur.aura._abri_vol_ms = 0
	victime.aura.points = 60
	combat.blesser(-2, 1, 20, "knacké")
	verifier(voleur.aura.points == 95 and victime.aura.points == 50, "plafond 100 : %s" % voleur.aura.points)

	# Le décor et ses propres coups ne volent rien.
	victime.aura._abri_vol_ms = 0
	combat.blesser(-2, -2, 20, "condamné", Vector3.ZERO, true)
	combat.blesser(-2, 1, 20, "noyé", Vector3.ZERO, true)
	verifier(victime.aura.points == 50, "décor sans vol")

	# Chute par une zone : −10, et rien pendant un saut (seule la pénalité du saut).
	var zone = load("res://modes/course/zone_chute.tscn").instantiate()
	partie.add_child(zone)
	victime.aura.points = 50
	zone._entrer(victime)
	verifier(victime.aura.points == 40 and victime.aura.message.begins_with("CHUTE"), "zone de chute −10")
	victime.aura.points = 6
	zone._entrer(victime)
	verifier(victime.aura.points == 0, "chute plancher 0")
	victime.aura.points = 50
	victime.aura.en_vol = true
	course.chuter(course.pilotes[-2])
	verifier(victime.aura.points == 35, "chute en saut : seulement −15 du saut (%s)" % victime.aura.points)

	# Sortie du ruban détectée par la mesure du serveur.
	victime.aura.points = 50
	var e: Dictionary = course.pilotes[-2]
	course.mesurer(e, victime.global_position + Vector3.DOWN * 40.0, Time.get_ticks_msec())
	verifier(victime.aura.points == 40, "sortie du ruban −10 (%s)" % victime.aura.points)

	# Le replacement manuel ne coûte rien.
	victime.aura.points = 50
	course.replacer(e)
	verifier(victime.aura.points == 50, "replacement manuel gratuit")

	# Klaxon après un vol, près de la victime : +5 une seule fois, et 1 s d'attente.
	var klaxon = partie.get_node("Klaxon")
	victime.aura._abri_vol_ms = 0
	victime.aura.points = 50
	voleur.aura.points = 20
	combat.blesser(-2, 1, 20, "knacké")
	verifier(voleur.aura.points == 30 and voleur.aura.klaxon_possible(), "vol ouvre la fenêtre de klaxon")
	verifier(klaxon.klaxonner(1) and voleur.aura.points == 35, "klaxon après vol +5 (%s)" % voleur.aura.points)
	verifier(voleur.aura.message.begins_with("KLAXON"), "message du klaxon")
	verifier(not klaxon.klaxonner(1), "attente d'une seconde")
	klaxon._prochain.clear()
	verifier(klaxon.klaxonner(1) and voleur.aura.points == 35, "une seule récompense par fenêtre")

	# Trop loin de la victime : rien, mais la fenêtre reste ouverte si on revient.
	victime.aura._abri_vol_ms = 0
	combat.blesser(-2, 1, 20, "knacké")
	var place := victime.global_position
	victime.global_position = voleur.global_position + Vector3(0, 0, 60)
	klaxon._prochain.clear()
	verifier(klaxon.klaxonner(1) and voleur.aura.points == 45, "klaxon trop loin sans gain (%s)" % voleur.aura.points)
	victime.global_position = voleur.global_position + Vector3(3, 0, 0)
	klaxon._prochain.clear()
	klaxon.klaxonner(1)
	verifier(voleur.aura.points == 50, "klaxon revenu près de la victime +5")
	victime.global_position = place

	# Figure réussie : fenêtre ouverte sans condition de distance.
	voleur.aura.points = 10
	voleur.aura.en_vol = true
	voleur.aura.terminer(voleur, true)
	klaxon._prochain.clear()
	klaxon.klaxonner(1)
	verifier(voleur.aura.points == 35, "figure +20 puis klaxon +5 (%s)" % voleur.aura.points)

	# Fenêtre transmise au client par l'instantané d'aura.
	voleur.aura.ouvrir_klaxon(0)
	var copie = preload("res://karts/aura_kart.gd").new()
	copie.appliquer(voleur.aura.instantane(), false)
	verifier(copie.klaxon_possible() and copie.points == voleur.aura.points, "fenêtre répliquée")
	voleur.aura.klaxonner()
	copie.appliquer(voleur.aura.instantane(), true)
	verifier(not copie.klaxon_possible(), "fenêtre fermée répliquée")

	# Hors course en cours : le klaxon sonne mais ne rapporte rien.
	partie.phase = "scores"
	voleur.aura.ouvrir_klaxon(0)
	var avant: float = voleur.aura.points
	klaxon._prochain.clear()
	verifier(klaxon.klaxonner(1) and voleur.aura.points == avant, "klaxon hors course sans aura")

	# Hors course en cours : ni vol, ni chute.
	victime.aura._abri_vol_ms = 0
	victime.aura.points = 50
	course.voler_aura(1, -2)
	verifier(victime.aura.points == 50, "pas de vol hors course")

	print("AURA VOL : %d vérifications, %d erreur(s)" % [compteur, erreurs])
	partie.queue_free()
	await process_frame
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(0.3).timeout
	quit(int(erreurs > 0))
