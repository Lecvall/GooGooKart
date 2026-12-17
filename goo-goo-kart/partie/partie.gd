extends Node3D

signal refus(message: String)
signal quitter
## Revue : relancer la même course des bots depuis le début.
signal revoir
signal preparation_rendu(libelle: String, progression: int)

const Cylindree := preload("res://modes/course/cylindree.gd")
const Fantomes := preload("res://partie/fantomes.gd")
const JOUEURS_MIN := 2
const DUREE_PARTIE := 180
const DUREE_SCORES := 10
const HUD := preload("res://ui/hud.tscn")
const KART := preload("res://karts/kart_reseau.tscn")
const PILOTES := preload("res://karts/pilotes.gd")
const ARENES := preload("res://arenes/catalogue.gd")
const CARTES := preload("res://core/cartes_web.gd")
const LIVREES_JOUEUR := preload("res://karts/livrees/selection.gd")
const LIVREE_COMPTE := preload("res://karts/livrees/joueur.gd")
const MUSIQUE_COURSE := "res://ui/musique/course.ogg"
const MUSIQUE_KONAMI := "res://ui/musique/konami.ogg"
const COULEURS := [Color.CRIMSON, Color.DODGER_BLUE, Color.GOLD, Color.LIME_GREEN,
	Color.DARK_ORANGE, Color.MEDIUM_PURPLE, Color.HOT_PINK, Color.TURQUOISE]
var course
var arenes_disponibles := {}
var carte_prechauffee: Node3D
# Garder les portraits et icônes en cache après la destruction de la vue temporaire.
var _textures_hud: Array[Texture2D] = []
var arene_id := ""  # La scène technique initiale ne fait pas partie du catalogue.
var serveur := false
var solo := false
var pilote_solo := 0
var livree_solo := "standard"
## Chemin choisi dans le menu, à charger avant l'inscription du joueur.
var piste_solo := ""
## Revue d'une course de référence (identifiant de piste) : partie solo Speedrun
## 1000 cc où le kart local reste caché et immobile.
var revue := ""
## Bot suivi par la caméra de la revue, gardé quand on la revoit.
var revue_medaille := "or"
## Revue d'un record humain : pseudo, pilote, cylindree, temps, meilleur,
## passages et trace (PackedByteArray) reçus de l'annuaire. Vide pour les bots.
var revue_trace := {}
## Revue figée par la marche arrière (voir ui/hud/revue.gd).
var revue_figee := false
var suspendue := false
var debut_pause := 0
var commandes_locales_suspendues := false
var scenario := ""
var places := {}
var inscriptions_en_attente := {}
## Karts Speedrun créés, dont le client prépare encore sa première vue.
var chargements_speedrun := {}
## Serveur uniquement : jamais inclus dans les données de kart, pilotes ou RPC.
var identites := {}
var sessions_invalides := {}
var sauvegardes_autorisees := false
var nombre_bots := 0
var bot_or := false
var id_bot_or := 0
var bot_medaille := ""
var id_bot_medaille := 0
var fantomes := false
var ids_bots_medailles := {}
var prochain_bot := -1
var phase := "attente"
var fin_ms := 0
var prochaine_sync_ms := 0
var phase_publiee := false
var resultat := {}
var joueurs_min := _option_entier("--joueurs-min", JOUEURS_MIN, COULEURS.size())
var maximum := _option_entier("--joueurs-max", 8, 8)
var attendre_humain := "--attendre-humain" in OS.get_cmdline_user_args()
var pilotes_uniques := "--pilotes-uniques" in OS.get_cmdline_user_args()
var duree := _option_entier("--duree", DUREE_PARTIE, 86400)
var musique: AudioStreamPlayer
## Konami code fait pendant cette partie : sa musique remplace celle de l'arène jusqu'à la sortie.
var musique_konami := false
var hud: CanvasLayer
var journal := "--journal" in OS.get_cmdline_user_args()
var delai := 0.0

func _option_entier(nom: String, defaut: int, maximum: int, minimum := 1) -> int:
	var args := OS.get_cmdline_user_args()
	var indice := args.find(nom)
	if indice >= 0 and indice + 1 < args.size() and args[indice + 1].is_valid_int():
		return clampi(int(args[indice + 1]), minimum, maximum)
	return defaut

func _publier_statut(chemin: String) -> void:
	var fichier := FileAccess.open(chemin + ".tmp", FileAccess.WRITE)
	if fichier == null:
		push_warning("Statut inaccessible : " + chemin)
		return
	var nom := OS.get_environment("GOOGOO_NOM") if OS.has_environment("GOOGOO_NOM") else "GooGooKart officiel"
	var etat := str({"en_cours":"course", "scores":"résultats", "depart":"départ", "balade":"balade"}.get(phase, phase)) if course else phase
	var bots_presents := _bots().size()
	var lieu: String = course.piste.get_meta("nom", "") if course else ARENES.nom(arene_id)
	var statut := {"nom":nom, "mode":"Course" if course else "Bataille",
		"arene":lieu, "arenes_disponibles":arenes_disponibles,
		"joueurs":effectif() - bots_presents, "bots":bots_presents, "pilotes_pris":_pilotes_pris(), "max":maximum, "etat":etat,
		"version":1, "build":Reseau.AUTH.identifiant(), "horodatage":int(Time.get_unix_time_from_system())}
	if course:
		statut.cylindree = course.cylindree
	statut.bot_medaille = bot_medaille
	statut.bot_or = bot_or
	statut.fantomes = fantomes
	fichier.store_string(JSON.stringify(statut))
	fichier.close()
	if DirAccess.rename_absolute(chemin + ".tmp", chemin) != OK:
		push_warning("Échec du remplacement de " + chemin)

