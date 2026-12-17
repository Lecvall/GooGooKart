extends Node

const PISTE_TEST := "res://modes/course/piste_test.tscn"
const Cylindree := preload("res://modes/course/cylindree.gd")
const Annuaire := preload("res://modes/course/annuaire.gd")
const TraceCourse := preload("res://modes/course/trace_course.gd")
const Trajectoire := preload("res://bots/trajectoire.gd")
const CIRCUITS_DEFI := ["googoo", "hmigo", "blocus_2", "alpinus", "voie_lardon", "aleatoire", "empire"]
var defis_medailles := {}
var defi_or: int:
	get: return defis_medailles.get("or", 0)
var speedrun := false
var objets := true
var rattrapage: RefCounted
var bilan := {}
var recompense := {}
var reference: Array = []
var cylindree := Cylindree.DEFAUT
var facteur: float = Cylindree.FACTEURS[Cylindree.DEFAUT]
var piste
var chemin: String
var pilotes := {}
var _traces_preparees := {}
var lignes: Array = []
var tours: int
var delai: int
var debut := 0
var limite := 0
var publier_a := 0
var bareme := PackedInt32Array([10,8,6,5,4,3,2,1])
var partie
var gel_ms := 2000
## Balade sans limite de temps : quand tous les humains sont prêts, la mise
## en grille a lieu balade_s secondes plus tard (0 : pas de balade, départ direct).
var balade_s := 10
## Le serveur décide, les clients reçoivent la liste pour l'affichage.
var prets: Array = []
var humains := 0
var humains_publies := -1
## Instant (horloge locale) de la mise en grille, 0 tant que tous ne sont pas prêts.
var lancement := 0
var chrono := 0
var reception := 0
var variante: Node
var bifurcation: Node
var ultis: RefCounted
var aura_circuits: Node3D
## Étapes physiques depuis « Partez ! » : horloge des traces enregistrées et rejouées.
var pas := 0
## Revue d'un record humain : trace rejouée par le kart local.
var lecture: RefCounted
var record_personnel: Node

func ajouter_record_personnel(kart: Kart) -> void:
	if not is_instance_valid(kart) or not speedrun or not partie.revue.is_empty():
		return
	if is_instance_valid(record_personnel):
		record_personnel.queue_free()
	record_personnel = preload("res://modes/course/record_personnel.gd").new()
	record_personnel.course = self
	record_personnel.pilote = kart
	add_child(record_personnel)

func configurer(parent: Node, scene: String) -> bool:
	partie = parent
	chemin = scene
	if not scene.begins_with("res://") or scene != scene.simplify_path() or not ResourceLoader.exists(scene,"PackedScene"):
		return false
	var ressource := load(scene) as PackedScene
	if not ressource:
		return false
	piste = ressource.instantiate()
	if piste.get_script() != preload("res://modes/course/piste.gd"):
		piste.free()
		return false
	parent.get_node("Arene").free()
	add_to_group("gestion_course")
	parent.add_child(piste)
	variante = piste.get_node_or_null("Variante")
	bifurcation = piste.get_node_or_null("Bifurcation")
	if not piste._get_configuration_warnings().is_empty():
		push_error(str(piste._get_configuration_warnings()))
		return false
	if objets:
		rattrapage = preload("res://modes/course/rattrapage.gd").new(self)
	ultis = preload("res://modes/course/ultis.gd").new(self)
	aura_circuits = preload("res://modes/course/aura/circuits.gd").new()
	aura_circuits.name = "AuraCircuits"
	aura_circuits.course = self
	add_child(aura_circuits)
	tours = piste.tours if variante else parent._option_entier("--tours", piste.tours, 99)
	delai = parent._option_entier("--delai-arrivee", 30, 600)
	gel_ms = parent._option_entier("--arret", 2, 30) * 1000
	balade_s = parent._option_entier("--balade", 10, 600, 0)
	var args := OS.get_cmdline_user_args()
	var opt := args.find("--points")
	if opt >= 0 and opt+1 < args.size():
		var valeurs := args[opt+1].split(",")
		if valeurs.size() == 8:
			for i in 8:
				bareme[i] = maxi(0, valeurs[i].to_int())
	return true

