extends "res://ui/hud/menu_pause.gd"

var code: LineEdit
var message: Label
var maintien := 0.0
var verrou_manette := false
var taps: Array[int] = []
var service: Node
var mention: Label

var boutons := {}

func _ready() -> void:
	super._ready()
	service = hud.partie.get_node("Admin")
	mention = Label.new()
	mention.position = Vector2(18, 110)
	hud.get_node("Interface").add_child(mention)
	service.reponse.connect(func(texte: String, _accepte: bool):
		construire()
		message.text = texte
		focaliser())

func construire() -> void:
	# Le HUD pose les ancres après add_child : mesurer à l'ouverture, pas dans _ready.
	vider("Admin", 430, 620)
	boutons.clear()
	if service.disponible and not service.valide:
		code = LineEdit.new()
		code.placeholder_text = "Code admin du serveur"
		code.secret = true
		code.max_length = 256
		liste.add_child(code)
		code.text_submitted.connect(func(valeur: String): service.envoyer("", valeur); code.clear())
		bouton("Valider", func(): service.envoyer("", code.text); code.clear())
	if service.valide:
		for commande: String in service.COMMANDES:
			var b := bouton(service.COMMANDES[commande], func(): service.envoyer(commande))
			b.add_theme_font_size_override("font_size", 22)
			boutons[commande] = b
	message = legende("Vérification du serveur…", liste)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bouton("Fermer", hide)
	actualiser_actions()

func actualiser_actions() -> void:
	for commande: String in boutons:
		var raison := ""
		if commande in ["ajouter_bot", "retirer_bot"]:
			raison = service.raison_bot(commande)
		elif commande == "arbre" and hud.partie.course != null:
			raison = "Bataille uniquement"
		elif hud.partie.phase != "en_cours":
			raison = "Pas encore en partie"
		elif not hud.partie.get_node("Combat").etats.has(multiplayer.get_unique_id()):
			raison = "Pilote indisponible"
		elif hud.partie.get_node("Combat").etats[multiplayer.get_unique_id()].pv <= 0:
			raison = "Pilote éliminé"
		elif commande == "arbre" and hud.partie.get_node("Venerarbre").est_actif(multiplayer.get_unique_id()):
			raison = "Transformation déjà active"
		elif commande == "recharge" and not hud.partie.get_node("Pouvoirs").pilotes.has(multiplayer.get_unique_id()):
			raison = "Pouvoir indisponible"
		var b: Button = boutons[commande]
		b.disabled = not raison.is_empty()
		b.text = service.COMMANDES[commande] + (" : " + raison if b.disabled else "")
		if commande in ["invincible", "invisible"]:
			var actif: bool = service.protege(multiplayer.get_unique_id()) if commande == "invincible" else not service.ciblable(multiplayer.get_unique_id())
			b.text += " : activé" if actif else " : désactivé"
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func focaliser() -> void:
	if not visible:
		return
	for enfant in liste.get_children():
		if enfant is LineEdit or (enfant is Button and not enfant.disabled):
			enfant.grab_focus()
			return

func ouvrir() -> void:
	visible = not visible
	if visible:
		move_to_front()
		construire()
		focaliser()
		service.consulter()

func _input(evenement: InputEvent) -> void:
	if visible and evenement.is_pressed() and (evenement.is_action("ui_cancel") or evenement.is_action("p1_quitter") or (evenement is InputEventJoypadButton and evenement.button_index == JOY_BUTTON_B)):
		hide()
		get_viewport().set_input_as_handled()
		return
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
	var modes: Array[String] = []
	if service.protege(multiplayer.get_unique_id()):
		modes.append("Invincible")
	if not service.ciblable(multiplayer.get_unique_id()):
		modes.append("Invisible")
	mention.text = "Admin : " + ", ".join(modes) if not modes.is_empty() else ""
	if visible:
		actualiser_actions()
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
