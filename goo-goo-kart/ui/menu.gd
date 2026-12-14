extends Node

const ARENES := preload("res://arenes/catalogue.gd")
const PILOTES := preload("res://karts/pilotes.gd")
const BANC := preload("res://core/banc.gd")
var interface: Control
var salon: Dictionary
var secret := ""
var pilote := -1
var chargement: EcranChargement
var musique: AudioStreamPlayer
var fondu_musique: Tween
var diagnostic := false
var vue_preparation: SubViewport
var partie: Node
var fermeture_en_cours := false
var rappels_banc: Array[JavaScriptObject] = []
var entree_vue := false
## Arène présente quand Pouvoirs a préchauffé ses effets (au premier dessin de la partie).
var arene_prechauffee := ""
var menu_revele := false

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
		# Les premières images du menu font entrer la vitrine et ses effets : WebGL compile
		# alors une cinquantaine de programmes. La page de démarrage, animée par le navigateur,
		# reste devant jusqu’à dix images fluides d’affilée (5 s au plus).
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
	arene_prechauffee = partie.arene_id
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
	salon = interface.selection
	secret = interface.secret_connexion
	pilote = interface.pilote
	_mesurer_memoire("menu")
	chargement = load("res://ui/chargement.tscn").instantiate()
	add_child(chargement)
	_fermer_accueil()
	await _etape("Préparation de la grille…", 10)
	if OS.has_feature("web"):
		await _preparer_rendu()
	await _etape("Chargement de l’arène…", 75)
	# Une tentative annulée peut laisser un signal d'authentification en attente.
	var scene_reseau := SceneMultiplayer.new()
	get_tree().set_multiplayer(scene_reseau)
	scene_reseau.connection_failed.connect(_echec.bind("Connexion impossible."))
	scene_reseau.server_disconnected.connect(_echec.bind("Connexion au serveur perdue."))
	scene_reseau.connected_to_server.connect(_connecte)
	Reseau.AUTH.configurer_client(scene_reseau, secret, _echec, str(salon.get("build", "inconnue")))
	scene_reseau.peer_authentication_failed.connect(func(_id): _echec(Reseau.AUTH.message_version(Reseau.AUTH.identifiant(), str(salon.get("build", "inconnue")))))
	# Le lobby donne l’identifiant de l’arène ; les anciens salons, seulement son nom.
	var arene_attendue := str(salon.get("arene_id", ""))
	if salon.get("mode") == "Course":
		arene_attendue = ""
	elif not ARENES.ARENES.has(arene_attendue):
		var lieu: String = salon.get("arene", "")
		arene_attendue = ARENES.DEFAUT
		for id: String in ARENES.ARENES:
			if lieu == id or lieu == ARENES.nom(id):
				arene_attendue = id
				break
	_preparer_partie(false, arene_attendue)
	if OS.has_feature("web"):
		await _etape("Préparation de la musique…", 85)
		partie.preparer_musique(arene_attendue, salon.get("mode") == "Course")
	await _etape("Connexion au serveur…", 90)
	if Reseau.rejoindre(adresse) != OK:
		_echec("Adresse inaccessible.")

func _fermer_accueil() -> void:
	# Le Control plein écran intercepterait encore les clics/taps après ses enfants.
	$Menu.hide()
	interface.queue_free()
	interface = null
	fondu_musique = create_tween()
	fondu_musique.tween_property(musique, "volume_db", -60.0, 1.0)
	fondu_musique.tween_callback(musique.queue_free)

## Le bouton Solo et les démarrages directs passent par le même chargement.
func _lancer_solo(arene_choisie := "", pilote_choisi := 0, pseudo := "") -> void:
	if interface:
		_fermer_accueil()
		Reseau.pseudo = pseudo if not pseudo.strip_edges().is_empty() else "Pilote"
	chargement = load("res://ui/chargement.tscn").instantiate()
	add_child(chargement)
	_signaler_pret()
	await _etape("Préparation de la grille…", 10)
	if OS.has_feature("web"):
		await _preparer_rendu()
	await _etape("Chargement de l’arène…", 75)
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.solo = true
	partie.pilote_solo = pilote_choisi
	partie.choisir_arene_initiale(arene_choisie)
	var arene := OS.get_cmdline_user_args().find("--arene")
	if arene >= 0 and arene + 1 < OS.get_cmdline_user_args().size():
		partie.choisir_arene_initiale(OS.get_cmdline_user_args()[arene + 1])
	add_child(partie)
	arene_prechauffee = partie.arene_id
	if "--solo" in OS.get_cmdline_user_args() and not OS.has_feature("web"):
		partie.quitter.connect(get_tree().quit)
	else:
		partie.quitter.connect(_echec.bind("Retour au menu."))
	await _etape("Mise en place des pilotes…", 90)
	var karts := partie.get_node("Karts")
	while not karts.has_node("1"):
		await karts.child_entered_tree
	await get_tree().process_frame
	BANC.marquer("kart_recu")
	await _reveler_partie()

func _connecte() -> void:
	BANC.marquer("connecte")
	partie.inscrire.rpc_id(1, Reseau.pseudo, pilote, secret)
	secret = ""
	var karts := partie.get_node("Karts")
	while not karts.has_node(str(multiplayer.get_unique_id())):
		await karts.child_entered_tree
	await get_tree().process_frame
	BANC.marquer("kart_recu")
	await _reveler_partie()