## Remplace la scène technique par une arène du catalogue (serveur au lancement,
## puis chaque client à son inscription).
@rpc("authority","reliable")
func charger_arene(id: String) -> void:
	if course or id == arene_id:
		return
	var chemin := ARENES.scene(id)
	if chemin.is_empty() or not ResourceLoader.exists(chemin, "PackedScene"):
		push_error("Arène indisponible : " + id)
		if serveur:
			get_tree().quit(1)
		else:
			refus.emit("Arène indisponible")
		return
	var ancienne := get_node("Arene")
	var position_noeud := ancienne.get_index()
	ancienne.free()
	var nouvelle := (load(chemin) as PackedScene).instantiate()
	nouvelle.name = "Arene"
	add_child(nouvelle)
	move_child(nouvelle, position_noeud)
	arene_id = id
	$Cubes.charger_points()

## Variante de charger_arene avant l'entrée dans l'arbre, pour un client qui connaît
## l'arène du salon : rien n'est dessiné ni préchauffé dans la scène technique remplacée.
func choisir_arene_initiale(id: String) -> void:
	var chemin := ARENES.scene(id)
	if is_inside_tree() or id == arene_id or chemin.is_empty() or not ResourceLoader.exists(chemin, "PackedScene"):
		return
	var ancienne := get_node("Arene")
	var position_noeud := ancienne.get_index()
	ancienne.free()
	var nouvelle := (load(chemin) as PackedScene).instantiate()
	nouvelle.name = "Arene"
	add_child(nouvelle)
	move_child(nouvelle, position_noeud)
	arene_id = id

@rpc("authority","reliable")
func charger_course(chemin: String, cc := Cylindree.DEFAUT, speedrun := false, rattrapage := true) -> void:
	if course:
		return
	course = preload("res://modes/course/course.gd").new()
	course.name = "Course"
	course.speedrun = speedrun
	course.objets = rattrapage and not speedrun
	course.cylindree = Cylindree.normaliser(cc)
	course.facteur = Cylindree.FACTEURS[course.cylindree]
	if journal:
		print("Course %dcc" % course.cylindree)
	add_child(course)
	if not course.configurer(self, chemin):
		push_error("Piste invalide : " + chemin)
		set_physics_process(false)
		if serveur:
			get_tree().quit(1)
		else:
			refus.emit("Piste indisponible")
		return
	# Le spawner peut avoir répliqué les karts déjà présents avant l'inscription.
	for kart: Kart in $Karts.get_children():
		_raccorder_kart_course(kart)
	$Cubes.charger_points()

func _raccorder_kart_course(kart: Kart) -> void:
	kart.en_course = course != null
	if course:
		kart.stats = Cylindree.reglages(course.cylindree)
	kart.course_bloquee = kart.en_course and phase != "balade"
	kart.terrain_course = course.variante if course else null
	if "piste_gravite" in kart:
		kart.set("piste_gravite", course.piste if course and course.piste.gravite_piste else null)

func _ready() -> void:
	add_to_group("partie")
	var admin := preload("res://partie/admin.gd").new()
	admin.name = "Admin"
	add_child(admin)
	var args := OS.get_cmdline_user_args()
	if args.find("--banc-jeu") >= 0 and args.find("--banc-jeu") + 1 < args.size():
		seed(511)
		add_child(load("res://core/banc_jeu.gd").new())
	if "--banc-reseau" in args:
		seed(511)
		add_child(load("res://core/banc_reseau.gd").new())
	var mode := args.find("--mode")
	if serveur and solo and not revue.is_empty():
		charger_course("res://modes/course/%s/%s.tscn" % [revue, revue], int(revue_trace.get("cylindree", 1000)), true, false)
		if course:
			course.balade_s = 0
	elif serveur and solo and not piste_solo.is_empty():
		charger_course(piste_solo)
	elif serveur and mode >= 0 and mode + 1 < args.size() and args[mode + 1] == "course":
		var piste := args.find("--piste")
		charger_course(args[piste+1] if piste >= 0 and piste+1 < args.size() else preload("res://modes/course/course.gd").PISTE_TEST,
			_option_entier("--cylindree", Cylindree.DEFAUT, 2147483647), "--speedrun" in args, "--sans-rattrapage" not in args)
	var arene := args.find("--arene")
	if serveur and not course:
		if arene >= 0 and arene + 1 < args.size():
			charger_arene(args[arene + 1])
		elif arene_id.is_empty():
			charger_arene(ARENES.DEFAUT)
	var option := args.find("--scenario-bonus")
	if option >= 0 and option + 1 < args.size():
		scenario = args[option + 1]
		var essai := preload("res://partie/scenario_bonus.gd").new()
		essai.scenario = scenario
		var capture := args.find("--captures")
		if capture >= 0 and capture + 1 < args.size():
			essai.capture = args[capture + 1]
		add_child(essai)
	var indice := args.find("--statut")
	if serveur and indice >= 0 and indice + 1 < args.size():
		for id in ARENES.ARENES:
			if ARENES.disponible(id):
				arenes_disponibles[id] = ARENES.nom(id)
		var horloge := Timer.new()
		add_child(horloge)
		horloge.timeout.connect(_publier_statut.bind(args[indice + 1]))
		horloge.start(2.0)
		_publier_statut.call_deferred(args[indice + 1])
	if DisplayServer.get_name() != "headless":
		var qualite := preload("res://core/qualite_adaptative.gd").new()
		qualite.name = "Qualite"
		add_child(qualite)
		add_child(preload("res://core/filtre_ecran.gd").new())
	$Apparitions.spawn_function = _creer_kart
	multiplayer.peer_disconnected.connect(_depart)
	$Karts.child_entered_tree.connect(_apparition)
	$Karts.child_exiting_tree.connect(_disparition)
	set_process(journal)
	$Combat.elimination.connect(_annoncer_elimination)
	if serveur and course != null:
		fantomes = course.speedrun or "--fantomes" in args or "--bot-or" in args
		var option_medaille := args.find("--bot-medaille")
		if option_medaille >= 0:
			bot_medaille = args[option_medaille + 1] if option_medaille + 1 < args.size() and args[option_medaille + 1] in Fantomes.MEDAILLES else ""
		else:
			bot_medaille = "or" if "--bot-or" in args else ""
	bot_or = bot_medaille == "or"
	if fantomes:
		bot_or = true
		bot_medaille = "or"
		_remplir_fantomes()
	if solo:
		# Même case de départ que sur le serveur et lors de la recherche.
		if course:
			joueurs_min = 1
		_inscrire_kart(1, Reseau.pseudo, pilote_solo, livree_solo == "or", "", livree_solo)
	if serveur:
		var total := 0 if not revue.is_empty() else _option_entier("--bots", 7 if solo else 0, COULEURS.size(), 0)
		remplir_bots.call_deferred(total)

