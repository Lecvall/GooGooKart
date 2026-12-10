extends Node

const PARTIE := preload("res://partie/partie.tscn")
const GrilleDepart = preload("res://ui/grille_depart.gd")
var interface: GrilleDepart
var rendu_prepare := false
var vue_preparation: SubViewport
var partie: Node
var fermeture_en_cours := false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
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
	interface = GrilleDepart.new()
	$Menu.add_child(interface)
	interface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	interface.rejoindre.connect(_rejoindre)
	multiplayer.connection_failed.connect(_echec.bind("Connexion impossible."))
	multiplayer.server_disconnected.connect(_echec.bind("Connexion au serveur perdue."))
	multiplayer.connected_to_server.connect(_connecte)
	if automatique >= 0 and automatique + 1 < args.size():
		var indice := args.find("--pseudo")
		var pseudo: String = interface.pseudo
		if indice >= 0 and indice + 1 < args.size():
			pseudo = args[indice + 1]
		var argument := args.find("--pilote")
		if argument >= 0 and argument + 1 < args.size():
			var valeur := args[argument + 1]
			interface.pilote = valeur.to_int() if valeur.is_valid_int() else -1
		interface.liste()
		_rejoindre(args[automatique + 1], pseudo)

func _preparer_partie(serveur := false) -> void:
	partie = PARTIE.instantiate()
	partie.serveur = serveur
	add_child(partie)
	partie.refus.connect(_echec)
	partie.quitter.connect(_echec.bind("Retour au menu."))

func _rejoindre(adresse: String, pseudo: String) -> void:
	if partie or interface.occupe:
		return
	Reseau.pseudo = pseudo.strip_edges()
	if Reseau.pseudo.is_empty() or adresse.strip_edges().is_empty():
		interface.message.text = "Saisissez un pseudo et une adresse."
		return
	interface.occupe = true
	if OS.has_feature("web") and not rendu_prepare:
		interface.message.text = "Préparation du rendu…"
		await _preparer_rendu()
		rendu_prepare = true
	_preparer_partie()
	interface.message.text = "Connexion en cours…"
	if Reseau.rejoindre(adresse) != OK:
		_echec("Adresse inaccessible.")

func _connecte() -> void:
	$Menu.hide()
	interface.retirer_vitrine()
	partie.inscrire.rpc_id(1, Reseau.pseudo, interface.pilote)
	if is_instance_valid(vue_preparation):
		# Les matériaux du vrai kart prennent le relais dans le cache du moteur.
		await partie.get_node("Karts").child_entered_tree
		await RenderingServer.frame_post_draw
		vue_preparation.queue_free()

func _echec(message: String) -> void:
	if fermeture_en_cours:
		return
	fermeture_en_cours = true
	_retour_menu.call_deferred(message)

func _retour_menu(message: String) -> void:
	Reseau.fermer()
	if partie:
		partie.free()
		partie = null
	Input.action_release("p1_accelerer")
	print(message)
	interface.occupe = false
	$Menu.show()
	interface.liste(message)
	fermeture_en_cours = false

## GL Compatibility compile certaines variantes au premier dessin. Rendre la
## géométrie et les particules dans un monde isolé avant la connexion WebSocket.
func _preparer_rendu() -> void:
	var vue := SubViewport.new()
	vue.size = Vector2i(64, 64)
	vue.own_world_3d = true
	vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vue)
	var kart := preload("res://karts/kart.tscn").instantiate() as Kart
	vue.add_child(kart)
	# Les émetteurs sont enfants des marqueurs du modèle : masquer seulement les maillages.
	for forme in kart.get_node("KartRig").find_children("*", "MeshInstance3D", true, false):
		forme.hide()
	kart.set_physics_process(false)
	kart.au_sol = true
	kart.derape = true
	kart.turbo_restant = 1.0
	var cube := preload("res://partie/cube_bonus.tscn").instantiate() as Node3D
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
	# Tous les pilotes partagent le même shader. Seuls ses uniformes et l’échelle changent.
	var modele := GrilleDepart.PILOTES.skin(interface.pilote if GrilleDepart.PILOTES.valide(interface.pilote) else 0).instancier()
	vue.add_child(modele)
	await RenderingServer.frame_post_draw
	var arbre := Node3D.new()
	arbre.set_script(preload("res://arenes/arbre_meme.gd"))
	arbre.position.z = -9.0
	vue.add_child(arbre)
	camera.look_at(arbre.position + Vector3.UP * 3.5)
	for image in 2:
		await RenderingServer.frame_post_draw
	vue.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vue.process_mode = Node.PROCESS_MODE_DISABLED
	vue_preparation = vue
