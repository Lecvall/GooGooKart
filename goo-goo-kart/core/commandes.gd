## Autoload : crée les actions p1 absentes de project.godot.
extends Node

# Touches physiques : WASD en QWERTY = ZQSD en AZERTY.
const CLAVIER := {
	"accelerer": [KEY_W, KEY_UP],
	"freiner": [KEY_S, KEY_DOWN],
	"gauche": [KEY_A, KEY_LEFT],
	"droite": [KEY_D, KEY_RIGHT],
	"deraper": [KEY_SPACE, KEY_SHIFT],
	"googoo_time": [KEY_F],
	"venerarbre": [KEY_V],
	"objet": [KEY_E, KEY_CTRL],
	"retour": [KEY_R],
	"vue_arriere": [KEY_C],
	"klaxon": [KEY_T],
	# Flèche bas : aussi un frein, sans gêner ceux qui conduisent en ZQSD.
	"viser_arriere": [KEY_DOWN],
	"tableau_scores": [KEY_TAB],
	"quitter": [KEY_ESCAPE],
}

# Manette Xbox. Back et Select désignent le même bouton.
const BOUTONS := {
	"accelerer": [JOY_BUTTON_A],
	"freiner": [JOY_BUTTON_B, JOY_BUTTON_X],
	"deraper": [JOY_BUTTON_RIGHT_SHOULDER],
	"googoo_time": [JOY_BUTTON_Y],
	"venerarbre": [JOY_BUTTON_LEFT_STICK],
	"objet": [JOY_BUTTON_LEFT_SHOULDER],
	"retour": [JOY_BUTTON_DPAD_DOWN],
	"vue_arriere": [JOY_BUTTON_RIGHT_STICK],
	"klaxon": [JOY_BUTTON_DPAD_UP],
	"tableau_scores": [JOY_BUTTON_BACK],
	"quitter": [JOY_BUTTON_START],
}

const NOMS_TOUCHES := {
	KEY_SPACE: "Espace", KEY_ENTER: "Entrée", KEY_SHIFT: "Maj", KEY_BACKSPACE: "Retour",
	KEY_UP: "Haut", KEY_DOWN: "Bas", KEY_LEFT: "Gauche", KEY_RIGHT: "Droite",
}
const NOMS_BOUTONS := {
	JOY_BUTTON_A: "Ⓐ", JOY_BUTTON_B: "Ⓑ", JOY_BUTTON_X: "Ⓧ", JOY_BUTTON_Y: "Ⓨ",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_DPAD_UP: "✚ haut", JOY_BUTTON_DPAD_DOWN: "✚ bas",
	JOY_BUTTON_DPAD_LEFT: "✚ gauche", JOY_BUTTON_DPAD_RIGHT: "✚ droite",
}