## Le serveur réseau continue pendant le menu. En solo, la pause suspend la
## physique et décale les échéances calculées avec l'horloge réelle du moteur.
func basculer_pause(ouvert: bool) -> void:
	if commandes_locales_suspendues == ouvert:
		return
	commandes_locales_suspendues = ouvert
	var local := multiplayer.get_unique_id()
	var joueur: Kart = $Pouvoirs.kart(local)
	if joueur and joueur.commandes is PlayerKartInput:
		joueur.commandes.suspendu = ouvert
	$Pouvoirs.frappe.suspendre_visee(ouvert)
	if ouvert:
		$Pouvoirs.appui_googoo_time = false
		$Combat.annuler_visee()
		$Combat.charges.erase(local)
		var controle: Node = $Venerarbre.controle
		if controle and is_instance_valid(controle.camera):
			controle.suspendre()
	if solo:
		_suspendre(ouvert or revue_figee)

## Revue : la marche arrière fige la course comme la pause, le temps de
## rembobiner. Fermer le menu par-dessus ne la relance donc pas.
func figer_revue(figee: bool) -> void:
	revue_figee = figee
	_suspendre(figee or commandes_locales_suspendues)

## Solo : suspend la physique et décale les échéances calculées avec
## l'horloge réelle du moteur.
func _suspendre(suspendu: bool) -> void:
	if suspendu == suspendue:
		return
	suspendue = suspendu
	if suspendu:
		debut_pause = Time.get_ticks_msec()
	elif debut_pause:
		var duree_pause := Time.get_ticks_msec() - debut_pause
		fin_ms += duree_pause
		for id: int in $Pouvoirs.recharge:
			if $Pouvoirs.recharge[id] > debut_pause:
				$Pouvoirs.recharge[id] += duree_pause
		for etat: Dictionary in $Combat.etats.values():
			if etat.protection > debut_pause:
				etat.protection += duree_pause
		for cube: StringName in $Cubes.retours:
			$Cubes.retours[cube] += duree_pause
		if course:
			course.debut += duree_pause
			if course.lancement:
				course.lancement += duree_pause
			course.reception += duree_pause
			if course.limite:
				course.limite += duree_pause
			for info: Dictionary in course.pilotes.values():
				if info.gel > debut_pause:
					info.gel += duree_pause
		debut_pause = 0
	get_tree().paused = suspendu

func _physics_process(delta: float) -> void:
	if course and course.rattrapage:
		course.rattrapage.avancer(delta)
	if not serveur:
		return
	_surveillance_apparitions()
	var maintenant := Time.get_ticks_msec()
	if course and fantomes and attendre_humain and course.nombre_humains() == 0 and phase != "attente":
		course.prets.clear()
		course.lancement = 0
		_changer_phase("attente", 0)
		return
	if course and phase in ["balade", "depart", "en_cours"]:
		course.avancer()
		return
	if phase == "attente" or (phase == "scores" and maintenant >= fin_ms):
		var createur_present: bool = course == null or (not attendre_humain and not fantomes) or course.nombre_humains() > 0
		var depart_solo: bool = course != null and course.depart_solo()
		if (effectif() >= joueurs_min or depart_solo) and createur_present and chargements_speedrun.is_empty():
			_commencer()
		elif phase != "attente" or not phase_publiee:
			_changer_phase("attente", 0)
	elif phase == "en_cours" and maintenant >= fin_ms:
		$Combat.manche += 1
		$Pouvoirs.vider()
		$Combat.vider_roquettes()
		_changer_phase("scores", DUREE_SCORES)
	elif phase != "attente" and maintenant >= prochaine_sync_ms:
		prochaine_sync_ms = maintenant + 1000
		recevoir_phase.rpc(phase, _temps_restant_ms())

## Point d'entrée commun au raccourci et au bouton de pause.
func recommencer_speedrun() -> void:
	if not course or not course.peut_recommencer():
		return
	if hud and hud.pause_menu.visible:
		hud.pause_menu.basculer(false)
	if multiplayer.is_server():
		course.demander_recommencer()
	else:
		course.demander_recommencer.rpc_id(1)

func _commencer(redemarrage := false) -> void:
	if redemarrage:
		$Pouvoirs.appui_googoo_time = false
	$Pouvoirs.vider()
	$Venerarbre.reinitialiser()
	$Combat.reinitialiser()
	for id: int in places:
		$Pouvoirs.preparer(id)
	$Cubes.reinitialiser()
	if course:
		course.commencer(redemarrage)
		return
	var points := get_tree().get_nodes_in_group("points_reapparition")
	for id: int in places:
		var couleur: int = places[id]
		var point: Marker3D = points[couleur]
		$Combat.teleporter.rpc(id, _transform_depart(point, couleur))
	if $Arene.has_method("reinitialiser_decor"):
		$Arene.reinitialiser_decor()
	_changer_phase("en_cours", duree)

func _changer_phase(nouvelle_phase: String, secondes: int) -> void:
	phase_publiee = true
	var maintenant := Time.get_ticks_msec()
	fin_ms = maintenant + secondes * 1000
	prochaine_sync_ms = maintenant + 1000
	var bilan := {}
	if nouvelle_phase == "scores" and course:
		bilan = {"titre":"Résultats de la course","lignes":course.lignes}
	elif nouvelle_phase == "scores":
		var lignes := classement()
		var gagnants := nombre_gagnants(lignes)
		for indice in lignes.size():
			lignes[indice].gagnant = indice < gagnants
		bilan = {"titre": titre_final(lignes, gagnants), "lignes": lignes}
	# Publier le même emplacement à tous les clients sans toucher aux résultats officiels.
	if nouvelle_phase == "scores" and randi_range(1, 100) == 1:
		bilan.position_humpty = randi_range(0, bilan.lignes.size())
	recevoir_phase.rpc(nouvelle_phase, _temps_restant_ms(), bilan)
	if journal:
		print("Partie %s joueurs=%d" % [phase, effectif()])
		if phase == "scores":
			print("Résultat : ", resultat.titre)

