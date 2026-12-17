extends Node

const PILOTES := preload("res://karts/pilotes.gd")
const ARENES := preload("res://arenes/catalogue.gd")
const BANC := preload("res://core/banc.gd")
const CARTES := preload("res://core/cartes_web.gd")
var interface: Control
var salon: Dictionary
var secret := ""
var pilote := -1
var kart_or := false
var livree_kart := "standard"
var chargement: EcranChargement
var musique: AudioStreamPlayer
var fondu_musique: Tween
var diagnostic := false
var partie: Node
var fermeture_en_cours := false
var rappels_banc: Array[JavaScriptObject] = []
var entree_vue := false
var menu_revele := false
var adresse_connexion := ""

## Une adresse d'annuaire ou saisie par le joueur n'est jamais une autorité.
static func serveur_officiel(adresse: String) -> bool:
	var format := RegEx.new()
	format.compile("\\Awss://googookart\\.davidtom\\.ovh/ws(?:/[0-9]{4,5})?\\z")
	return format.search(adresse) != null

func _ready() -> void:
	BANC.marquer("menu_debut")
	set_process_input(BANC.actif())
	var args := OS.get_cmdline_user_args()
	if "--solo" in args or (OS.has_feature("web") and
			JavaScriptBridge.eval("new URLSearchParams(location.search).get('solo') === '1'")):
		$Menu.hide()
		_lancer_solo()
		return
	var automatique := args.find("--rejoindre")
	var serveur := "--serveur" in args or (automatique < 0 and (
		DisplayServer.get_name() == "headless" or OS.has_feature("dedicated_server")))
	if serveur:
		$Menu.hide()
		_preparer_partie(true)
		if Reseau.ouvrir_serveur() != OK:
			printerr("Impossible de démarrer le serveur.")
			get_tree().quit(1)
		return
	diagnostic = "--diag-images" in args or (OS.has_feature("web") and
		JavaScriptBridge.eval("new URLSearchParams(location.search).get('diag_images') === '1'"))
	_ouvrir_menu()
	if BANC.actif() and OS.has_feature("web"):
		_installer_banc()
	if automatique >= 0 and automatique + 1 < args.size():
		var indice := args.find("--pseudo")
		var pseudo: String = interface.pseudo
		if indice >= 0 and indice + 1 < args.size():
			pseudo = args[indice + 1]
		var argument := args.find("--pilote")
		if argument >= 0 and argument + 1 < args.size():
			var valeur := args[argument + 1]
			interface.pilote = valeur.to_int() if valeur.is_valid_int() else -1
		interface.secret_connexion = OS.get_environment("GOOGOO_SECRET_CLIENT")
		interface.liste()
		_rejoindre(args[automatique + 1], pseudo)

func _ouvrir_menu() -> void:
	interface = load("res://ui/grille_depart.gd").new()
	$Menu.add_child(interface)
	interface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	interface.rejoindre.connect(_rejoindre)
	interface.jouer_solo.connect(_lancer_solo)
	interface.jouer_course_solo.connect(func(piste: String, indice: int, pseudo: String):
		_lancer_solo("", indice, pseudo, "", "or", {}, piste))
	interface.revue.connect(func(piste: String, medaille: String):
		# Un second appui avant la fermeture du menu ne crée pas une seconde partie.
		if not partie and not is_instance_valid(chargement):
			_lancer_solo("", 0, "", piste, medaille))
	interface.revue_record.connect(func(course: Dictionary):
		if not partie and not is_instance_valid(chargement):
			_lancer_solo("", 0, "", course.piste, "humain", course))
	BANC.marquer("menu_construit")
	musique = AudioStreamPlayer.new()
	musique.bus = "Musique"
	musique.stream = load("res://ui/musique/accueil.ogg")
	musique.volume_db = -6.0
	add_child(musique)
	musique.play()
	_menu_dessine()

## Le banc pilote le menu depuis la page : window.ggkBanc.rejoindre(adresse).
func _installer_banc() -> void:
	rappels_banc = [JavaScriptBridge.create_callback(func(a: Array):
			# Comme une ligne de l'annuaire : adresse et arène du salon.
			interface.selection = {"adresse": str(a[0]), "arene_id": str(a[1]) if a.size() > 1 else ""}
			_rejoindre(str(a[0]), "Banc")),
		JavaScriptBridge.create_callback(func(_a: Array): _echec("Retour au menu."))]
	var banc: JavaScriptObject = JavaScriptBridge.create_object("Object")
	banc.rejoindre = rappels_banc[0]
	banc.quitter = rappels_banc[1]
	JavaScriptBridge.get_interface("window").ggkBanc = banc