## Une relance Speedrun garde la scène et les réglages, mais saute la balade.
func commencer(redemarrage := false) -> void:
	for kart: Kart in partie.get_node("Karts").get_children():
		# La balade qui précède une nouvelle manche reste physique.
		kart.trajectoire = null
		kart.aura.reinitialiser()
	bilan = {}
	recompense = {}
	if speedrun:
		reference = []
		debut = 0
		chrono = 0
		reception = Time.get_ticks_msec()
		publier_a = 0
	pilotes.clear()
	lignes.clear()
	limite = 0
	if variante:
		variante.reinitialiser()
	prets.clear()
	humains_publies = -1
	lancement = 0
	var balade_active := balade_s > 0 or (speedrun and nombre_humains() > 1)
	if balade_active and not redemarrage and not depart_solo():
		# Les pilotes roulent librement, puis tous rejoignent la grille.
		partie._changer_phase("balade", 0)
		publier()
		return
	mettre_en_grille()

func depart_solo() -> bool:
	return speedrun and partie.revue.is_empty() and nombre_humains() == 1

## Une relance Speedrun est réservée au seul pilote humain de la partie.
func peut_recommencer(id := 0) -> bool:
	if id == 0:
		id = multiplayer.get_unique_id()
	if not speedrun or not partie.revue.is_empty() or partie.phase not in ["balade", "depart", "en_cours", "scores"]:
		return false
	var humains: Array = partie.get_node("Karts").get_children().filter(func(kart): return int(str(kart.name)) > 0)
	return humains.size() == 1 and int(str(humains[0].name)) == id

@rpc("any_peer", "call_local", "reliable")
func demander_recommencer() -> void:
	if not partie.serveur or not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if id == 0:
		id = multiplayer.get_unique_id()
	if peut_recommencer(id) and partie.places.has(id) and not partie.chargements_speedrun.has(id):
		partie._commencer(true)

func mettre_en_grille() -> void:
	defis_medailles.clear()
	if cylindree == 1000 and partie.revue.is_empty() and chemin.get_file().get_basename() in CIRCUITS_DEFI:
		for medaille: String in partie.ids_bots_medailles:
			var id: int = partie.ids_bots_medailles[medaille]
			if partie.places.has(id):
				defis_medailles[medaille] = id
	prets.clear()
	lancement = 0
	for id: int in partie.places:
		inscrire(id)
	_preparer_trajectoires()
	partie._changer_phase("depart", 3)
	publier()

## En solo Web, valider une médaille par image pendant la préparation de la carte.
## Le paquet est immuable. Chaque départ reçoit sa propre copie de lecture.
func precharger_trajectoires() -> void:
	var circuit := chemin.get_file().get_basename()
	if variante or circuit not in Trajectoire.CIRCUITS or "--fantomes-physiques" in OS.get_cmdline_user_args():
		return
	for medaille: String in partie.ids_bots_medailles:
		var trace := Trajectoire.charger(circuit, cylindree, medaille)
		if trace:
			_traces_preparees[medaille] = trace
		await RenderingServer.frame_post_draw

## Seul le serveur (y compris solo et revue) choisit les références. Un
## remplaçant inscrit en pleine course conserve son pilote jusqu'à la grille
## suivante. Le pont de GooGoo dépend des joueurs et reste toujours physique.
func _preparer_trajectoires() -> void:
	if not partie.serveur or not multiplayer.is_server() or not partie.fantomes:
		return
	if variante or "--fantomes-physiques" in OS.get_cmdline_user_args():
		return
	var circuit := chemin.get_file().get_basename()
	if circuit not in Trajectoire.CIRCUITS or chemin != "res://modes/course/%s/%s.tscn" % [circuit, circuit]:
		return
	if piste.scene_file_path != chemin:
		return
	# Une seule empreinte pour les quatre médailles, avant le décompte.
	var empreinte := Trajectoire.geometrie(piste)
	for medaille: String in partie.ids_bots_medailles:
		var id: int = partie.ids_bots_medailles[medaille]
		if id >= 0 or partie.places.get(id) != 0:
			continue
		var kart: Kart = partie.get_node("Karts/" + str(id))
		if not kart.fantome or not kart.is_multiplayer_authority() or kart.get_meta("bot_medaille") != medaille:
			continue
		var modele: Resource = _traces_preparees.get(medaille)
		var trace: Resource
		if modele and modele.cc == cylindree and modele.circuit == circuit \
				and is_equal_approx(float(Engine.physics_ticks_per_second), 60.0 * Engine.time_scale):
			trace = modele.duplicate()
		else:
			trace = Trajectoire.charger(circuit, cylindree, medaille)
		if trace and trace.tours == tours and trace.empreinte_piste == empreinte:
			kart.trajectoire = trace

