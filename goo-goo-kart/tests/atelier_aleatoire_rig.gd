extends "res://tests/atelier_hmigo_carbo_aleatoire.gd"

var volume: Button


func _init() -> void:
	nom = "Aléatoire"
	hauteur_pilote = 1.46


func _ready() -> void:
	super()
	_espace()
	volume = _bouton("  V    Tête du GLB")
	volume.toggled.connect(_montrer_volume)


func _montrer_volume(actif: bool) -> void:
	for dessin in [$Pilote/Dessin, $Kart/Body/Driver/Pilote]:
		dessin.visible = not actif
		dessin.relief.visible = actif


func _unhandled_key_input(ev: InputEvent) -> void:
	super(ev)
	if ev.is_pressed() and not ev.is_echo() and ev.keycode == KEY_V:
		volume.button_pressed = not volume.button_pressed


func _process(delta: float) -> void:
	super(delta)
	$Pilote/Dessin.fige = is_zero_approx(lecteur.speed_scale)
	$Kart/Body/Driver/Pilote.fige = $Pilote/Dessin.fige