func _ready() -> void:
	for action in CLAVIER:
		var nom := nom_action(action)
		if InputMap.has_action(nom):
			continue
		# Le stick droit doit être bien poussé pour viser derrière.
		InputMap.add_action(nom, 0.5 if action == "viser_arriere" else 0.2)
		for touche in CLAVIER[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = touche
			InputMap.action_add_event(nom, ev)
		for bouton in BOUTONS.get(action, []):
			var evb := InputEventJoypadButton.new()
			evb.button_index = bouton
			evb.device = -1
			InputMap.action_add_event(nom, evb)
		match action:
			"accelerer":
				_axe(nom, JOY_AXIS_TRIGGER_RIGHT, 1.0)
			"freiner":
				_axe(nom, JOY_AXIS_TRIGGER_LEFT, 1.0)
			"gauche":
				_axe(nom, JOY_AXIS_LEFT_X, -1.0)
			"droite":
				_axe(nom, JOY_AXIS_LEFT_X, 1.0)
			"viser_arriere":
				_axe(nom, JOY_AXIS_RIGHT_Y, 1.0)

	# Limiter la somme des lecteurs, y compris les bruitages et la musique.
	var limiteur := AudioEffectHardLimiter.new()
	limiteur.ceiling_db = -3.5
	AudioServer.add_bus_effect(0, limiteur)
	charger_reglages()
	if DisplayServer.get_name() != "headless":
		get_tree().node_added.connect(func(noeud: Node):
			if noeud is GPUParticles3D or noeud is CPUParticles3D:
				# Après le réglage de l’émetteur par son créateur (nombre, one_shot…).
				_regler_particules.call_deferred(noeud))

func _axe(nom: String, axe: JoyAxis, sens: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axe
	ev.axis_value = sens
	ev.device = -1
	InputMap.action_add_event(nom, ev)


func nom_action(action: String) -> String:
	return action if action == "googoo_time" else "p1_" + action


## Remplace les touches (ou les boutons de manette) de l’action par l’entrée reçue,
## en la retirant aux autres actions. Enregistre les commandes dans les préférences.
func changer(action: String, recu: InputEvent) -> void:
	var clavier := recu is InputEventKey
	var ev: InputEvent
	if clavier:
		ev = InputEventKey.new()
		ev.physical_keycode = recu.physical_keycode
		# Sert seulement à l’affichage : la touche physique suffit à reconnaître l’appui.
		ev.key_label = recu.key_label if recu.key_label else recu.keycode
	elif recu is InputEventJoypadButton:
		ev = InputEventJoypadButton.new()
		ev.button_index = recu.button_index
	else:
		ev = InputEventJoypadMotion.new()
		ev.axis = recu.axis
		ev.axis_value = signf(recu.axis_value)
	ev.device = -1
	for autre: String in CLAVIER:
		for ancien in InputMap.action_get_events(nom_action(autre)):
			if ancien.is_match(ev) or (autre == action and (ancien is InputEventKey) == clavier):
				InputMap.action_erase_event(nom_action(autre), ancien)
	InputMap.action_add_event(nom_action(action), ev)
	sauver_reglages()


## « Z · Haut · Ⓐ · RT », ou « — » si l’action n’a plus de touche.
func texte(action: String) -> String:
	var noms: Array[String] = []
	for ev in InputMap.action_get_events(nom_action(action)):
		if ev is InputEventKey:
			noms.append(_nom_touche(ev))
		elif ev is InputEventJoypadButton:
			noms.append(NOMS_BOUTONS.get(ev.button_index, "Bouton %d" % ev.button_index))
		elif ev.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			noms.append("LT" if ev.axis == JOY_AXIS_TRIGGER_LEFT else "RT")
		else:
			var sens := ["gauche", "droite"] if ev.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X] else ["haut", "bas"]
			var stick := "Stick droit " if ev.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y] else "Stick "
			noms.append(stick + sens[int(ev.axis_value > 0)])
	return "   ·   ".join(noms) if noms else "—"


func _nom_touche(ev: InputEventKey) -> String:
	var touche: Key = ev.key_label
	if not touche:
		touche = ev.physical_keycode
		if not OS.has_feature("web") and DisplayServer.get_name() != "headless":
			touche = DisplayServer.keyboard_get_keycode_from_physical(touche)
		elif OS.get_locale_language() == "fr":
			# Le navigateur ne donne pas la disposition : en français, on suppose AZERTY.
			touche = {KEY_W: KEY_Z, KEY_A: KEY_Q}.get(touche, touche)
	return NOMS_TOUCHES.get(touche, OS.get_keycode_string(touche))

const FICHIER := "user://reglages.cfg"
## Multiplicateur de la visée souris à pied (menu pause), 1 = réglage d'origine.
var sensibilite_souris := 1.0
var souris_sans_verrou := false
var aide_visee := true
## Qualité graphique imposée : -1 = automatique, sinon niveau de core/qualite_adaptative.gd.
var qualite := -1
## Images par seconde au plus, 0 = sans limite.
var images_max := 0
const QUALITES := ["Automatique", "Élevée", "Moyenne", "Basse", "Très basse", "Minimale"]
const DETAILS_QUALITES := ["Baisse les ombres puis la définition seulement si le jeu ralentit.",
	"Rendu complet, sans jamais baisser.", "Ombres simplifiées.", "Sans ombres.",
	"Sans ombres, image 3D à 75 %.", "Sans ombres, image 3D à 50 %."]
## 0 = toutes, 1 = réduites de moitié, 2 = aucune (sauf celles qui renseignent le jeu).
var particules := 0
const PARTICULES := ["Toutes", "Réduites", "Aucune"]
## Filtre drôle sur le monde du jeu (core/filtre.gdshaderinc), jamais sur l’interface ; 0 = aucun.
var filtre := 0
const FILTRES := ["Aucun", "Négatif", "Noir et blanc", "Vieux film", "Arc-en-ciel", "Pixels",
	"Mal de mer", "Thermique", "Rétro vert"]