func inscrire(id: int) -> void:
	var point: Marker3D = piste.grille[partie.places[id]]
	var d: float = piste.distance_depart(partie.places[id]) if piste.gravite_piste else abscisse(point.global_position)
	var kart: Kart = partie.get_node("Karts/"+str(id))
	var medaille: String = kart.get_meta("bot_medaille", "or" if kart.fantome else "")
	pilotes[id] = {"id":id, "bot_or":medaille == "or", "bot_medaille":medaille, "pseudo":kart.get_node("Pseudo").text,
		"tour":1, "porte":0, "distance":-1.0-float(partie.places[id]), "temps":0,
		"meilleur":0, "debut_tour":0, "inverse":false, "precedent":point.global_position,
		"passages":[], "recul":0.0, "abscisse":d, "gel":0, "abandon":false}
	if speedrun and id > 0 and partie.revue.is_empty() and partie.serveur:
		# Le serveur simule le kart : sa trace sert à revoir le record depuis le classement.
		pilotes[id].trace = TraceCourse.new()
		if not kart.replace.is_connected(_noter_replacement):
			kart.replace.connect(_noter_replacement.bind(id))
	if speedrun and id > 0:
		_classement(pilotes[id], false)
	partie.get_node("Combat").teleporter.rpc(id, point.global_transform)
	publier()

func abscisse(pos: Vector3) -> float:
	if bifurcation:
		pos = bifurcation.projeter(pos)
	return piste.curve.get_closest_offset(piste.to_local(pos))

func abscisse_kart(kart: Kart) -> float:
	var e: Dictionary = pilotes.get(int(str(kart.name)), {})
	if piste.gravite_piste and not e.is_empty():
		return e.abscisse
	return abscisse(kart.global_position)

## Un kart tombé du ruban est replacé dès qu'il passe 1,5 m sous la chaussée
## ou 2 m au-delà du bord : la chute dure environ 0,35 s.
func hors_piste_magnetique(pos: Vector3, d: float) -> bool:
	var repere: Transform3D = piste.global_transform * piste.repere(d)
	var ecart := repere.affine_inverse() * pos
	# L'écart longitudinal détecte aussi un kart au-delà de la portion projetée.
	return ecart.y < -1.5 or ecart.y > piste.largeur or Vector2(ecart.x, ecart.z).length() > piste.largeur * 0.5 + 2.0

func depart(id: int) -> void:
	prets.erase(id)
	if partie.est_fantome(id):
		pilotes.erase(id)
		for medaille: String in defis_medailles.keys():
			if defis_medailles[medaille] == id:
				defis_medailles.erase(medaille)
		return
	if pilotes.has(id) and not pilotes[id].temps:
		pilotes[id].abandon = true

func ciblable(id: int) -> bool:
	return not partie.est_fantome(id) and actif(id)

func actif(id: int) -> bool:
	return partie.phase == "en_cours" and pilotes.has(id) and not pilotes[id].abandon and pilotes[id].temps == 0 and pilotes[id].gel <= Time.get_ticks_msec()

func devant(id: int, autre: int) -> bool:
	for ligne: Dictionary in lignes:
		if ligne.id == id:
			return false
		if ligne.id == autre:
			return ciblable(autre)
	return false