## Retire l’écran de chargement quand la partie peut se dessiner sans compiler de shader.
func _reveler_partie() -> void:
	if OS.has_feature("web") and partie.arene_id in ["docks", "mine", "palais"]:
		# Termine la transition audio et le retrait du viewport temporaire
		# derrière le chargement, puis dessine avec la caméra du joueur.
		if fondu_musique and fondu_musique.is_running():
			await fondu_musique.finished
		if not is_instance_valid(partie) or fermeture_en_cours:
			return
		if is_instance_valid(vue_preparation):
			vue_preparation.queue_free()
			vue_preparation = null
		if partie.arene_id == "mine" and arene_prechauffee != "mine":
			# Le préchauffage initial des effets s'est exécuté dans l'arène d'essai.
			# La Mine doit préparer ces matériaux avec son brouillard actif.
			await partie.get_node("Pouvoirs").prechauffer_visuels()
		for image in 3:
			await RenderingServer.frame_post_draw
		if not is_instance_valid(partie) or fermeture_en_cours:
			return
	elif is_instance_valid(vue_preparation):
		await RenderingServer.frame_post_draw
		if is_instance_valid(vue_preparation):
			vue_preparation.queue_free()
			vue_preparation = null
	if is_instance_valid(chargement):
		chargement.queue_free()
		chargement = null
	_marquer_apres_dessin("jouable")
	await get_tree().process_frame
	_mesurer_memoire("partie")

func _echec(message: String) -> void:
	if fermeture_en_cours:
		return
	fermeture_en_cours = true
	_retour_menu.call_deferred(message)

func _retour_menu(message: String) -> void:
	var depuis_solo: bool = partie != null and partie.solo
	Reseau.fermer()
	if partie:
		partie.free()
		partie = null
	Input.action_release("p1_accelerer")
	print(message)
	if message == Reseau.AUTH.NOUVELLE_VERSION and OS.has_feature("web"):
		JavaScriptBridge.eval("if (window.confirm('Nouvelle version disponible, recharge la page')) window.location.reload();")
	if is_instance_valid(vue_preparation):
		vue_preparation.free()
		vue_preparation = null
	if is_instance_valid(chargement):
		chargement.free()
		chargement = null
	$Menu.show()
	_ouvrir_menu()
	if not depuis_solo:
		interface.liste(message)
	if message == "Mot de passe incorrect." and salon.has("adresse"):
		interface.demander_secret(salon, message)
	fermeture_en_cours = false

## GL Compatibility compile certaines variantes au premier dessin. Rendre la
## géométrie et les particules dans un monde isolé avant la connexion WebSocket.
func _preparer_rendu() -> void:
	var vue := SubViewport.new()
	vue.size = Vector2i(64, 64)
	vue.own_world_3d = true
	vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vue)
	await _etape("Préparation des karts…", 25)
	var kart := load("res://karts/kart.tscn").instantiate() as Kart
	vue.add_child(kart)
	# Les émetteurs sont enfants des marqueurs du modèle : masquer seulement les maillages.
	for forme in kart.get_node("KartRig").find_children("*", "MeshInstance3D", true, false):
		forme.hide()
	kart.set_physics_process(false)
	kart.au_sol = true
	kart.derape = true
	kart.turbo_restant = 1.0
	await _etape("Préparation des effets…", 40)
	var cube := load("res://partie/cube_bonus.tscn").instantiate() as Node3D
	cube.position.x = 2.0
	vue.add_child(cube)
	var soleil := DirectionalLight3D.new()
	soleil.shadow_enabled = true
	soleil.rotation.x = -1.0
	vue.add_child(soleil)
	var camera := Camera3D.new()
	vue.add_child(camera)
	camera.position = Vector3(0, 2, 6)
	camera.look_at(Vector3.ZERO)
	kart.atterrissage.emit(5.0)
	kart.derapage_palier.emit(1)
	for image in 6:
		await RenderingServer.frame_post_draw
	# Chaque pilote a son modèle (sculptés, kart à chenilles de Vinaigre) : les dessiner
	# tous une fois, alignés devant la caméra, pour compiler leurs matériaux ici.
	var modeles: Array[Node3D] = []
	for indice in PILOTES.FICHES.size():
		var modele: Node3D = PILOTES.skin(indice).instancier()
		modele.position.x = (indice - (PILOTES.FICHES.size() - 1) / 2.0) * 1.6
		vue.add_child(modele)
		modeles.append(modele)
	camera.position = Vector3(0, 3, 9)
	camera.look_at(Vector3.ZERO)
	for image in 2:
		await RenderingServer.frame_post_draw
	for modele in modeles:
		modele.queue_free()
	await _etape("Préparation du décor…", 60)
	var arbre := Node3D.new()
	arbre.set_script(load("res://arenes/arbre_meme.gd"))
	arbre.position.z = -9.0
	vue.add_child(arbre)
	camera.look_at(arbre.position + Vector3.UP * 3.5)
	for image in 2:
		await RenderingServer.frame_post_draw
	var grille := preload("res://ui/hud/grille.gd").new()
	vue.add_child(grille)
	grille.prechauffer()
	await RenderingServer.frame_post_draw
	vue.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vue.process_mode = Node.PROCESS_MODE_DISABLED
	vue_preparation = vue
