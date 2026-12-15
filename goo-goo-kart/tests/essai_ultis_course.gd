extends SceneTree
## nice -n 10 godot --headless --fixed-fps 60 -s tests/essai_ultis_course.gd

var erreurs := 0
var partie: Node
var pouvoirs: Node
var combat: Node
var a: Kart
var b: Kart

func _initialize() -> void:
	essayer.call_deferred()

func verifier(ok: bool, texte: String) -> void:
	if not ok:
		erreurs += 1
		push_error(texte)

func preparer(piste := "") -> void:
	partie = (load("res://partie/partie.tscn") as PackedScene).instantiate()
	root.add_child(partie)
	partie.set_physics_process(false)
	partie.serveur = true
	if piste != "":
		partie.charger_course("res://modes/course/%s/%s.tscn" % [piste, piste])
	await physics_frame
	await physics_frame
	partie._inscrire_kart(-1, "Source", 0)
	partie._inscrire_kart(-2, "Cible", 2)
	pouvoirs = partie.get_node("Pouvoirs")
	combat = partie.get_node("Combat")
	a = pouvoirs.kart(-1)
	b = pouvoirs.kart(-2)
	a.set_physics_process(false)
	b.set_physics_process(false)
	pouvoirs.set_physics_process(false)
	if partie.course:
		partie.course.commencer()
		franchir_balade()
		partie.fin_ms = 0
		partie.course.avancer()
	else:
		partie.phase = "en_cours"
	combat.etats[-2].protection = 0

func franchir_balade() -> void:
	if partie.phase == "balade":
		pouvoirs.activer_pour(-1, false)
		partie.course.ultis.decider_bot(-1, a)
		verifier(pouvoirs.effets.is_empty() and pouvoirs.secondes_recharge(-1) == 0, "Aucun ulti pendant la balade")
		partie.fin_ms = 0
		partie.course.avancer()
	verifier(partie.phase == "depart" and partie.course.pilotes.size() == 2, "Mise en grille des deux bots")
	# Le test saute les trois secondes du décompte et donc le délai de publication précédent.
	partie.course.publier_a = 0

func lancer(type: String, tirage := "") -> void:
	pouvoirs.vider()
	a.turbo_restant = 0
	pouvoirs.pilotes[-1] = type
	pouvoirs.prochain[-1] = type if tirage.is_empty() else tirage
	pouvoirs.recharge[-1] = 0
	pouvoirs.activer_pour(-1, false)
	verifier(pouvoirs.secondes_recharge(-1) == (24 if type == "googoo" else 30), "Recharge " + type)
	print("Essai ", type, " ", tirage)

func effets(type: String) -> Array:
	return pouvoirs.effets.values().filter(func(e): return e.type == type)

func pas(duree := .016) -> void:
	pouvoirs._physics_process(duree)

func ralentissement(type: String, facteur: float, duree: float) -> void:
	var liste := effets(type)
	verifier(liste.size() == 1 and is_equal_approx(liste[0].restant, duree), "Durée " + type)
	pas()
	verifier(is_equal_approx(b.facteur_glisse, facteur) and not b.inverse and not b.paralyse and b.ordre == -1, "Conduite " + type)
	verifier(combat.etats[-2].pv == 100, "Aucun dégât " + type)

func placer(k: Kart, d: float, x := 0.0) -> void:
	var piste: Path3D = partie.course.piste
	k.global_transform = (piste.global_transform * piste.repere(d)).translated_local(Vector3(x, .12, 0))
	partie.course.pilotes[int(str(k.name))].abscisse = d

func verifier_marque(e: Dictionary) -> void:
	# Les effets visuels sont normalement omis en headless.
	var bouteille := preload("res://effets/bouteille_missile.tscn").instantiate()
	bouteille.position = e.position
	bouteille.basis = preload("res://partie/pose_sol.gd").orientation(e.pose_sol.normale)
	partie.add_child(bouteille)
	bouteille.demarrer({"marque_course": true, "destination": e.position + e.direction, "rayon": e.pose_sol.rayon})
	var cercle := bouteille.get_child(-1) as MeshInstance3D
	verifier(cercle != null and cercle.top_level and cercle.mesh.get_surface_count() == 1, "Cercle fixe au plafond")
	bouteille.free()