func avancer() -> void:
	var maintenant := Time.get_ticks_msec()
	if partie.phase == "balade":
		if nombre_humains() == 0:
			if partie.fantomes and partie.effectif() == 0:
				return
			# Des bots seuls n'ont personne à attendre.
			mettre_en_grille()
			return
		var chargement_fini: bool = partie.chargements_speedrun.is_empty()
		if chargement_fini and depart_solo():
			mettre_en_grille()
			return
		var prets_ok := chargement_fini and tous_prets()
		if prets_ok != (lancement > 0):
			# Tous prêts : le décompte part. Un joueur annule ou arrive : il s'arrête.
			lancement = maintenant + balade_s * 1000 if prets_ok else 0
			diffuser_prets()
		elif nombre_humains() != humains_publies:
			diffuser_prets()
		if lancement and maintenant >= lancement:
			mettre_en_grille()
		elif piste.gravite_piste:
			ramener_egares()
		return
	if partie.phase == "depart" and maintenant >= partie.fin_ms:
		debut = maintenant
		publier_a = 0
		pas = 0
		lecture = TraceCourse.depuis(partie.revue_trace.trace) if partie.revue_trace.get("trace") is PackedByteArray else null
		partie._changer_phase("en_cours", 0)
	if partie.phase != "en_cours":
		return
	var etape := pas
	pas += 1
	if lecture:
		_rejouer(etape)
	var restants := 0
	var tour_en_tete := 1
	for id: int in pilotes:
		var e: Dictionary = pilotes[id]
		if e.has("trace") and not e.abandon and not e.get("trace_close", false):
			_enregistrer(e, etape)
		if e.temps or e.abandon:
			continue
		var kart: Kart = partie.get_node("Karts/"+str(id))
		if actif(id):
			if kart.trajectoire_active():
				_lire_trajectoire(kart, etape)
			mesurer(e, kart.global_position, maintenant)
		# Le quatrième fantôme conserve le rythme du pont des courses existantes.
		if e.get("bot_medaille", "") != "diamant":
			tour_en_tete = maxi(tour_en_tete, e.tour)
		if not e.temps and (not partie.est_fantome(id) or nombre_humains() == 0) and (not speedrun or id > 0 or nombre_humains() == 0):
			restants += 1
	if not defis_medailles.is_empty() and partie.serveur and multiplayer.is_server():
		valider_victoires()
	if variante and variante.avancer(tour_en_tete, self):
		publier_a = 0
	# En revue, le spectateur reste jusqu'à ce qu'il quitte : pas de tableau final.
	if (restants == 0 or (limite and maintenant >= limite)) and partie.revue.is_empty():
		publier()
		partie.get_node("Pouvoirs").vider()
		partie.get_node("Combat").vider_roquettes()
		partie._changer_phase("scores", partie.DUREE_SCORES)
		if partie.journal:
			print("Résultats course ", JSON.stringify(lignes))
	elif maintenant >= publier_a:
		publier_a = maintenant + 100
		publier()

## Le pas 0 est celui du feu vert, avant le premier mouvement. On utilise
## le même compteur que les records, sans horloge locale ni remise à zéro
## par tour. Seule mesurer() décide des passages et de l'arrivée.
func _lire_trajectoire(kart: Kart, etape: int) -> void:
	var trace := kart.trajectoire
	if etape == 0 and (not kart.global_transform.is_equal_approx(piste.grille[0].global_transform)
			or not kart.velocity.is_zero_approx() or trace.tours != tours):
		kart.trajectoire = null
	elif etape >= trace.nombre_pas():
		# Fin de trace sans arrivée validée : rendre la main au pilote.
		kart.trajectoire = null
	else:
		trace.appliquer(kart, etape)

## Après toutes les mesures du tick, pour refuser aussi les ex æquo.
## Une relève du bot en cours de manche ne constitue pas un défi complet.
func valider_victoires() -> void:
	for e: Dictionary in pilotes.values():
		if e.id <= 0 or e.abandon or not e.temps or e.has("victoires_medailles"):
			continue
		var victoires: Array[String] = []
		for medaille: String in defis_medailles:
			var id: int = defis_medailles[medaille]
			var rival: Dictionary = pilotes.get(id, {})
			if not rival.is_empty() and not rival.abandon and partie.ids_bots_medailles.get(medaille) == id:
				if not rival.temps or e.temps < rival.temps:
					victoires.append(medaille)
		e.victoires_medailles = victoires
		if not victoires.is_empty():
			_enregistrer_victoires(e, victoires)

func _enregistrer_victoires(e: Dictionary, victoires: Array[String]) -> void:
	var identite: Dictionary = partie.identites.get(e.id, {})
	var resultat := {"invite":true}
	if partie.sessions_invalides.has(e.id):
		resultat = {"session_invalide":true, "erreur":true}
	elif not identite.is_empty():
		resultat = await Annuaire.demander(self, "/interne/speedrun", {"victoires":victoires,
			"piste":chemin.get_file().get_basename(), "cylindree":cylindree, "preuve":identite.preuve})
	if not partie.places.has(e.id) or not is_same(pilotes.get(e.id), e):
		return
	if resultat.get("session_invalide", false):
		partie.identites.erase(e.id)
		partie.sessions_invalides[e.id] = true
	var message := {"invite":resultat.get("invite", false), "enregistree":not resultat.has("erreur") and not resultat.get("invite", false),
		"session_invalide":resultat.get("session_invalide", false), "erreur":resultat.has("erreur"),
		"victoires":victoires}
	var deblocages = resultat.get("nouveaux_deblocages")
	if message.enregistree and deblocages is Array:
		message.nouveaux_deblocages = victoires.filter(func(m): return m in deblocages)
		message.total = int(resultat.get("total", CIRCUITS_DEFI.size()))
	if e.id == multiplayer.get_unique_id():
		recevoir_recompense(message)
	else:
		recevoir_recompense.rpc_id(e.id, message)