func _temps_restant_ms() -> int:
	return maxi(0, fin_ms - Time.get_ticks_msec())

@rpc("authority", "call_local", "reliable")
func recevoir_phase(nouvelle_phase: String, restant_ms: int, bilan := {}) -> void:
	var changement := phase != nouvelle_phase
	phase = nouvelle_phase
	if course and course.record_personnel and (changement or phase == "depart"):
		course.record_personnel.changer_phase(phase)
	if course and phase in ["balade", "depart"]:
		course.recompense = {}
	if course and course.speedrun and phase in ["balade", "depart"]:
		course.bilan = {}
		course.reference = []
		course.chrono = 0
		course.reception = Time.get_ticks_msec()
		resultat = {}
		if hud:
			hud.passages.clear()
			hud.dernier_instantane = []
			hud.classement_course = []
			hud.tableau_final_affiche = false
			hud.prochain_affichage = 0
			hud.get_node("%Tableau").hide()
	if phase == "scores":
		$Admin.reinitialiser()
	if changement or not bilan.is_empty():
		resultat = bilan
	if not serveur:
		fin_ms = Time.get_ticks_msec() + restant_ms
	if course and phase != "en_cours":
		for kart: Kart in $Karts.get_children():
			if kart.commandes:
				kart.course_bloquee = phase != "balade"
	if hud and changement and phase == "en_cours":
		hud.vider_fil()
	if journal and not multiplayer.is_server() and (changement or not phase_publiee):
		phase_publiee = true
		print("Partie reçue ", phase)

func _transform_depart(point: Marker3D, couleur: int) -> Transform3D:
	if not scenario.is_empty():
		return preload("res://partie/scenario_bonus.gd").depart(scenario, couleur)
	if "--face-a-face" in OS.get_cmdline_user_args() and couleur == 1:
		return Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.08, 0))
	return point.global_transform

func _annoncer_elimination(tireur: int, victime: int, verbe: String) -> void:
	var kart_tireur := $Karts.get_node_or_null(str(tireur))
	var kart_victime := $Karts.get_node_or_null(str(victime))
	if not kart_tireur or not kart_victime:
		return
	var nom: String = kart_tireur.get_node("Pseudo").text
	var texte := "%s s'est %s tout seul" % [nom, verbe] if tireur == victime else (
		"%s a %s %s" % [nom, verbe, kart_victime.get_node("Pseudo").text])
	if tireur == victime and verbe == "fait écraser par le croupier":
		texte = "%s s'est fait écraser par le croupier" % nom
	print(texte)
	if hud:
		# Le fil du HUD abrège les noms pour que la victime reste lisible.
		for kart in [kart_tireur, kart_victime]:
			var complet: String = kart.get_node("Pseudo").text
			var court := PILOTES.nom_affiche(complet)
			texte = texte.replace(complet, court if court.length() <= 18 else court.left(17) + "…")
		hud.ajouter_elimination(texte)

func classement() -> Array[Dictionary]:
	var lignes: Array[Dictionary] = []
	for kart: Kart in $Karts.get_children():
		var id := int(str(kart.name))
		if not $Combat.etats.has(id):
			continue
		var etat: Dictionary = $Combat.etats[id]
		lignes.append({"id": id, "pseudo": kart.get_node("Pseudo").text, "couleur": kart.couleur,
			"eliminations": etat.eliminations, "morts": etat.morts})
	lignes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.eliminations != b.eliminations:
			return a.eliminations > b.eliminations
		if a.morts != b.morts:
			return a.morts < b.morts
		return a.pseudo.nocasecmp_to(b.pseudo) < 0)
	return lignes

func nombre_gagnants(lignes: Array[Dictionary]) -> int:
	if lignes.is_empty():
		return 0
	var premier := lignes[0]
	var nombre := 0
	for ligne in lignes:
		if ligne.eliminations != premier.eliminations or ligne.morts != premier.morts:
			break
		nombre += 1
	return nombre

func titre_final(lignes: Array[Dictionary], nombre: int) -> String:
	if nombre == 0:
		return "Partie terminée"
	if nombre > 1:
		return "Victoire ex æquo"
	return "%s remporte la partie" % lignes[0].pseudo

@rpc("any_peer", "reliable")
func inscrire(pseudo: String, pilote := -1, secret := "", kart_or := false, ticket := "", livree := "standard", carte_client := "") -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if places.has(id) or inscriptions_en_attente.has(id):
		return
	if not Reseau.AUTH.verifier(secret):
		refuser.rpc_id(id, "Mot de passe incorrect.")
		return
	var inscription := {"pseudo":pseudo.strip_edges().left(24), "pilote":pilote,
		"kart_or":kart_or, "livree":LIVREES_JOUEUR.normaliser(livree), "verification":true}
	inscriptions_en_attente[id] = inscription
	if not ticket.is_empty():
		var identite := await preload("res://modes/course/annuaire.gd").demander(self,
			"/interne/identite", {"ticket":ticket})
		ticket = ""
		if not is_same(inscriptions_en_attente.get(id), inscription):
			return
		if identite.get("pseudo") is String and identite.get("preuve") is String and not identite.preuve.is_empty():
			identites[id] = identite
			inscription.pseudo = identite.pseudo
		else:
			inscriptions_en_attente.erase(id)
			refuser.rpc_id(id, "Identification impossible. Reconnectez votre compte ou choisissez de jouer en invité.")
			return
	if pilotes_uniques:
		var choix := String(PILOTES.id(pilote if PILOTES.valide(pilote) else 0))
		if choix in _pilotes_pris(id):
			inscriptions_en_attente.erase(id)
			identites.erase(id)
			refuser.rpc_id(id, "Ce pilote est déjà pris, choisissez-en un autre.")
			return
		for bot in _bots():
			if $Pouvoirs.pilotes[bot] == choix:
				# Le bot cède son pilote, un autre bot prend la place restée libre.
				_depart(bot)
				remplir_bots.call_deferred(nombre_bots)
	var carte: String = course.chemin if course else ARENES.scene(arene_id)
	if not carte_client.is_empty() and carte_client != carte:
		inscription["carte_attendue"] = carte
		telecharger_carte.rpc_id(id, carte)
		return
	_envoyer_carte(id, inscription)

