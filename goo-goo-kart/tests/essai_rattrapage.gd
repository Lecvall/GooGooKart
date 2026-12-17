extends SceneTree
## nice -n 10 godot --headless --max-fps 60 -s tests/essai_rattrapage.gd
## Captures avec GGK_CAPTURES, sans --headless et avec --resolution 1600x900.
const R := preload("res://modes/course/rattrapage.gd")
const PISTE := "res://modes/course/googoo/googoo.tscn"
var dossier := OS.get_environment("GGK_CAPTURES")
var erreurs := 0

func _initialize() -> void:
	essayer.call_deferred()

func verifier(ok: bool, message: String) -> void:
	if not ok:
		erreurs += 1
		push_error(message)

func photo(nom: String) -> void:
	if dossier.is_empty():
		return
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	verifier(root.get_texture().get_image().save_png(dossier.path_join(nom + ".png")) == OK, nom)

func essayer() -> void:
	verifier(R.palier(1,8,0) == -1 and R.palier(2,8,0) == 0 and R.palier(5,8,0) == 1
		and R.palier(8,8,0) == 2 and R.palier(2,8,4) == 3, "Paliers de tirage")
	for speedrun in ([true, false] if dossier.is_empty() else []):
		var vide: Node = load("res://partie/partie.tscn").instantiate()
		vide.serveur = true
		root.add_child(vide)
		vide.charger_course(PISTE, 150, speedrun, speedrun)
		verifier(vide.get_node("Cubes").cubes.is_empty() and not vide.course.rattrapage, "Cubes interdits")
		vide.queue_free()
		await process_frame
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	root.add_child(partie)
	partie.set_physics_process(false)
	await process_frame
	partie.charger_course(PISTE)
	partie.solo = true
	partie._inscrire_kart(1, "Camille", 0)
	partie._inscrire_kart(-1, "Hmigo", 2)
	partie._inscrire_kart(-2, "Rémy", 3)
	var c: Node = partie.course
	c.balade_s = 0
	partie._commencer()
	partie.fin_ms = 0
	c.avancer()
	var combat: Node = partie.get_node("Combat")
	var e: Dictionary = combat.etats[1]
	var k: Kart = partie.get_node("Karts/1")
	var autre: Kart = partie.get_node("Karts/-1")
	var dernier: Kart = partie.get_node("Karts/-2")
	k.global_transform = Transform3D(Basis.IDENTITY, Vector3(-64,0.12,-29))
	autre.global_transform = k.global_transform.translated(Vector3(0.6,0,-13))
	dernier.global_transform = k.global_transform.translated(Vector3(-2,0,18))
	c.pilotes[1].distance = 9
	c.pilotes[-1].distance = 22
	c.pilotes[-2].distance = -9
	c.debut -= 3000
	c.publier()
	verifier(not combat.donner_arme(-1), "Premier sans objet")
	partie.id_bot_or = -2
	verifier(not combat.donner_arme(-2), "Bot or sans objet")
	partie.id_bot_or = 0
	var cubes: Node = partie.get_node("Cubes")
	var origine := k.global_transform
	k.global_transform = cubes.cubes[&"CubeGooGoo0_1"].global_transform
	cubes._physics_process(0.01)
	verifier(cubes.retours.size() == 1 and e.arme in R.OBJETS, "Ramassage sur la piste")
	k.global_transform = origine
	cubes._physics_process(0.36)
	verifier(cubes.retours.is_empty(), "Réapparition")
	combat.hasard.seed = 151
	var trouves := {}
	for i in 400:
		e.arme = ""
		verifier(combat.donner_arme(1) and not combat.donner_arme(1), "Un seul objet")
		trouves[e.arme] = true
		if trouves.size() == R.OBJETS.size():
			break
	verifier(trouves.size() == R.OBJETS.size() and trouves.keys().all(func(n): return n in R.OBJETS), "Objets exclusifs %s" % trouves)
	e.arme = R.TURBO
	e.charges = 1
	k.tir_demande.emit()
	verifier(k.turbo_actif() and e.arme.is_empty(), "Simple turbo")
	e.arme = R.BOUCLIER
	e.charges = 1
	k.tir_demande.emit()
	verifier(e.arme.is_empty() and partie.get_node("Pouvoirs").actif(1, "bouclier"), "Bouclier de Bataille en Course")
	e.arme = R.TRIPLE
	e.charges = 3
	for kart: Kart in [k,autre,dernier]:
		kart.set_physics_process(false)
	if dossier:
		var camera := Camera3D.new()
		root.add_child(camera)
		camera.current = true
		camera.fov = 54
		camera.position = k.position + Vector3(1.7,3.2,5.4)
		camera.look_at(k.position + Vector3(0,0.4,-5))
	await photo("triple-turbo")
	for i in 3:
		k.turbo_restant = 0
		k.tir_demande.emit()
		k.tir_demande.emit()
		verifier(k.turbo_actif() and e.charges == 2-i, "Une charge par poussée")
	verifier(e.arme.is_empty(), "Triple turbo épuisé")
	k.turbo_restant = 0
	e.arme = R.AIMANT
	e.charges = 1
	e.fort = true
	k.tir_demande.emit()
	c.rattrapage.avancer(0.016)
	verifier(e.get("cible") == -1 and k.aspiration.length() > 0.4 and autre.aspiration == Vector3.ZERO, "Verrouillage unilatéral")
	k.set_physics_process(false)
	await photo("aspiration")
	var mur := StaticBody3D.new()
	var forme := CollisionShape3D.new()
	forme.shape = BoxShape3D.new()
	forme.shape.size = Vector3(4,4,0.25)
	mur.add_child(forme)
	mur.position = k.position.lerp(autre.position, 0.5)
	root.add_child(mur)
	await physics_frame
	await physics_frame
	c.rattrapage.avancer(0.016)
	verifier(not e.get("cible") and k.aspiration == Vector3.ZERO and c.rattrapage.cible(k) == 0, "Coupure derrière le mur")
	mur.queue_free()
	await physics_frame
	# Mesurer la poussée dans la simulation de Kart avec une vraie chaussée.
	e.arme = R.AIMANT
	e.charges = 1
	k.tir_demande.emit()
	k.velocity = Vector3.FORWARD * k.stats.vitesse_max
	k.au_sol = true
	k.set_physics_process(true)
	for tick in 9:
		c.rattrapage.avancer(1.0 / 60)
		await physics_frame
	verifier(k.vitesse_avant > k.stats.vitesse_max and k.vitesse_avant <= k.stats.vitesse_max * 1.421, "Poussée plafonnée")
	verifier(k.position.x > origine.origin.x, "Traction vers le sillage")
	autre.position.x += 20
	c.rattrapage.avancer(0.016)
	verifier(not e.cible and k.aspiration == Vector3.ZERO, "Coupure hors du cône")
	partie.queue_free()
	for lecteur in root.get_node("Sons").get_children():
		lecteur.queue_free()
	await create_timer(0.35).timeout
	await process_frame
	await process_frame
	print("Rattrapage · ", erreurs, " erreur(s)")
	quit(int(erreurs > 0))
