extends Node

const PARTIE := preload("res://partie/partie.tscn")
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
	if OS.has_feature("web"):
		%Adresse.text = "wss://%s/ws" % JavaScriptBridge.eval("location.host")
	%Rejoindre.pressed.connect(_rejoindre)
	multiplayer.connection_failed.connect(_echec.bind("Connexion impossible."))
	multiplayer.server_disconnected.connect(_echec.bind("Connexion au serveur perdue."))
	multiplayer.connected_to_server.connect(_connecte)
	%Rejoindre.grab_focus()
	if automatique >= 0 and automatique + 1 < args.size():
		%Adresse.text = args[automatique + 1]
		var indice := args.find("--pseudo")
		if indice >= 0 and indice + 1 < args.size():
			%Pseudo.text = args[indice + 1]
		_rejoindre()

func _preparer_partie(serveur := false) -> void:
	partie = PARTIE.instantiate()
	partie.serveur = serveur
	add_child(partie)
	partie.refus.connect(_echec)
	partie.quitter.connect(_echec.bind("Retour au menu."))

func _rejoindre() -> void:
	if partie or %Rejoindre.disabled:
		return
	Reseau.pseudo = %Pseudo.text.strip_edges()
	if Reseau.pseudo.is_empty() or %Adresse.text.strip_edges().is_empty():
		%Message.text = "Saisissez un pseudo et une adresse."
		return
	%Rejoindre.disabled = true
	if OS.has_feature("web") and not rendu_prepare:
		%Message.text = "Préparation du rendu…"
		await _preparer_rendu()
		rendu_prepare = true
	_preparer_partie()
	%Message.text = "Connexion en cours…"
	if Reseau.rejoindre(%Adresse.text) != OK:
		_echec("Adresse inaccessible.")

func _connecte() -> void:
	$Menu.hide()
	partie.inscrire.rpc_id(1, Reseau.pseudo)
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
	%Message.text = message
	print(message)
	%Rejoindre.disabled = false
	$Menu.show()
	%Rejoindre.grab_focus()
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