@rpc("authority", "reliable")
func recevoir_recompense(resultat: Dictionary) -> void:
	recompense = resultat
	if resultat.get("session_invalide", false):
		partie.sauvegardes_autorisees = false
	if partie.hud:
		partie.hud.tableau_final_affiche = false

func mesurer(e: Dictionary, pos: Vector3, maintenant: int) -> void:
	# Deux couloirs symétriques partagent les mêmes portes et le même chrono.
	if bifurcation:
		e.droite = bifurcation.projeter(pos) != pos
		pos = bifurcation.projeter(pos)
	var longueur: float = piste.curve.get_baked_length()
	var d: float
	var rayon := 0.0
	if piste.gravite_piste:
		var precedent: Vector3 = e.precedent
		rayon = minf(2.0 + 2.0 * precedent.distance_to(pos), minf(12.0, longueur / 4.0))
		d = piste.abscisse_locale(piste.to_local(pos), e.abscisse, rayon)
		if hors_piste_magnetique(pos, d):
			chuter(e)
			return
	elif variante:
		d = variante.abscisse(piste.to_local(pos), e)
		if pos.y < piste.global_position.y - 4.0:
			chuter(e)
			return
	else:
		d = abscisse(pos)
		var centre: Vector3 = piste.to_global(piste.curve.sample_baked(d))
		if pos.y < centre.y - 5 or Vector2(pos.x-centre.x,pos.z-centre.z).length() > piste.largeur + piste.marge_replacement:
			chuter(e)
			return
	var variation := wrapf(d - float(e.abscisse), -longueur/2, longueur/2)
	var ancienne: float = e.abscisse
	e.recul = clampf(float(e.recul) - variation, 0, 5)
	e.inverse = e.recul > 2.5
	e.abscisse = d
	var suivant: int = (int(e.porte)+1) % piste.portes.size()
	var porte: Marker3D = piste.portes[suivant]
	var avant := porte.to_local(e.precedent)
	var apres := porte.to_local(pos)
	e.precedent = pos
	var sur_la_branche := true
	if piste.gravite_piste:
		var ecart_porte := wrapf(d - piste.distances[suivant], -longueur / 2.0, longueur / 2.0)
		sur_la_branche = variation > 0.0 and absf(ecart_porte) <= rayon
	var dans_porte := false
	if sur_la_branche and avant.z >= 0 and apres.z < 0:
		var passage := avant.lerp(apres, avant.z/(avant.z-apres.z))
		dans_porte = variante.dans_porte(suivant, passage) if variante else absf(passage.x) <= piste.largeur / 2 and absf(passage.y) <= 3
	# Une corde ou un saut frôle la porte : l'abscisse la dépasse alors sans
	# à-coup. Un raccourci par l'intérieur la fait sauter et reste refusé.
	var vers_porte := wrapf(piste.distances[suivant] - ancienne, -longueur / 2.0, longueur / 2.0)
	var glisse := variation > 0.0 and variation < 8.0 and vers_porte > 0.0 and vers_porte <= variation
	if glisse and variante:
		var axe: Vector3 = piste.to_global(piste.curve.sample_baked(d))
		glisse = Vector2(pos.x - axe.x, pos.z - axe.z).length() <= piste.largeur
	if dans_porte or glisse:
		e.porte = suivant
		var retour := _retour(e)
		partie.get_node("Karts/"+str(e.id))._point_retour = retour
		if suivant == 0:
			var chrono := maintenant - debut
			var tour := chrono - int(e.debut_tour)
			e.meilleur = mini(e.meilleur, tour) if e.meilleur else tour
			e.debut_tour = chrono
			if speedrun:
				e.passages.append(chrono)
			if e.tour == tours:
				e.temps = maxi(1, chrono)
				if e.has("trace"):
					_clore_trace(e)
				if speedrun and e.id > 0 and not e.abandon:
					_classement(e, true)
				if partie.journal:
					print("Arrivée chronométrée ",e.pseudo," ",e.temps," ms")
				if not limite and not partie.est_fantome(e.id) and partie.revue.is_empty():
					limite = maintenant + delai*1000
			else:
				e.tour += 1
	var borne: float = piste.distances[e.porte]
	var fin: float = longueur if e.porte == piste.portes.size()-1 else piste.distances[e.porte+1]
	e.distance = d-longueur if e.porte == 0 and d > piste.distances[-1] else clampf(d, borne, fin)

