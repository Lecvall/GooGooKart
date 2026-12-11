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
	"objet": [KEY_E, KEY_CTRL],
	"retour": [KEY_R],
	"tableau_scores": [KEY_TAB],
	"quitter": [KEY_ESCAPE],
}

# Manette Xbox. Back et Select désignent le même bouton.
const BOUTONS := {
	"accelerer": [JOY_BUTTON_A],
	"freiner": [JOY_BUTTON_B, JOY_BUTTON_X],
	"deraper": [JOY_BUTTON_RIGHT_SHOULDER],
	"googoo_time": [JOY_BUTTON_Y],
	"objet": [JOY_BUTTON_LEFT_SHOULDER],
	"retour": [JOY_BUTTON_RIGHT_STICK],
	"tableau_scores": [JOY_BUTTON_BACK],
	"quitter": [JOY_BUTTON_START],
}


func _ready() -> void:
	for action in CLAVIER:
		var nom := String(action) if action == "googoo_time" else "p1_" + String(action)
		if InputMap.has_action(nom):
			continue
		InputMap.add_action(nom, 0.2)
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


func _axe(nom: String, axe: JoyAxis, sens: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axe
	ev.axis_value = sens
	ev.device = -1
	InputMap.action_add_event(nom, ev)