@rpc("authority", "reliable")
func telecharger_carte(carte: String) -> void:
	var prete := await CARTES.attendre(carte, self, func(volume: float):
		preparation_rendu.emit("Téléchargement de la carte… %d %%" % roundi(100 * volume), roundi(lerpf(35, 39, volume))))
	if prete:
		carte_telechargee.rpc_id(1, carte)
	else:
		refus.emit("La carte est indisponible.")

@rpc("any_peer", "reliable")
func carte_telechargee(carte: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var inscription: Dictionary = inscriptions_en_attente.get(id, {})
	if not carte.is_empty() and inscription.get("carte_attendue") == carte:
		inscription.erase("carte_attendue")
		_envoyer_carte(id, inscription)

func _envoyer_carte(id: int, inscription: Dictionary) -> void:
	if course:
		charger_course.rpc_id(id, course.chemin, course.cylindree, course.speedrun, course.objets)
	else:
		charger_arene.rpc_id(id, arene_id)
		if $Arene.has_method("synchroniser_decor"):
			$Arene.synchroniser_decor(id)
	inscription.verification = false
	attendre_arene.rpc_id(id)

func prechauffer() -> void:
	var carte: Node3D = course.piste if course else $Arene
	if carte == carte_prechauffee or DisplayServer.get_name() == "headless":
		return
	preload("res://partie/voix.gd").prechauffer()
	var vue := preload("res://partie/prechauffage.gd").new()
	add_child(vue)
	_textures_hud = await vue.dessiner(carte, $Pouvoirs.formes, preparation_rendu)
	carte_prechauffee = carte
	vue.queue_free()
	if solo and course and fantomes and OS.has_feature("web"):
		preload("res://core/banc.gd").marquer("traces_debut")
		await course.precharger_trajectoires()
		preload("res://core/banc.gd").marquer("traces_fin")

@rpc("authority", "reliable")
func attendre_arene() -> void:
	# Le chargement de la scène est synchrone, l'enregistrement de ses formes
	# dans Jolt ne l'est pas. Ne pas piloter le nouveau kart avant ces deux pas.
	await get_tree().physics_frame
	await get_tree().physics_frame
	# La piste et son profil graphique sont maintenant connus du client.
	await prechauffer()
	# Les karts déjà présents sont créés à leur départ initial par le spawner.
	# Attendre leur premier état avant de créer une collision locale au même endroit.
	var echeance := Time.get_ticks_msec() + 1000
	while Time.get_ticks_msec() < echeance:
		var attend := false
		for kart: Kart in $Karts.get_children():
			if kart.get_node("Synchronisation").reception == 0:
				attend = true
		if not attend:
			break
		await get_tree().physics_frame
	arene_prete.rpc_id(1)

@rpc("any_peer", "reliable")
func arene_prete() -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if not inscriptions_en_attente.has(id):
		return
	var inscription: Dictionary = inscriptions_en_attente[id]
	if inscription.verification:
		return
	inscription.verification = true
	var identite: Dictionary = identites.get(id, {})
	var medailles: Array = identite.get("medailles", ["or"] if identite.get("debloque", false) == true else [])
	var livree := LIVREE_COMPTE.autoriser("or" if inscription.kart_or else inscription.livree, medailles)
	var dore := livree == "or"
	inscriptions_en_attente.erase(id)
	statut_compte.rpc_id(id, identites.has(id))
	if effectif() >= maximum and not _bots().is_empty():
		_depart(_bots().back())
	if not _inscrire_kart(id, inscription.pseudo, inscription.pilote, dore, "", livree):
		identites.erase(id)
		refuser.rpc_id(id)
	elif course and course.speedrun:
		chargements_speedrun[id] = true

@rpc("any_peer", "reliable")
func vue_speedrun_prete() -> void:
	if serveur and multiplayer.is_server():
		chargements_speedrun.erase(multiplayer.get_remote_sender_id())

@rpc("authority", "reliable")
func statut_compte(connecte: bool) -> void:
	sauvegardes_autorisees = connecte

## Pilotes joués par des humains : les bots, eux, cèdent le leur.
func _pilotes_pris(exclu := 0) -> Array[String]:
	var pris: Array[String] = []
	for id: int in places:
		if id > 0:
			pris.append($Pouvoirs.pilotes[id])
	for id: int in inscriptions_en_attente:
		if id == exclu:
			continue
		var inscription: Dictionary = inscriptions_en_attente[id]
		pris.append(String(PILOTES.id(inscription.pilote if PILOTES.valide(inscription.pilote) else 0)))
	return pris

func est_fantome(id: int) -> bool:
	return id in ids_bots_medailles.values()

func effectif() -> int:
	var n := 0
	for id: int in places:
		if not est_fantome(id):
			n += 1
	return n

func _bots() -> Array[int]:
	var ids: Array[int] = []
	for id: int in places:
		if id < 0 and not est_fantome(id):
			ids.append(id)
	return ids

func remplir_bots(n: int) -> void:
	if not serveur:
		return
	_remplir_fantomes()
	nombre_bots = clampi(n, 0, COULEURS.size())
	while _bots().size() > nombre_bots:
		_depart(_bots().back())
	while effectif() < maximum and _bots().size() < nombre_bots:
		var libres: Array[int] = []
		var occupes: Array = []
		for id: int in $Pouvoirs.pilotes:
			if not est_fantome(id):
				occupes.append($Pouvoirs.pilotes[id])
		if pilotes_uniques:
			# Un pilote cédé doit rester réservé pendant le chargement du client.
			occupes.append_array(_pilotes_pris())
		for indice in PILOTES.FICHES.size():
			if String(PILOTES.id(indice)) not in occupes:
				libres.append(indice)
		var pilote: int = libres.pick_random() if not libres.is_empty() else randi_range(0, PILOTES.FICHES.size() - 1)
		var base: String = "Bot " + PILOTES.FICHES[pilote].nom
		var pseudo := base
		if libres.is_empty():
			var noms := []
			for kart in $Karts.get_children():
				noms.append(kart.get_node("Pseudo").text)
			var numero := 2
			pseudo = "%s %d" % [base, numero]
			while pseudo in noms:
				numero += 1
				pseudo = "%s %d" % [base, numero]
		if not _inscrire_kart(prochain_bot, pseudo, pilote):
			break
		prochain_bot -= 1

func _remplir_fantomes() -> void:
	if not serveur or course == null:
		return
	# Le sélecteur CLI reste disponible pour les bancs individuels isolés.
	var selection: Array = Fantomes.MEDAILLES if fantomes else ([bot_medaille] if not bot_medaille.is_empty() else (["or"] if bot_or else []))
	for medaille: String in selection:
		if places.has(ids_bots_medailles.get(medaille, 0)):
			continue
		var pilote := 0
		for indice in PILOTES.FICHES.size():
			if PILOTES.id(indice) == &"carbo":
				pilote = indice
				break
		if _inscrire_kart(prochain_bot, "Bot " + medaille, pilote, medaille == "or", medaille):
			prochain_bot -= 1

func _inscrire_kart(id: int, pseudo: String, pilote: int, dore := false, medaille := "", livree := "standard") -> bool:
	var reference := id < 0 and (not medaille.is_empty() or dore)
	var places_prises := []
	for autre: int in places:
		if not est_fantome(autre):
			places_prises.append(places[autre])
	for couleur in (1 if reference else maximum):
		if not reference and couleur in places_prises:
			continue
		for point: Marker3D in get_tree().get_nodes_in_group("points_reapparition"):
			if course and point != course.piste.grille[couleur]:
				continue
			if not course and not _depart_libre(point):
				continue
			places[id] = couleur
			var depart := _transform_depart(point, couleur)
			# Extension terminale : les huit champs historiques gardent leur place.
			var apparence := LIVREES_JOUEUR.autoriser(livree, dore, dore) if id > 0 else "standard"
			$Apparitions.spawn([id, pseudo, couleur, depart, pilote if PILOTES.valide(pilote) else -1, course != null, dore, medaille, apparence])
			$Combat.inscrire(id)
			$Pouvoirs.inscrire(id, pilote)
			var manche_en_cours := phase in ["depart", "en_cours"]
			if course and manche_en_cours and (not course.speedrun or id < 0):
				course.inscrire(id)
			elif course and (phase == "balade" or manche_en_cours):
				# En Speedrun, un nouvel humain regarde la manche jusqu'à la grille suivante.
				if manche_en_cours:
					$Karts.get_node(str(id)).collision_layer = 0
				# Appliquer l'état de la course après la phase envoyée au nouveau venu.
				course.publier.call_deferred()
			if id > 0:
				$Admin.modes.rpc_id(id, $Admin.invincibles, $Admin.invisibles)
				$Cubes.synchroniser(id)
				$Venerarbre.synchroniser(id)
				recevoir_phase.rpc_id(id, phase, _temps_restant_ms(), resultat)
				if id != multiplayer.get_unique_id() and course and course.variante and phase not in ["depart", "en_cours"]:
					course.etat.rpc_id(id, course.lignes, course.tours, 0, course.variante.instantane())
			return true
		break
	return false

func _depart_libre(point: Marker3D) -> bool:
	for kart: Kart in $Karts.get_children():
		if $Combat.etats.get(int(str(kart.name)), {}).get("pv", 100) > 0 and kart.global_position.distance_to(point.global_position) < 2.0:
			return false
	return true

@rpc("authority", "reliable")
func refuser(raison := "Partie complète ou aucun départ libre.") -> void:
	refus.emit(raison)

func _creer_kart(donnees: Array) -> Node:
	var kart := KART.instantiate() as Kart
	if serveur and not solo and DisplayServer.get_name() == "headless":
		# Le combat règle la visibilité du pivot. Seul un client anime son modèle.
		kart.get_node("KartRig").set_script(null)
		kart.get_node("KartEffets").free()
	var id := int(donnees[0])
	kart.name = str(id)
	# Le spawner peut précéder charger_course chez un nouvel arrivant.
	var course_reseau: bool = donnees.size() > 5 and donnees[5] and id > 1
	kart.set_multiplayer_authority(1 if id < 0 or course_reseau else id)
	if course_reseau:
		var synchro := kart.get_node("Synchronisation")
		synchro.set_script(preload("res://modes/course/synchronisation.gd"))
		synchro.configurer(kart, serveur, id == multiplayer.get_unique_id())
	kart.transform = donnees[3]
	kart.set_meta("apparition_sure", donnees[3])
	kart.set_meta("garde_apparition", Time.get_ticks_msec() + 2500)
	_raccorder_kart_course(kart)
	var dore: bool = donnees.size() > 6 and donnees[6]
	var medaille: String = donnees[7] if donnees.size() > 7 else ("or" if id < 0 and dore else "")
	if medaille.is_empty() and id < 0 and dore:
		medaille = "or"
	if id > 0 or medaille not in Fantomes.MEDAILLES:
		medaille = ""
	kart.fantome = not medaille.is_empty()
	kart.set_meta("bot_medaille", medaille)
	if kart.fantome:
		ids_bots_medailles[medaille] = id
		if ids_bots_medailles.size() == Fantomes.MEDAILLES.size():
			fantomes = true
		if medaille == "or":
			bot_or = true
			id_bot_or = id
			id_bot_medaille = id
		kart.collision_layer = Kart.CALQUE_FANTOME
		kart.collision_mask = 1
	kart.couleur = Fantomes.COULEURS[medaille] if kart.fantome else (Color.GOLD if dore else COULEURS[donnees[2]])
	if medaille in ["argent", "bronze", "diamant"] and kart.get_node("KartRig") is KartRig:
		kart.get_node("KartRig").medaille = medaille
	if kart.fantome:
		kart.get_node("Pseudo/Nom").modulate = kart.couleur
		kart.get_node("Pseudo").position.y += Fantomes.MEDAILLES.find(medaille) * 0.34
	if dore and kart.get_node("KartRig") is KartRig:
		kart.get_node("KartRig").dore = true
		kart.get_node("Pseudo/Nom").modulate = Color.GOLD
	# Le booléen Or est l'autorité historique ; une simple chaîne ne l'accorde pas.
	var livree := LIVREES_JOUEUR.normaliser(donnees[8]) if donnees.size() > 8 else "standard"
	livree = ("or" if dore else LIVREES_JOUEUR.autoriser(livree)) if id > 0 else "standard"
	kart.set_meta("livree", livree)
	if id > 0 and kart.get_node("KartRig") is KartRig:
		kart.get_node("KartRig").livree = livree
	if id == 1 and not revue_trace.is_empty():
		preload("res://karts/livrees/joueur.gd").appliquer_record(kart, revue_trace)
	if donnees.size() > 4 and PILOTES.valide(donnees[4]):
		kart.skin = PILOTES.skin(donnees[4])
		kart.set_meta("pilote", PILOTES.id(donnees[4]))
	kart.get_node("Pseudo").text = donnees[1]
	if not course:
		kart.tombe.connect($Combat.tuer_par_decor.bind(kart, "jeté dans le vide"))
	if id < 0 and serveur:
		# Les traces Or n'existent qu'en 1000 cc : ailleurs, Or pilote comme
		# Argent et Bronze, avec un réglage plus offensif.
		if medaille == "diamant":
			kart.commandes = preload("res://bots/diamant.gd").new()
		elif medaille in ["argent", "bronze"] or (medaille == "or" and course and course.cylindree != 1000):
			kart.commandes = preload("res://bots/medaille.gd").new()
			kart.commandes.medaille = medaille
		else:
			kart.commandes = preload("res://bots/or.gd").new() if medaille == "or" else preload("res://bots/conduite.gd").new()
		kart.add_child(kart.commandes)
		kart.tir_demande.connect($Combat.demander_tir.bind(kart))
	elif id == multiplayer.get_unique_id():
		kart.get_node("Pseudo").hide()
		kart.tir_demande.connect($Combat.demander_tir.bind(kart))
		# En revue, le kart local ne reçoit aucune commande : il reste sur la grille,
		# ou rejoue la trace d'un record, posé par la course à chaque étape.
		var commandes: KartInput
		if not revue.is_empty():
			commandes = KartInput.new()
			if not revue_trace.is_empty():
				# Godot réactive _physics_process à l'entrée dans l'arbre : couper après.
				kart.rejoue = true
				kart.ready.connect(kart.set_physics_process.bind(false), CONNECT_ONE_SHOT)
				kart.get_node("Pseudo").text = str(revue_trace.get("pseudo", ""))
		else:
			commandes = kart.commandes as PlayerKartInput if course_reseau else PlayerKartInput.new()
		if commandes is PlayerKartInput:
			commandes.suspendu = commandes_locales_suspendues
		kart.commandes = commandes
		kart.add_child(kart.commandes)
		var camera := KartCamera.new()
		camera.partie = self
		camera.cible = kart
		kart.add_child(camera)
		camera.current = true
		if "--auto-avance" in OS.get_cmdline_user_args():
			Input.action_press("p1_accelerer")
	elif not kart.commandes:
		kart.set_physics_process(false)
	return kart

func _depart(id: int) -> void:
	var fantome_partant := est_fantome(id)
	$Admin.oublier(id)
	if serveur:
		$Venerarbre.terminer(id)
		$Venerarbre.charges.erase(id)
		$Venerarbre.historiques.erase(id)
	inscriptions_en_attente.erase(id)
	chargements_speedrun.erase(id)
	identites.erase(id)
	sessions_invalides.erase(id)
	if course:
		course.depart(id)
	if serveur:
		$Pouvoirs.nettoyer(id)
	$Pouvoirs.oublier(id)
	$Combat.etats.erase(id)
	$Combat.historiques.erase(StringName(str(id)))
	$Combat.positions_precedentes.erase(StringName(str(id)))
	if multiplayer.is_server() and places.erase(id):
		var kart := $Karts.get_node(str(id))
		$Karts.remove_child(kart)
		kart.queue_free()
		if id > 0 or (fantome_partant and fantomes):
			remplir_bots.call_deferred(nombre_bots)

## Filet de sécurité limité aux 2,5 premières secondes. La correction est
## décidée par le serveur et invalide les états réseau de l'ancienne position.
func _surveillance_apparitions() -> void:
	# Dès le départ, Course surveille les chutes par rapport au tracé.
	# La cave de Hmigo descend sous la portée de la sonde de la grille.
	if course and phase == "en_cours":
		return
	var espace := get_world_3d().direct_space_state
	var decor: Node3D = course.piste if course else get_node("Arene")
	var contour: PackedVector2Array = decor.get_meta("audit_contour", PackedVector2Array())
	for kart: Kart in $Karts.get_children():
		if not kart.visible or Time.get_ticks_msec() > int(kart.get_meta("garde_apparition", 0)):
			continue
		var point: Transform3D = kart.get_meta("apparition_sure")
		var pos := kart.global_position
		if course and course.piste.gravite_piste:
			if phase in ["attente", "depart"]:
				var id := int(str(kart.name))
				var d: float = course.piste.distance_depart(places[id])
				if course.hors_piste_magnetique(pos, d):
					$Combat.teleporter.rpc(id, point)
			continue
		var dehors := contour.size() >= 3 and not Geometry2D.is_point_in_polygon(Vector2(pos.x, pos.z), contour)
		var haut := Vector3(pos.x, maxf(point.origin.y, pos.y) + 0.6, pos.z)
		var sol := espace.intersect_ray(PhysicsRayQueryParameters3D.create(haut, haut + Vector3.DOWN * 12.0, 1))
		var sous_sol := not sol.is_empty() and pos.y < (sol.position as Vector3).y - 0.3
		# Une réception sur un étage inférieur est valide. Le seuil relatif au
		# départ ne sert que si aucun sol ne fournit de hauteur de référence.
		var chute_sans_sol := sol.is_empty() and pos.y < point.origin.y - 3.0
		if dehors or sous_sol or chute_sans_sol:
			$Combat.teleporter.rpc(int(str(kart.name)), point)

func _creer_lecteur_musique() -> void:
	musique = AudioStreamPlayer.new()
	musique.bus = "Musique"
	musique.volume_db = -9.0
	add_child(musique)

## Appelé par l'autoload Konami : la musique s'arrête avec la partie (le lecteur est son enfant).
func lancer_musique_konami() -> void:
	if serveur and not solo:
		return
	musique_konami = true
	if musique == null:
		_creer_lecteur_musique()
	var lecteur: WeakRef = weakref(musique)
	Musiques.obtenir(MUSIQUE_KONAMI, func(morceau: AudioStream):
		var actuel: AudioStreamPlayer = lecteur.get_ref()
		if actuel and morceau and actuel.stream != morceau:
			actuel.stream = morceau
			actuel.stream_paused = false
			actuel.play())

func preparer_musique(arene_attendue: String, en_course := false) -> void:
	# Prépare la musique téléchargée et conserve le lecteur
	# en pause à l'origine pour la reprendre à l'apparition du kart local.
	_creer_lecteur_musique()
	var debut_audio := Time.get_ticks_usec()
	# Sur le web, la musique est servie hors du pack (core/musiques.gd) : elle peut
	# arriver plus tard, et le lecteur a pu disparaître entre-temps (retour au menu).
	var lecteur: WeakRef = weakref(musique)
	Musiques.obtenir(MUSIQUE_COURSE if en_course else ARENES.musique(arene_attendue), func(flux: AudioStream):
		var actuel: AudioStreamPlayer = lecteur.get_ref()
		if actuel and flux and actuel.stream == null and not musique_konami:
			actuel.stream = flux
			actuel.play()
			actuel.stream_paused = true)
	if "--mesure-effets" in OS.get_cmdline_user_args():
		print("Préparation musique (ms) ", (Time.get_ticks_usec() - debut_audio) / 1000.0)

func _demarrer_musique() -> void:
	var debut_audio := Time.get_ticks_usec()
	if musique == null:
		_creer_lecteur_musique()
	var lecteur: WeakRef = weakref(musique)
	Musiques.obtenir(MUSIQUE_COURSE if course else ARENES.musique(arene_id), func(morceau: AudioStream):
		var actuel: AudioStreamPlayer = lecteur.get_ref()
		if not actuel or not morceau or musique_konami:
			return
		if actuel.stream == morceau and actuel.stream_paused:
			actuel.stream_paused = false
		else:
			actuel.stream = morceau
			actuel.play())
	if "--mesure-effets" in OS.get_cmdline_user_args():
		print("Démarrage musique (ms) ", (Time.get_ticks_usec() - debut_audio) / 1000.0)

func _apparition(kart: Node) -> void:
	if int(str(kart.name)) == multiplayer.get_unique_id():
		if "--diag-images" in OS.get_cmdline_user_args() or (OS.has_feature("web") and
				JavaScriptBridge.eval("new URLSearchParams(location.search).get('diag_images') === '1'")):
			kart.add_child(preload("res://core/diagnostic_images.gd").new())
		hud = HUD.instantiate()
		hud.partie = self
		hud.quitter.connect(func(): quitter.emit())
		add_child(hud)
		if course and course.speedrun:
			course.ajouter_record_personnel.call_deferred(kart)
		_demarrer_musique()
		add_child(preload("res://partie/voix.gd").new())
		var bruitages := preload("res://partie/bruitages.gd").new()
		bruitages.partie = self
		add_child(bruitages)
		if "--pilote-course" in OS.get_cmdline_user_args():
			var essai := preload("res://modes/course/pilote_essai.gd").new()
			essai.partie = self
			essai.kart = kart
			add_child(essai)
		if course and course.speedrun and not serveur and not get_tree().get_first_node_in_group("ecran_chargement"):
			# Sans écran de chargement, l'apparition locale suffit.
			vue_speedrun_prete.rpc_id(1)
	print("Arrivée %s, karts=%d, pilote=%s" % [kart.get_node("Pseudo").text,
		$Karts.get_child_count(), kart.skin.nom if kart.skin else "par défaut"])

func _disparition(kart: Node) -> void:
	var id := int(str(kart.name))
	for medaille: String in ids_bots_medailles.keys():
		if ids_bots_medailles[medaille] == id:
			ids_bots_medailles.erase(medaille)
	if id == id_bot_medaille:
		id_bot_medaille = 0
	if id == id_bot_or:
		id_bot_or = 0
	if not serveur:
		$Combat.etats.erase(int(str(kart.name)))
	print("Départ %s, karts=%d" % [kart.get_node("Pseudo").text, $Karts.get_child_count() - 1])

func _process(delta: float) -> void:
	delai -= delta
	if delai > 0.0:
		return
	delai = 0.1
	for kart: Kart in $Karts.get_children():
		var id := int(str(kart.name))
		var a_pied: bool = $Venerarbre.est_actif(id)
		var point: Vector3 = $Venerarbre.cible(id) if a_pied else kart.position
		var etiquette := "POSITION_PIETON" if a_pied else "POSITION"
		print("%s %s %.3f %.3f %.3f %.3f" % [etiquette, kart.get_node("Pseudo").text,
			Time.get_unix_time_from_system(), point.x, point.y, point.z])