func nombre_humains() -> int:
	var n := 0
	for id: int in partie.places:
		if id > 0:
			n += 1
	return n

func tous_prets() -> bool:
	for id: int in partie.places:
		if id > 0 and id not in prets:
			return false
	return nombre_humains() > 0

## Pendant la balade, la touche Objet (inutile, faute d'objets) dit « prêt ».
func _process(_delta: float) -> void:
	if rattrapage and (not partie.serveur or partie.solo):
		rattrapage.animer()
	if partie.phase != "balade" or partie.commandes_locales_suspendues or not Input.is_action_just_pressed("p1_objet"):
		return
	if not partie.has_node("Karts/"+str(multiplayer.get_unique_id())):
		return
	if multiplayer.is_server():
		basculer_pret()
	else:
		basculer_pret.rpc_id(1)

@rpc("any_peer","reliable")
func basculer_pret() -> void:
	if not multiplayer.is_server() or partie.phase != "balade":
		return
	var id := multiplayer.get_remote_sender_id()
	if id == 0:
		id = multiplayer.get_unique_id()
	if id < 0 or not partie.places.has(id):
		return
	if id in prets:
		prets.erase(id)
	else:
		prets.append(id)
	diffuser_prets()

func diffuser_prets() -> void:
	humains_publies = nombre_humains()
	var restant := maxi(1, lancement - Time.get_ticks_msec()) if lancement else 0
	for id: int in partie.places:
		if id > 0 and id != multiplayer.get_unique_id():
			recevoir_prets.rpc_id(id, prets, humains_publies, restant)
	humains = humains_publies

## restant : millisecondes avant la mise en grille, 0 sans décompte.
@rpc("authority","reliable")
func recevoir_prets(liste: Array, total: int, restant: int) -> void:
	prets = liste.duplicate()
	humains = total
	lancement = Time.get_ticks_msec() + restant if restant else 0

## Sur une piste à gravité, le kart ne détecte pas sa chute : pendant la
## balade, un kart loin de tout le tracé retourne à sa place de grille.
func ramener_egares() -> void:
	for id: int in partie.places:
		var kart: Kart = partie.get_node_or_null("Karts/"+str(id))
		if not kart or not kart.visible:
			continue
		var local: Vector3 = piste.to_local(kart.global_position)
		var proche: Vector3 = piste.curve.get_closest_point(local)
		if local.distance_to(proche) > piste.largeur * 2.0:
			partie.get_node("Combat").teleporter.rpc(id, piste.grille[partie.places[id]].global_transform)

func _retour(e: Dictionary) -> Transform3D:
	var pose: Transform3D = piste.portes[e.porte].global_transform.translated_local(Vector3(0,0.2,-1))
	return bifurcation.retour(pose,e.get("droite",false)) if bifurcation else pose

func replacer(e: Dictionary) -> void:
	var retour := _retour(e)
	e.precedent = bifurcation.projeter(retour.origin) if bifurcation else retour.origin
	e.abscisse = piste.abscisse_locale(piste.to_local(retour.origin), piste.distances[e.porte], 2.0) if piste.gravite_piste else abscisse(retour.origin)
	e.recul = 0.0
	e.inverse = false
	partie.get_node("Combat").teleporter.rpc(e.id, retour)

## Serveur. Chute hors du ruban ou dans une zone de chute : −10 d'aura, puis replacement.
## Le replacement manuel et l'évacuation du pont ne coûtent rien.
func chuter(e: Dictionary) -> void:
	var kart: Kart = partie.get_node_or_null("Karts/"+str(e.id))
	if kart:
		kart.aura.chuter()
	replacer(e)

## Serveur. Un adversaire qui touche ce kart lui prend jusqu'à 10 points d'aura.
## Les coups du décor et les fantômes ne volent rien.
func voler_aura(tireur: int, victime: int) -> void:
	if tireur == victime or not actif(tireur) or not ciblable(victime):
		return
	var voleur: Kart = partie.get_node_or_null("Karts/"+str(tireur))
	var cible: Kart = partie.get_node_or_null("Karts/"+str(victime))
	if voleur and cible:
		voleur.aura.recevoir(cible.aura.ceder(), victime)

func turbo_pour(kart: Kart) -> void:
	# À contresens ou en marche arrière, la plaque laisse le kart à sa vitesse normale.
	if kart and kart.vitesse_avant >= 0.0 and dans_le_sens(kart):
		kart.turbo(1.0 / sqrt(facteur))