func _menu_dessine() -> void:
	await RenderingServer.frame_post_draw
	BANC.marquer("menu_affiche")
	if OS.has_feature("web") and not menu_revele:
		# Préparer les shaders du plateau hors champ avant de révéler le menu.
		# Une connexion directe a déjà fermé l’accueil.
		if interface:
			var plateau := preload("res://ui/refonte/selections/plateau.gd").new()
			plateau.size = Vector2(96, 96)
			plateau.position = Vector2(-128, 0)
			add_child(plateau)
			plateau.afficher(interface.pilote)
			await RenderingServer.frame_post_draw
			plateau.queue_free()
		# Attendre dix images fluides d’affilée (5 s au plus).
		var debut := Time.get_ticks_msec()
		var fluides := 0
		var precedent := Time.get_ticks_usec()
		while fluides < 10 and Time.get_ticks_msec() - debut < 5000:
			await RenderingServer.frame_post_draw
			var instant := Time.get_ticks_usec()
			fluides = fluides + 1 if instant - precedent < 50000 else 0
			precedent = instant
	menu_revele = true
	BANC.marquer("menu_revele")
	_signaler_pret()
	# Les musiques de partie servies hors du pack arrivent pendant que le joueur choisit,
	# après les premières images du menu qui préparent leurs shaders.
	await get_tree().create_timer(2.0).timeout
	Musiques.precharger()
	if not Musiques.en_cours.is_empty():
		await Musiques.file_videe
	CARTES.repos(is_instance_valid(interface))

## Retire la page de démarrage (web/coquille.html) quand le premier écran du jeu est dessiné.
func _signaler_pret() -> void:
	if OS.has_feature("web"):
		await RenderingServer.frame_post_draw
		JavaScriptBridge.eval("window.ggkPret?.()")

func _marquer_apres_dessin(nom: String) -> void:
	if BANC.actif():
		await RenderingServer.frame_post_draw
		BANC.marquer(nom)

func _input(event: InputEvent) -> void:
	if not entree_vue and event is InputEventKey and event.is_pressed():
		entree_vue = true
		BANC.marquer("entree")

