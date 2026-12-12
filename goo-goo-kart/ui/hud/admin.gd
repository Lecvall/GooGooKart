extends "res://ui/hud/menu_pause.gd"

var code := LineEdit.new()
var message := Label.new()
var maintien := 0.0
var verrou_manette := false
var taps: Array[int] = []
var service: Node

func _ready() -> void:
	super._ready()
	service = hud.partie.get_node("Admin")
	service.reponse.connect(func(texte: String, accepte: bool):
		message.text = texte
		if accepte:
			code.clear()
			code.hide())
	vider("Admin", 350)
	code.placeholder_text = "Code admin du serveur"
	code.secret = true
	code.max_length = 256
	liste.add_child(code)
	code.text_submitted.connect(func(valeur: String): service.envoyer("", valeur); code.clear())
	var connexion := Button.new()
	connexion.text = "Autoriser cette session"
	connexion.pressed.connect(func(): service.envoyer("", code.text); code.clear())
	liste.add_child(connexion)
	for commande: String in service.COMMANDES:
		var bouton := Button.new()
		bouton.text = service.COMMANDES[commande]
		bouton.disabled = commande == "arbre" and hud.partie.course != null
		bouton.pressed.connect(func(): service.envoyer(commande, code.text); code.clear())
		liste.add_child(bouton)
	liste.add_child(message)
	var fermer := Button.new()
	fermer.text = "Fermer"
	fermer.pressed.connect(hide)
	liste.add_child(fermer)

func ouvrir() -> void:
	visible = not visible
	code.visible = not service.valide and not hud.partie.solo
	if visible:
		liste.get_child(1).grab_focus()

func _input(evenement: InputEvent) -> void:
	if evenement is InputEventKey and evenement.pressed and not evenement.echo and evenement.keycode == KEY_F10 and evenement.ctrl_pressed and evenement.shift_pressed:
		ouvrir()
		get_viewport().set_input_as_handled()
	if evenement is InputEventScreenTouch and evenement.pressed and hud.get_node("Interface/Chrono").get_global_rect().has_point(evenement.position):
		var maintenant := Time.get_ticks_msec()
		taps = taps.filter(func(t: int): return maintenant - t < 1800)
		taps.append(maintenant)
		if taps.size() >= 5:
			taps.clear()
			ouvrir()

func _process(delta: float) -> void:
	var presse := false
	for appareil in Input.get_connected_joypads():
		presse = presse or (Input.is_joy_button_pressed(appareil, JOY_BUTTON_BACK) and Input.is_joy_button_pressed(appareil, JOY_BUTTON_START))
	if presse:
		maintien += delta
		if maintien >= 2.0 and not verrou_manette:
			verrou_manette = true
			ouvrir()
	else:
		maintien = 0.0
		verrou_manette = false