func dans_le_sens(kart: Kart) -> bool:
	if variante:
		return variante.sens(piste.to_local(kart.global_position)).dot(piste.global_basis.inverse() * -kart.global_basis.z) > 0.0
	var sens: Vector3 = piste.global_basis * -piste.repere(abscisse_kart(kart)).basis.z
	return sens.dot(-kart.global_basis.z) > 0.0

func publier() -> void:
	var liste := pilotes.values()
	liste.sort_custom(func(a,b):
		if a.temps or b.temps:
			if a.temps != b.temps:
				return a.temps > 0 and (b.temps == 0 or a.temps < b.temps)
		if a.abandon != b.abandon:
			return not a.abandon
		for cle in ["tour","porte","distance"]:
			if a[cle] != b[cle]:
				return a[cle] > b[cle]
		# Les IDs négatifs historiques plaçaient Bronze devant Argent puis Or
		# à égalité sur la grille. Départage visuel uniquement, sans toucher aux temps.
		var priorites := ["diamant", "or", "argent", "bronze"]
		if partie.est_fantome(a.id) and partie.est_fantome(b.id):
			return priorites.find(a.bot_medaille) < priorites.find(b.bot_medaille)
		return a.id < b.id)
	var affichage := []
	for i in liste.size():
		var e: Dictionary = liste[i]
		var ligne := {}
		for cle in ["id","pseudo","tour","porte","temps","meilleur","debut_tour","inverse","gel"]:
			ligne[cle] = e[cle]
		ligne.gel = maxi(0,e.gel-Time.get_ticks_msec())
		ligne.bot_or = e.get("bot_or", false)
		ligne.bot_medaille = e.get("bot_medaille", "or" if ligne.bot_or else "")
		ligne.points = bareme[i] if e.temps and i < bareme.size() else 0
		affichage.append(ligne)
	var ecoule := maxi(0,Time.get_ticks_msec()-debut) if partie.phase == "en_cours" else 0
	var evolution: Array = variante.instantane() if variante else []
	etat(affichage,tours,ecoule,evolution)
	for id: int in partie.places:
		if id > 0 and id != multiplayer.get_unique_id():
			etat.rpc_id(id,affichage,tours,ecoule,evolution)

@rpc("authority","reliable")
func etat(liste: Array, total: int, temps: int, evolution: Array = []) -> void:
	if variante and not evolution.is_empty():
		variante.appliquer(evolution)
	lignes = liste
	tours = total
	chrono = temps
	reception = Time.get_ticks_msec()
	var actifs := {}
	var mon_kart: Kart = partie.get_node_or_null("Karts/"+str(multiplayer.get_unique_id()))
	var spectateur := true
	var cible: Kart
	for ligne: Dictionary in lignes:
		var kart: Kart = partie.get_node_or_null("Karts/"+str(ligne.id))
		if not kart:
			continue
		if not ligne.temps:
			actifs[ligne.id] = true
			if not cible:
				cible = kart
		if multiplayer.is_server():
			kart.course_bloquee = partie.phase != "en_cours" or ligne.temps > 0 or ligne.gel > 0
		if kart == mon_kart:
			spectateur = ligne.temps > 0
			kart.course_bloquee = partie.phase != "en_cours" or spectateur or ligne.gel > 0
	var balade: bool = partie.phase == "balade"
	for kart: Kart in partie.get_node("Karts").get_children():
		var id := int(str(kart.name))
		var present: bool = (balade or actifs.has(id)) and not partie.get_node("Venerarbre").est_actif(id)
		kart.collision_layer = (Kart.CALQUE_FANTOME if kart.fantome else 2) if present else 0
	# En revue, le spectateur choisit lui-même le bot suivi.
	if mon_kart and partie.revue.is_empty():
		var camera := mon_kart.get_viewport().get_camera_3d() as KartCamera
		if camera:
			camera.cible = cible if spectateur and cible else mon_kart