func _mesurer_memoire(etape: String) -> void:
	if not diagnostic:
		return
	var cache := {}
	for chemin in ["ui/vitrine/pilotes/googoo.webp", "ui/vitrine/arenes/palais.webp",
			"ui/theme/grille_depart.tres", "ui/vitrine/route.webp"]:
		cache[chemin] = ResourceLoader.has_cached("res://" + chemin)
	print("MEMOIRE ", JSON.stringify({"etape": etape, "cache": cache,
		"textures_octets": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
		"ressources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)}))

func _etape(libelle: String, progression: int) -> void:
	BANC.marquer("etape_%d" % progression)
	chargement.avancer(libelle, progression)
	await get_tree().process_frame
	await get_tree().process_frame

func _preparer_partie(serveur := false, arene := "") -> void:
	partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = serveur
	partie.choisir_arene_initiale(arene)
	add_child(partie)
	partie.refus.connect(_echec)
	partie.quitter.connect(_echec.bind("Retour au menu."))

func _rejoindre(adresse: String, pseudo: String) -> void:
	if partie or interface.occupe:
		return
	BANC.marquer("rejoindre")
	Reseau.pseudo = pseudo.strip_edges()
	if Reseau.pseudo.is_empty() or adresse.strip_edges().is_empty():
		interface.message.text = "Saisissez un pseudo et une adresse."
		return
	interface.occupe = true
	adresse_connexion = adresse
	salon = interface.selection
	var carte := ARENES.scene_salon(salon)
	CARTES.demander(carte)
	secret = interface.secret_connexion
	pilote = interface.pilote
	kart_or = interface.kart_or
	livree_kart = preload("res://karts/livrees/selection.gd").normaliser(interface.livree_kart)
	_mesurer_memoire("menu")
	chargement = load("res://ui/chargement.tscn").instantiate()
	add_child(chargement)
	chargement.configurer(salon, true)
	chargement.annulation_demandee.connect(_echec.bind("Connexion annulée."))
	var charge := chargement
	_fermer_accueil()
	await _etape("Préparation de la grille…", 10)
	if not _tentative_courante(charge):
		return
	await _etape("Chargement de la carte…", 25)
	if not _tentative_courante(charge):
		return
	if OS.has_feature("web") and not carte.is_empty() and not ResourceLoader.exists(carte, "PackedScene"):
		var prete := await _attendre_carte(carte, charge)
		if not _tentative_courante(charge):
			return
		if not prete:
			_echec("La carte est indisponible.")
			return
	# Une tentative annulée peut laisser un signal d'authentification en attente.
	var scene_reseau := SceneMultiplayer.new()
	get_tree().set_multiplayer(scene_reseau)
	scene_reseau.connection_failed.connect(_echec.bind("Connexion impossible."))
	scene_reseau.server_disconnected.connect(_echec.bind("Connexion au serveur perdue."))
	scene_reseau.connected_to_server.connect(_connecte)
	Reseau.AUTH.configurer_client(scene_reseau, secret, _echec, str(salon.get("build", "inconnue")))
	scene_reseau.peer_authentication_failed.connect(func(_id): _echec(Reseau.AUTH.message_version(Reseau.AUTH.identifiant(), str(salon.get("build", "inconnue")))))
	var arene_attendue := "" if salon.get("mode") == "Course" else ARENES.id_salon(salon)
	_preparer_partie(false, arene_attendue)
	# Ne transmettre au HUD que les données publiques utiles à la présentation.
	partie.set_meta("nom_salon", str(salon.get("nom", "")))
	partie.set_meta("salon_prive", bool(salon.get("mot_de_passe", false)))
	partie.set_meta("capacite_salon", int(salon.get("max", partie.maximum)))
	partie.preparation_rendu.connect(chargement.avancer)
	# Quand le salon annonce l’arène, compiler avant d’ouvrir la socket.
	if partie.arene_id:
		await partie.prechauffer()
		if not _tentative_courante(charge):
			return
	if OS.has_feature("web") and (partie.arene_id or salon.get("mode") == "Course"):
		await _etape("Préparation de la musique…", 85 if partie.arene_id else 34)
		if not _tentative_courante(charge):
			return
		partie.preparer_musique(arene_attendue, salon.get("mode") == "Course")
	await _etape("Connexion au serveur…", 90 if partie.arene_id else 35)
	if not _tentative_courante(charge):
		return
	if Reseau.rejoindre(adresse) != OK:
		_echec("Adresse inaccessible.")

func _tentative_courante(charge) -> bool:
	return is_instance_valid(charge) and chargement == charge and not fermeture_en_cours

func _attendre_carte(carte: String, charge: EcranChargement) -> bool:
	return await CARTES.attendre(carte, charge, func(volume: float):
		charge.avancer("Téléchargement de la carte… %d %%" % roundi(100 * volume), lerpf(25, 33, volume)))

func _fermer_accueil() -> void:
	CARTES.repos(false)
	# Le Control plein écran intercepterait encore les clics/taps après ses enfants.
	$Menu.hide()
	interface.queue_free()
	interface = null
	fondu_musique = create_tween()
	fondu_musique.tween_property(musique, "volume_db", -60.0, 1.0)
	fondu_musique.tween_callback(musique.queue_free)

## Le bouton Solo, la revue des classements et les démarrages directs passent
## par le même chargement. revue : identifiant de la piste rejouée par les bots,
## trace : record humain rejoué avec eux (voir Partie.revue_trace).
func _lancer_solo(arene_choisie := "", pilote_choisi := 0, pseudo := "", revue := "", medaille := "or",
		trace := {}, piste := "") -> void:
	if partie or is_instance_valid(chargement) or fermeture_en_cours:
		return
	var args := OS.get_cmdline_user_args()
	var arene := args.find("--arene")
	var id_arene := arene_choisie if not arene_choisie.is_empty() else ARENES.DEFAUT
	var id_piste := revue if not revue.is_empty() else piste
	var carte := ""
	if not id_piste.is_empty():
		carte = "res://modes/course/%s/%s.tscn" % [id_piste, id_piste]
	elif "--mode" in args and args.find("--mode") + 1 < args.size() and args[args.find("--mode") + 1] == "course":
		var option := args.find("--piste")
		carte = args[option + 1] if option >= 0 and option + 1 < args.size() else preload("res://modes/course/course.gd").PISTE_TEST
		id_piste = carte.get_file().get_basename()
	if carte.is_empty():
		if revue.is_empty() and arene >= 0 and arene + 1 < args.size():
			id_arene = args[arene + 1]
		carte = ARENES.scene(id_arene)
	CARTES.demander(carte)
	var choix_livree: String = preload("res://karts/livrees/selection.gd").autoriser(interface.livree_kart) if interface and revue.is_empty() else "standard"
	if interface:
		_fermer_accueil()
		# La revue ne touche pas au pseudo du joueur.
		if revue.is_empty():
			Reseau.pseudo = pseudo if not pseudo.strip_edges().is_empty() else "Pilote"
	if not revue.is_empty():
		# Même graine que le banc des références du classement.
		seed(441)
	var destination := {"mode": "Bataille" if id_piste.is_empty() else "Course", "piste_id": id_piste, "arene_id": id_arene}
	chargement = load("res://ui/chargement.tscn").instantiate()
	add_child(chargement)
	var charge := chargement
	chargement.configurer(destination, CARTES.connue(carte), true)
	chargement.annulation_demandee.connect(_echec.bind("Retour au menu."))
	_signaler_pret()
	await _etape("Préparation de la grille…", 10)
	if not _tentative_courante(charge):
		return
	await _etape("Chargement de la carte…", 25)
	if not _tentative_courante(charge):
		return
	var retenter := _lancer_solo.bind(arene_choisie, pilote_choisi, pseudo, revue, medaille, trace, piste)
	if OS.has_feature("web") and not carte.is_empty() and not ResourceLoader.exists(carte, "PackedScene"):
		var prete := await _attendre_carte(carte, charge)
		if not _tentative_courante(charge):
			return
		if not prete:
			_echec("La carte est indisponible.", retenter)
			return
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.solo = true
	partie.pilote_solo = pilote_choisi
	partie.livree_solo = choix_livree
	if not piste.is_empty():
		partie.piste_solo = "res://modes/course/%s/%s.tscn" % [piste, piste]
	partie.revue = revue
	partie.revue_medaille = medaille
	partie.revue_trace = trace
	if not trace.is_empty():
		# Le kart rejoué garde l'apparence du pilote du record.
		for indice in PILOTES.FICHES.size():
			if PILOTES.id(indice) == StringName(str(trace.get("pilote", ""))):
				partie.pilote_solo = indice
	partie.choisir_arene_initiale(arene_choisie)
	if id_piste.is_empty() and revue.is_empty() and arene >= 0 and arene + 1 < args.size():
		partie.choisir_arene_initiale(args[arene + 1])
	add_child(partie)
	# Le décompte et le chrono de manche commencent après les préparations.
	partie.set_physics_process(false)
	destination.arene_id = partie.arene_id
	var packs := preload("res://core/packs_trajectoires.gd")
	var circuit := packs.circuit_requis(partie)
	chargement.configurer(destination, not circuit.is_empty() or CARTES.connue(carte), true)
	if not circuit.is_empty():
		chargement.avancer("Chargement des trajectoires…", 35)
		var monte := await packs.monter(circuit, partie)
		if not _tentative_courante(charge):
			return
		if not monte:
			_echec("Les trajectoires des fantômes sont indisponibles.", retenter)
			return
	if "--solo" in OS.get_cmdline_user_args() and not OS.has_feature("web"):
		partie.quitter.connect(get_tree().quit)
	else:
		partie.quitter.connect(_echec.bind("Retour au menu."))
	partie.revoir.connect(_revoir.bind(revue, trace), CONNECT_DEFERRED)
	partie.preparation_rendu.connect(chargement.avancer)
	await partie.prechauffer()
	if not _tentative_courante(charge):
		return
	await _etape("Mise en place des pilotes…", 90)
	if not _tentative_courante(charge):
		return
	var karts := partie.get_node("Karts")
	while not karts.has_node("1"):
		await karts.child_entered_tree
	await get_tree().process_frame
	BANC.marquer("kart_recu")
	await _reveler_partie()
	if is_instance_valid(partie) and not fermeture_en_cours:
		partie.set_physics_process(true)

func _connecte() -> void:
	BANC.marquer("connecte")
	var actuelle: Node = partie
	var ticket := ""
	var compte := get_node_or_null("/root/Compte")
	if serveur_officiel(adresse_connexion) and compte:
		var resolu: bool = await compte.attendre_restauration()
		if not is_instance_valid(actuelle) or partie != actuelle or fermeture_en_cours:
			return
		if not resolu:
			_echec("Vérification du compte indisponible. Réessayez ou choisissez de jouer en invité.")
			return
	var identification: bool = serveur_officiel(adresse_connexion) and compte != null and compte.connecte()
	if identification:
		ticket = await compte.ticket()
	if not is_instance_valid(actuelle) or partie != actuelle or fermeture_en_cours:
		return
	if identification and ticket.is_empty():
		_echec("Identification impossible. Reconnectez votre compte ou choisissez de jouer en invité.")
		return
	if OS.has_feature("web"):
		var carte := ARENES.scene_salon(salon)
		var montee := carte if not carte.is_empty() and ResourceLoader.exists(carte, "PackedScene") else "-"
		partie.inscrire.rpc_id(1, Reseau.pseudo, pilote, secret, kart_or, ticket, livree_kart, montee)
	elif livree_kart in ["standard", "or"]:
		# Standard et Or conservent l'appel historique à cinq arguments.
		partie.inscrire.rpc_id(1, Reseau.pseudo, pilote, secret, kart_or, ticket)
	else:
		partie.inscrire.rpc_id(1, Reseau.pseudo, pilote, secret, kart_or, ticket, livree_kart)
	ticket = ""
	secret = ""
	var karts := partie.get_node("Karts")
	while not karts.has_node(str(multiplayer.get_unique_id())):
		await karts.child_entered_tree
	await get_tree().process_frame
	BANC.marquer("kart_recu")
	await _reveler_partie()

## Retire l’écran de chargement quand la partie peut se dessiner sans compiler de shader.
func _reveler_partie() -> void:
	if fondu_musique and fondu_musique.is_running():
		await fondu_musique.finished
	# Dernière passe avec la vraie caméra, les étiquettes et le HUD du joueur.
	if DisplayServer.get_name() != "headless":
		for image in 3:
			await RenderingServer.frame_post_draw
	if not is_instance_valid(partie) or fermeture_en_cours:
		return
	if not partie.serveur and partie.course and partie.course.speedrun:
		partie.vue_speedrun_prete.rpc_id(1)
		# Garder l'écran de chargement jusqu'à la première phase jouable.
		while is_instance_valid(partie) and not fermeture_en_cours and partie.phase == "attente":
			await get_tree().process_frame
		if not is_instance_valid(partie) or fermeture_en_cours:
			return
	if is_instance_valid(chargement):
		chargement.queue_free()
		chargement = null
	_marquer_apres_dessin("jouable")
	await get_tree().process_frame
	_mesurer_memoire("partie")

func _echec(message: String, retenter := Callable()) -> void:
	if fermeture_en_cours:
		return
	fermeture_en_cours = true
	_retour_menu.call_deferred(message, retenter)

## Recharge toute la partie : une relance Speedrun ne reproduit pas le premier départ.
func _revoir(revue: String, trace := {}) -> void:
	if fermeture_en_cours or revue.is_empty() or not partie:
		return
	# Garder le bot suivi par la caméra.
	var medaille: String = partie.revue_medaille
	partie.free()
	partie = null
	Reseau.fermer()
	_lancer_solo("", 0, "", revue, medaille, trace)

func _retour_menu(message: String, retenter: Callable) -> void:
	CARTES.liberer()
	var depuis_solo: bool = partie != null and partie.solo
	var revue: String = partie.revue if partie else ""
	var cylindree_revue: int = int(partie.revue_trace.get("cylindree", 1000)) if partie else 1000
	secret = ""
	adresse_connexion = ""
	Reseau.fermer()
	if partie:
		partie.free()
		partie = null
	Input.action_release("p1_accelerer")
	print(message)
	if message == Reseau.AUTH.NOUVELLE_VERSION and OS.has_feature("web"):
		JavaScriptBridge.eval("if (window.confirm('Nouvelle version disponible, recharge la page')) window.location.reload();")
	if is_instance_valid(chargement):
		chargement.free()
		chargement = null
	$Menu.show()
	_ouvrir_menu()
	if not revue.is_empty():
		interface.piste_id = revue
		interface.cylindree = cylindree_revue
		interface.classements()
	elif not depuis_solo and message != "Retour au menu.":
		interface.liste(message)
	if retenter.is_valid():
		preload("res://ui/refonte/depart/dialogue_connexion.gd").dans_menu(interface, "Chargement interrompu", message,
			false, func(_valeur): retenter.call(), "Réessayer")
	elif message == "Mot de passe incorrect." and salon.has("adresse"):
		interface.demander_secret(salon, message)
	elif not depuis_solo and salon.has("adresse") and message not in ["Retour au menu.", "Connexion annulée."]:
		var titre := "Connexion perdue" if "perdue" in message.to_lower() else "Connexion impossible"
		preload("res://ui/refonte/depart/dialogue_connexion.gd").dans_menu(interface, titre, message, false, func(_valeur): _retenter_connexion(), "Réessayer")
	fermeture_en_cours = false

func _retenter_connexion() -> void:
	if not is_instance_valid(interface) or not salon.has("adresse"):
		return
	interface.selection = salon
	interface.pilote = pilote
	interface.kart_or = kart_or
	interface.livree_kart = livree_kart
	interface.secret_connexion = ""
	if salon.get("mot_de_passe", false):
		interface.demander_secret(salon)
	else:
		_rejoindre(str(salon.adresse), interface.pseudo)