func bataille() -> void:
	await preparer()
	lancer("carbo")
	verifier(a.turbo_restant == 4.0, "Turbo Bataille")
	pas()
	verifier(is_equal_approx(a.facteur_glisse, 1.65), "Glisse Bataille")
	lancer("hmigo")
	b.position = a.position + a.global_basis.x
	pas(.5)
	verifier(combat.etats[-2].pv == 65 and effets("paralyse")[0].restant == 2.5, "Bras Bataille")
	lancer("dj_alpinus")
	pas(.6)
	verifier(combat.etats[-2].pv == 45 and effets("brouille")[0].restant == 7.0, "Onde Bataille")
	lancer("remy")
	b.position = a.position - a.global_basis.z
	pas()
	verifier(pouvoirs.actif(-2, "ordres_remy") and effets("ordres_remy")[0].restant == 6.0, "Ordres Bataille")
	lancer("vinaigre")
	verifier(effets("sbire").size() == 6 and effets("sbire")[0].restant == 6.0, "Sbires Bataille")
	partie.free()

func voie_lardon() -> void:
	await preparer("voie_lardon")
	var piste: Path3D = partie.course.piste
	# L'étage supérieur du huit ne doit pas attirer Rémy depuis le bas.
	placer(a, piste.curve.get_closest_offset(Vector3.ZERO) - 2)
	placer(b, piste.curve.get_closest_offset(Vector3(0, 36, 0)))
	lancer("remy")
	verifier(effets("missile")[0].cible == 0, "Pas de poursuite entre les deux étages")
	var d := 0.0
	while d < piste.curve.get_baked_length() and piste.repere(d).basis.y.y > -.99:
		d += 1
	# Après la torsion, les trois empreintes tiennent entièrement sur la chaussée.
	d += 35.0
	placer(a, d)
	placer(b, d + 2.2)
	verifier(a.haut_effets().y < -.95, "Portion inversée")
	lancer("googoo")
	verifier(effets("flaque").size() == 3 and effets("flaque")[0].restant == 6.0, "Trois flaques au plafond")
	pas()
	ralentissement("ralenti_flaque", .7, 1.5)
	pas(1.6)
	placer(b, d + 7.2)
	pas()
	verifier(effets("ralenti_flaque").is_empty(), "Un seul contact par jet")
	lancer("aleatoire", "googoo")
	pas()
	ralentissement("ralenti_flaque", .7, 1.5)
	placer(b, d, 4)
	lancer("hmigo")
	pas(.5)
	verifier(pouvoirs.actif(-2, "paralyse") and effets("paralyse")[0].restant == .5, "Paralysie Course")
	placer(b, d + 2)
	lancer("remy")
	pas()
	ralentissement("leve_pied", .65, 1.5)
	lancer("margeniol")
	verifier(not a.frappe_immobile and effets("bouteille").size() == 3, "Salve mobile")
	if not effets("bouteille").is_empty():
		verifier_marque(effets("bouteille")[0])
	placer(b, d + 32) # Premier impact à 300cc.
	pas(.89)
	verifier(not pouvoirs.actif(-2, "ralenti_frappe"), "Avertissement avant impact")
	pas(.02)
	ralentissement("ralenti_frappe", .65, 1.5)
	placer(b, d + 1.6)
	lancer("vinaigre")
	verifier(effets("sbire").size() == 6, "Six sbires")
	pas()
	ralentissement("ralenti_sbire", .55, 1.0)
	lancer("carbo")
	pas()
	verifier(a.turbo_restant == 2 and a.facteur_glisse == 1.0, "Turbo standard")
	ralentissement("ralenti_carbo", .75, 1.0)
	partie.course.ultis.ralentir(effets("carbo")[0], -2, "ralenti_flaque", .7)
	pas()
	verifier(is_equal_approx(b.facteur_glisse, .7), "Seul le ralentissement le plus fort s'applique")
	a.turbo(3.0)
	pas(2.1)
	verifier(a.turbo_restant == 3.0, "Turbo de plaque préservé")
	placer(b, d + 11)
	lancer("dj_alpinus")
	pas(.6)
	verifier(not pouvoirs.actif(-2, "danse"), "Hors des 10 m")
	placer(b, d + 5)
	partie.course.pilotes[-2].abscisse += 300
	lancer("dj_alpinus")
	pas(.6)
	verifier(not pouvoirs.actif(-2, "danse"), "Pas d'onde entre branches")
	placer(b, d + 5)
	lancer("dj_alpinus")
	pas(.6)
	ralentissement("danse", .75, 1.5)
	verifier(not pouvoirs.actif(-2, "brouille") and b.velocity.is_zero_approx(), "Ni brouillage ni poussée")
	pouvoirs.vider()
	partie._commencer()
	franchir_balade()
	partie.fin_ms = 0
	partie.set_physics_process(true)
	pouvoirs.set_physics_process(true)
	a.set_physics_process(true)
	b.set_physics_process(true)
	pouvoirs.pilotes[-1] = "dj_alpinus"
	pouvoirs.pilotes[-2] = "remy"
	pouvoirs.prochain[-1] = "dj_alpinus"
	pouvoirs.prochain[-2] = "remy"
	for i in 180:
		await physics_frame
	verifier(partie.phase == "en_cours" and partie.course.pilotes[-1].distance > 0 and partie.course.pilotes[-2].distance > 0, "Les deux bots ont franchi le départ")
	verifier(pouvoirs.secondes_recharge(-1) > 0 and pouvoirs.secondes_recharge(-2) > 0, "Deux bots en Course sur La Voie Lardon")
	print("Bots en Course, recharges restantes ", pouvoirs.secondes_recharge(-1), " et ", pouvoirs.secondes_recharge(-2))
	partie.free()