# Appelé exclusivement par la simulation serveur. Les clients ne reçoivent
# que leurs passages de référence puis le résultat de leur propre arrivée.
func _classement(e: Dictionary, arrivee: bool) -> void:
	if not partie.serveur or not multiplayer.is_server() or e.id <= 0 or e.abandon or not partie.revue.is_empty():
		return
	var piste_id := chemin.get_file().get_basename()
	var resultat: Dictionary
	var identite: Dictionary = partie.identites.get(e.id, {})
	if partie.sessions_invalides.has(e.id):
		resultat = {"session_invalide":true, "personnel":null}
	elif identite.is_empty():
		resultat = {"invite":true, "personnel":null}
	elif arrivee:
		var course := {"piste":piste_id, "cylindree":cylindree, "preuve":identite.preuve,
			"pilote":partie.get_node("Pouvoirs").pilotes[e.id], "passages":e.passages}
		var trace := _trace_finale(e)
		if not trace.is_empty():
			course.trace = trace
			var kart: Kart = partie.get_node("Karts/" + str(e.id))
			course.livree = str(kart.get_meta("livree", "standard"))
			course.couleur = kart.couleur.to_html(false)
		resultat = await Annuaire.demander(self, "/interne/speedrun", course)
	else:
		resultat = await Annuaire.demander(self, "/interne/reference", {
			"piste":piste_id, "cylindree":cylindree, "preuve":identite.preuve})
	if not partie.places.has(e.id):
		return
	if arrivee and resultat.get("record") == true and is_same(partie.identites.get(e.id), identite):
		if e.id == multiplayer.get_unique_id():
			actualiser_record_personnel()
		else:
			actualiser_record_personnel.rpc_id(e.id)
	if not is_same(pilotes.get(e.id), e):
		return
	if resultat.get("session_invalide", false):
		partie.identites.erase(e.id)
		partie.sessions_invalides[e.id] = true
	# La preuve ne doit jamais pouvoir entrer dans un RPC, même sur réponse malformée.
	var public := {}
	for cle in ["invite", "erreur", "session_invalide", "record", "rang", "top", "personnel"]:
		if resultat.has(cle):
			public[cle] = resultat[cle]
	resultat = public
	if arrivee:
		resultat["temps"] = e.temps
		resultat["meilleur"] = e.meilleur
	if e.id == multiplayer.get_unique_id():
		recevoir_classement(resultat, arrivee)
	else:
		recevoir_classement.rpc_id(e.id, resultat, arrivee)

## Serveur. Un échantillon à chaque étape multiple de PAS, avant la mesure.
func _enregistrer(e: Dictionary, etape: int) -> void:
	var kart: Kart = partie.get_node_or_null("Karts/" + str(e.id))
	if not kart:
		return
	e.trace.noter(kart)
	if etape % TraceCourse.PAS == 0:
		e.trace.ajouter(kart)

## Serveur, à l'arrivée. Le dernier échantillon doit être après la ligne pour
## que la revue la franchisse : sinon, ajouter la pose actuelle, déjà au-delà.
## Le kart s'arrête ensuite, bloqué par la fin de sa course.
func _clore_trace(e: Dictionary) -> void:
	var kart: Kart = partie.get_node_or_null("Karts/" + str(e.id))
	if kart and (e.trace.nombre() - 1) * TraceCourse.PAS < pas - 1:
		e.trace.ajouter(kart)
	e.trace_close = true

func _noter_replacement(id: int) -> void:
	var e: Dictionary = pilotes.get(id, {})
	if e.has("trace"):
		e.trace.replace = true

## Trace en base64, vide si elle manque ou dépasse dix minutes.
func _trace_finale(e: Dictionary) -> String:
	var trace: RefCounted = e.get("trace")
	if not trace or not e.get("trace_close", false) or trace.trop_longue or trace.nombre() == 0:
		return ""
	return Marshalls.raw_to_base64(trace.octets)

## Revue d'un record : le kart local suit la trace, puis la course le mesure
## comme les autres. Ses passages sont donc ceux de la course d'origine.
func _rejouer(etape: int) -> void:
	var id := multiplayer.get_unique_id()
	var kart: Kart = partie.get_node_or_null("Karts/" + str(id))
	if not kart or not pilotes.has(id):
		return
	var hz: int = ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60)
	if lecture.appliquer(kart, etape, hz) and actif(id):
		# Même suivi qu'au replacement d'origine, puis la pose enregistrée.
		replacer(pilotes[id])
		lecture.appliquer(kart, etape, hz)

@rpc("authority", "reliable")
func actualiser_record_personnel() -> void:
	if record_personnel:
		record_personnel.actualiser_compte()

@rpc("authority", "reliable")
func recevoir_classement(resultat: Dictionary, arrivee: bool) -> void:
	if resultat.get("session_invalide", false):
		partie.sauvegardes_autorisees = false
	if arrivee:
		bilan = resultat
		if partie.hud:
			partie.hud.tableau_final_affiche = false
	else:
		reference = resultat.personnel.passages if resultat.get("personnel") else []
