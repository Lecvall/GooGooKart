extends SceneTree

var echecs := 0

func verifier(condition: bool, texte: String) -> void:
	if not condition:
		echecs += 1
		push_error(texte)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var ancien := OS.get_environment("GOOGOOKART_ADMIN")
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	root.add_child(partie)
	await physics_frame
	await physics_frame
	partie.phase = "en_cours"
	partie._inscrire_kart(-101, "Admin essai", 0)
	var admin = partie.get_node("Admin")
	OS.set_environment("GOOGOOKART_ADMIN", "")
	verifier(not admin.authentifier(42, "secret-essai"), "Admin réseau désactivé sans variable")
	OS.set_environment("GOOGOOKART_ADMIN", "secret-essai")
	verifier(not admin.authentifier(42, ""), "Code absent refusé")
	verifier(not admin.authentifier(42, "faux"), "Code erroné refusé")
	verifier(admin.authentifier(42, "secret-essai"), "Bon code accepté")
	verifier(admin.authentifier(42, ""), "Autorisation conservée pendant la session")
	for i in 5:
		admin.authentifier(43, "faux")
	verifier(not admin.authentifier(43, "secret-essai"), "Blocage après cinq essais")
	partie.serveur = false
	partie.solo = true
	verifier(admin.authentifier(1, ""), "Solo sans code")
	verifier(admin.executer(-101, "arbre"), "Charge arbre accordée")
	var arbre = partie.get_node("Venerarbre")
	verifier(arbre.possede(-101), "Une charge disponible")
	arbre.activer(-101)
	verifier(arbre.est_actif(-101) and not arbre.possede(-101), "Activation consomme la charge comme V")
	verifier(admin.executer(-101, "bouclier"), "Objet accordé")
	verifier(partie.get_node("Combat").etats[-101].arme == "Bouclier", "Bouclier présent")
	var pouvoirs = partie.get_node("Pouvoirs")
	pouvoirs.recharge[-101] = Time.get_ticks_msec() + 60000
	# Le RPC de fiche vise un joueur réel ; vérifie la recharge avec son identifiant local.
	pouvoirs.pilotes[1] = "googoo"
	pouvoirs.prochain[1] = "googoo"
	partie.get_node("Combat").etats[1] = {"pv": 100}
	verifier(admin.executer(1, "recharge") and pouvoirs.secondes_recharge(1) == 0, "Recharge immédiate")
	var hud = load("res://ui/hud.tscn").instantiate()
	hud.partie = partie
	root.add_child(hud)
	var panneau: Control
	for enfant in hud.get_node("Interface").get_children():
		if enfant.get_script() == load("res://ui/hud/admin.gd"):
			panneau = enfant
	verifier(panneau != null and not panneau.visible, "Panneau initialement caché")
	var touche := InputEventKey.new()
	touche.keycode = KEY_F10
	touche.pressed = true
	touche.ctrl_pressed = true
	touche.shift_pressed = true
	panneau._input(touche)
	verifier(panneau.visible, "Ctrl Maj F10 ouvre le panneau")
	panneau.hide()
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	tap.position = hud.get_node("Interface/Chrono").get_global_rect().get_center()
	for i in 5:
		panneau._input(tap)
	verifier(panneau.visible, "Cinq taps sur le chrono ouvrent le panneau")
	verifier(not admin.executer(-101, "inconnue"), "Catalogue fermé côté serveur")
	partie.hud = hud
	admin.annonce("Admin essai : commande")
	verifier(hud.fil.has("Admin essai : commande"), "Transparence dans le fil")
	partie.hud = null
	OS.set_environment("GOOGOOKART_ADMIN", ancien)
	hud.free()
	partie.free()
	print("Essai admin : %d échec(s)" % echecs)
	quit(0 if echecs == 0 else 1)