signal filtre_change
signal effets_vitesse_changes
enum EffetsVitesse { DESACTIVES, LEGERS, NORMAUX }
var effets_vitesse := EffetsVitesse.NORMAUX:
	set(niveau):
		if effets_vitesse != niveau:
			effets_vitesse = niveau
			effets_vitesse_changes.emit()
const EFFETS_VITESSE := ["Désactivés", "Légers", "Normaux"]
const DETAILS_PARTICULES := ["Fumées, flammes et étincelles au complet.", "Moitié moins d’effets.",
	"Seuls le dérapage et le feu de Lawin restent, réduits."]
const LIMITES := [0, 60, 30]
signal graphismes_changes

const VOLUMES := {"Master": "Volume général", "Sons": "Bruitages", "Musique": "Musique", "Voix": "Voix"}
## Les 32 prises de sons/voix sont facultatives, indépendamment de leur volume.
signal voix_enregistrees_changees
var voix_enregistrees := false:
	set(active):
		voix_enregistrees = active
		var bus := AudioServer.get_bus_index("Voix")
		if bus >= 0:
			AudioServer.set_bus_mute(bus, not active)
		voix_enregistrees_changees.emit()

func charger_reglages() -> void:
	for bus in VOLUMES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var cfg := ConfigFile.new()
	if OS.has_feature("web"):
		var visee := JavaScriptBridge.get_interface("ggkVisee")
		souris_sans_verrou = visee != null and visee.precisionParDefaut
	var chargement := cfg.load(FICHIER)
	# Même une ancienne configuration avec Voix à 100 % reste sans enregistrements.
	voix_enregistrees = cfg.get_value("audio", "voix_enregistrees", false)
	if chargement != OK:
		return
	for bus in VOLUMES:
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), cfg.get_value("audio", bus, 1.0))
	aide_visee = cfg.get_value("venerarbre", "aide_visee", true)
	sensibilite_souris = clampf(float(cfg.get_value("souris", "sensibilite", 1.0)), .25, 3.0)
	souris_sans_verrou = cfg.get_value("souris", "sans_verrou", souris_sans_verrou)
	qualite = clampi(int(cfg.get_value("graphismes", "qualite", -1)), -1, QUALITES.size() - 2)
	particules = clampi(int(cfg.get_value("graphismes", "particules", 0)), 0, PARTICULES.size() - 1)
	# Les anciens réglages n’avaient que le négatif.
	filtre = 1 if cfg.get_value("graphismes", "negatif", false) else 0
	filtre = clampi(int(cfg.get_value("graphismes", "filtre", filtre)), 0, FILTRES.size() - 1)
	effets_vitesse = clampi(int(cfg.get_value("graphismes", "effets_vitesse", EffetsVitesse.NORMAUX)),
		EffetsVitesse.DESACTIVES, EffetsVitesse.NORMAUX) as EffetsVitesse
	images_max = int(cfg.get_value("graphismes", "images_max", 0))
	if images_max not in LIMITES:
		images_max = 0
	_appliquer_limite()
	for action in CLAVIER:
		var nom := nom_action(action)
		if cfg.has_section_key("commandes", nom):
			InputMap.action_erase_events(nom)
			for ev in cfg.get_value("commandes", nom):
				InputMap.action_add_event(nom, ev)
	if not cfg.has_section_key("commandes", "p1_vue_arriere"):
		_ajouter_vue_arriere_aux_anciens_reglages()


func _ajouter_vue_arriere_aux_anciens_reglages() -> void:
	var bas := InputEventJoypadButton.new()
	bas.button_index = JOY_BUTTON_DPAD_DOWN
	bas.device = -1
	# Libère l’ancien R3 de replacement si la croix est disponible.
	for ev in InputMap.action_get_events("p1_vue_arriere"):
		var action := _action_utilisant(ev)
		if action == "p1_retour" and ev is InputEventJoypadButton and _action_utilisant(bas).is_empty():
			InputMap.action_erase_event(action, ev)
			InputMap.action_add_event(action, bas)
		elif not action.is_empty():
			InputMap.action_erase_event("p1_vue_arriere", ev)


func _action_utilisant(entree: InputEvent) -> String:
	for action in CLAVIER:
		var nom := nom_action(action)
		if nom != "p1_vue_arriere" and InputMap.action_has_event(nom, entree):
			return nom
	return ""

