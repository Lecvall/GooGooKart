extends Node

const PARTIE := preload("res://partie/partie.tscn")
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
	if partie:
		return
	Reseau.pseudo = %Pseudo.text.strip_edges()
	if Reseau.pseudo.is_empty() or %Adresse.text.strip_edges().is_empty():
		%Message.text = "Saisissez un pseudo et une adresse."
		return
	_preparer_partie()
	%Rejoindre.disabled = true
	%Message.text = "Connexion en cours…"
	if Reseau.rejoindre(%Adresse.text) != OK:
		_echec("Adresse inaccessible.")

func _connecte() -> void:
	$Menu.hide()
	partie.inscrire.rpc_id(1, Reseau.pseudo)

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
