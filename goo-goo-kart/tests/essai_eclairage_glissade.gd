extends SceneTree
## Depuis goo-goo-kart, avec un affichage :
## godot --fixed-fps 60 --resolution 960x540 -s tests/essai_eclairage_glissade.gd -- --mode course --piste res://modes/course/voie_lardon/voie_lardon.tscn --bots 0 --balade 0 --qualite 2

func _initialize() -> void:
	verifier.call_deferred()


## Deux zones au centre du modèle dans le cadrage de poursuite à 960 × 540.
## Le turbo éloigne la caméra et Carbo-man est alors allongé.
func luminosite(zone: Rect2i) -> float:
	var image := root.get_texture().get_image().get_region(zone)
	var total := 0.0
	for y in image.get_height():
		for x in image.get_width():
			total += image.get_pixel(x, y).get_luminance()
	return total / zone.get_area()


func verifier() -> void:
	if DisplayServer.get_name() == "headless" or root.size != Vector2i(960, 540):
		printerr("L’essai nécessite un affichage de 960 × 540.")
		quit(1)
		return
	var partie := (load("res://partie/partie.tscn") as PackedScene).instantiate()
	partie.serveur = true
	partie.solo = true
	partie.pilote_solo = 6
	root.add_child(partie)
	if not partie.course or not partie.course.piste.gravite_piste or partie.course.balade_s != 0:
		printerr("Lancer avec la piste magnétique et --balade 0, comme indiqué en tête du fichier.")
		quit(1)
		return
	var kart := partie.get_node("Karts/1") as Kart
	var pouvoirs: Node = partie.get_node("Pouvoirs")
	partie._commencer()
	partie.fin_ms = 0
	await physics_frame
	await physics_frame
	var erreurs := 0
	for distance in [90.0, 620.0]:
		pouvoirs.vider()
		pouvoirs.recharge[1] = 0
		partie.get_node("Combat").etats[1].protection = 0
		await placer(partie, kart, distance)
		var assis := luminosite(Rect2i(460, 289, 40, 33))
		pouvoirs.activer_pour(1, false)
		for i in 20:
			await RenderingServer.frame_post_draw
		var glisse := luminosite(Rect2i(470, 308, 20, 25))
		print("À %s m, assis %.2f, en glissade %.2f" % [distance, assis, glisse])
		if not pouvoirs.actif(1, "carbo") or kart.get_node("KartRig").visible:
			push_error("La glissade n’a pas remplacé le kart.")
			erreurs += 1
		elif glisse < assis * 0.8:
			push_error("Carbo-man perd plus de 20 % de luminosité pendant la glissade.")
			erreurs += 1
	# Même pilote et même cadrage, avec le matériau métallique du Bot or.
	# Sans radiance du ciel, il ne reste pratiquement que son émission brune.
	pouvoirs.vider()
	var rig := kart.get_node("KartRig") as KartRig
	rig.dore = true
	rig.appliquer_couleur()
	for distance in [90.0, 620.0]:
		await placer(partie, kart, distance)
		var or_kart := luminosite(Rect2i(460, 289, 40, 33))
		print("À %s m, or %.2f" % [distance, or_kart])
		if or_kart < 0.4:
			push_error("Le Bot or est trop sombre à %s m." % distance)
			erreurs += 1
	partie.free()
	quit(int(erreurs > 0))


func placer(partie: Node, kart: Kart, distance: float) -> void:
	var pose: Transform3D = partie.course.piste.repere(distance)
	partie.course.pilotes[1].abscisse = distance
	partie.course.pilotes[1].precedent = pose.origin
	kart.reapparaitre(pose.translated_local(Vector3.UP * 0.1))
	for i in 12:
		await RenderingServer.frame_post_draw