func blocus() -> void:
	await preparer("blocus_2")
	placer(a, 5)
	placer(b, 13)
	pouvoirs.prochain[-1] = "carbo"
	partie.course.ultis.decider_bot(-1, a)
	verifier(pouvoirs.actif(-1, "carbo"), "Carbo en ligne droite")
	var mur := StaticBody3D.new()
	var forme := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = Vector3(6, 3, .25)
	forme.shape = boite
	mur.add_child(forme)
	partie.add_child(mur)
	mur.position = (a.position + b.position) * .5
	await physics_frame
	await physics_frame
	lancer("remy")
	for i in 30:
		pas()
	verifier(effets("missile").is_empty() and not pouvoirs.actif(-2, "leve_pied"), "Rémy arrêté par un mur")
	partie.free()

func passerelle() -> void:
	await preparer("googoo")
	var v: Node = partie.course.variante
	a.global_transform = v.jardin.repere(v.PONT, 16).translated_local(Vector3(0, .12, 0))
	lancer("margeniol")
	verifier(effets("bouteille").size() == 3 and effets("bouteille")[0].pose_sol.pont, "Marques sur la passerelle")
	# En 300cc, les impacts les plus éloignés peuvent dépasser le tablier.
	var sur_pont := effets("bouteille").filter(func(e): return e.pose_sol.pont).size()
	v.appliquer([3, 13.0, 40.0, true, true, 0.0])
	pas()
	verifier(effets("bouteille").size() == 3 - sur_pont and
		effets("bouteille").all(func(e): return not e.pose_sol.pont), "Retrait des impacts du pont à la fonte")
	partie.free()

func essayer() -> void:
	await bataille()
	await voie_lardon()
	await blocus()
	await passerelle()
	print("Ultis Course et Bataille : %d erreur(s)" % erreurs)
	quit(int(erreurs > 0))
