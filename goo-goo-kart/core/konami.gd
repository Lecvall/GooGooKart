## Autoload, easter egg : ↑ ↑ ↓ ↓ ← → ← → B A (ou la croix puis Ⓑ Ⓐ à la manette)
## fait surgir le Vénérarbre en plein écran avec un grand coup grave pendant 5 s.
## Marche partout : menus, partie, pause. Les touches gardent leur effet normal.
## En partie, la musique de l'arène laisse aussi la place à ui/musique/konami.ogg jusqu'à la sortie.
extends Node

const DUREE := 5.0
const IMAGE := preload("res://effets/venerarbre_konami.webp")
const SON := preload("res://sons/surprise.ogg")

# Flèches en touches physiques, B et A selon ce qui est écrit dessus (AZERTY comme QWERTY).
const CODE := [&"haut", &"haut", &"bas", &"bas", &"gauche", &"droite", &"gauche", &"droite", &"b", &"a"]
const TOUCHES := {KEY_UP: &"haut", KEY_DOWN: &"bas", KEY_LEFT: &"gauche", KEY_RIGHT: &"droite"}
const LETTRES := {KEY_B: &"b", KEY_A: &"a"}
const BOUTONS := {
	JOY_BUTTON_DPAD_UP: &"haut", JOY_BUTTON_DPAD_DOWN: &"bas",
	JOY_BUTTON_DPAD_LEFT: &"gauche", JOY_BUTTON_DPAD_RIGHT: &"droite",
	JOY_BUTTON_B: &"b", JOY_BUTTON_A: &"a",
}

var _avance := 0
var _calque: CanvasLayer
var _lecteur: AudioStreamPlayer
var _minuteur: SceneTreeTimer


func _ready() -> void:
	if OS.has_feature("dedicated_server") or DisplayServer.get_name() == "headless":
		set_process_input(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_calque = CanvasLayer.new()
	_calque.layer = 128
	_calque.visible = false
	add_child(_calque)
	var fond := ColorRect.new()
	fond.color = Color.BLACK
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_calque.add_child(fond)
	var visage := TextureRect.new()
	visage.texture = IMAGE
	visage.set_anchors_preset(Control.PRESET_FULL_RECT)
	visage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	visage.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_calque.add_child(visage)
	_lecteur = AudioStreamPlayer.new()
	_lecteur.bus = "Sons"
	_lecteur.stream = SON
	add_child(_lecteur)


func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var entree: StringName = &""
	if event is InputEventKey:
		entree = TOUCHES.get(event.physical_keycode, LETTRES.get(event.keycode, &""))
	elif event is InputEventJoypadButton:
		entree = BOUTONS.get(event.button_index, &"")
	else:
		return
	if entree == CODE[_avance]:
		_avance += 1
	else:
		# Un « haut » de trop peut être le début d'un nouvel essai : ↑ ↑ ↑ ↓ … compte encore.
		_avance = (2 if _avance == 2 else 1) if entree == CODE[0] else 0
	if _avance == CODE.size():
		_avance = 0
		_surgir()


func _surgir() -> void:
	_calque.visible = true
	_lecteur.play()
	var partie := get_tree().get_first_node_in_group("partie")
	if partie:
		partie.lancer_musique_konami()
	_minuteur = get_tree().create_timer(DUREE, true, false, true)
	var ce_minuteur := _minuteur
	await ce_minuteur.timeout
	# Refaire le code pendant l'apparition relance les 5 s.
	if ce_minuteur == _minuteur:
		_calque.visible = false
		_lecteur.stop()