func sauver_reglages() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "voix_enregistrees", voix_enregistrees)
	for bus in VOLUMES:
		cfg.set_value("audio", bus, AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(bus)))
	cfg.set_value("venerarbre", "aide_visee", aide_visee)
	cfg.set_value("souris", "sensibilite", sensibilite_souris)
	cfg.set_value("souris", "sans_verrou", souris_sans_verrou)
	cfg.set_value("graphismes", "qualite", qualite)
	cfg.set_value("graphismes", "images_max", images_max)
	cfg.set_value("graphismes", "particules", particules)
	cfg.set_value("graphismes", "filtre", filtre)
	cfg.set_value("graphismes", "effets_vitesse", effets_vitesse)
	for action in CLAVIER:
		var nom := nom_action(action)
		cfg.set_value("commandes", nom, InputMap.action_get_events(nom))
	if cfg.save(FICHIER) != OK:
		push_warning("Impossible de sauvegarder les réglages")
	# Godot synchronise automatiquement les écritures user:// vers IndexedDB sur le web.


## Les menus d'options avancent d'un cran (pas = -1 ou 1, 0 pour lire) et affichent le texte rendu.
func changer_voix_enregistrees(pas: int) -> String:
	if pas != 0:
		voix_enregistrees = not voix_enregistrees
		sauver_reglages()
	return "Activées" if voix_enregistrees else "Désactivées"


func changer_aide_visee(pas: int) -> String:
	if pas != 0:
		aide_visee = not aide_visee
		sauver_reglages()
	return "Activée" if aide_visee else "Désactivée"

func changer_qualite(pas: int) -> String:
	if pas:
		qualite = clampi(qualite + pas, -1, QUALITES.size() - 2)
		sauver_reglages()
		graphismes_changes.emit()
	return QUALITES[qualite + 1]

func changer_limite(pas: int) -> String:
	if pas:
		images_max = LIMITES[clampi(LIMITES.find(images_max) + pas, 0, LIMITES.size() - 1)]
		_appliquer_limite()
		sauver_reglages()
		graphismes_changes.emit()
	return "Aucune" if images_max == 0 else "%d images/s" % images_max

func changer_particules(pas: int) -> String:
	if pas:
		particules = clampi(particules + pas, 0, PARTICULES.size() - 1)
		sauver_reglages()
		for type in ["GPUParticles3D", "CPUParticles3D"]:
			for noeud in get_tree().root.find_children("*", type, true, false):
				_regler_particules(noeud)
	return PARTICULES[particules]

func changer_effets_vitesse(pas: int) -> String:
	var niveau := clampi(effets_vitesse + pas, EffetsVitesse.DESACTIVES, EffetsVitesse.NORMAUX)
	if niveau != effets_vitesse:
		effets_vitesse = niveau as EffetsVitesse
		sauver_reglages()
	return EFFETS_VITESSE[effets_vitesse]

func changer_filtre(pas: int) -> String:
	if pas:
		filtre = clampi(filtre + pas, 0, FILTRES.size() - 1)
		sauver_reglages()
		filtre_change.emit()
	return FILTRES[filtre]

## Les émetteurs marqués « indispensable » renseignent le jeu : jamais masqués, au pire réduits.
## Sans type : l’émetteur a pu être libéré avant cet appel différé.
func _regler_particules(p) -> void:
	if not is_instance_valid(p) or (particules == 0 and not p.has_meta("particules_origine")):
		return
	var niveau := mini(particules, 1) if p.has_meta("indispensable") else particules
	if not p.has_meta("particules_origine"):
		p.set_meta("particules_origine", p.amount)
	var origine: int = p.get_meta("particules_origine")
	var nombre: int = [origine, maxi(1, ceili(origine / 2.0)), 1][niveau]
	if p.amount != nombre:
		p.amount = nombre
	if niveau == 2:
		p.set_meta("particules_masquees", true)
		p.hide()
	elif p.has_meta("particules_masquees"):
		p.remove_meta("particules_masquees")
		p.show()

func _appliquer_limite() -> void:
	# Le serveur garde sa cadence, quels que soient les réglages du poste.
	if DisplayServer.get_name() != "headless" and "--serveur" not in OS.get_cmdline_user_args():
		Engine.max_fps = images_max
