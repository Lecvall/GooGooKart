extends Node3D

const Pilotes := preload("res://karts/pilotes.gd")

# Le réseau et le tableau final conservent le pseudo intégral.
var text := ""
var prochaine_mesure := 0
@onready var nom: Label3D = $Nom
@onready var fond: Sprite3D = $Fond

func _ready() -> void:
	if not visible or DisplayServer.get_name() == "headless":
		set_process(false)
		return
	var court := Pilotes.nom_affiche(text)
	# Label3D ne propose pas de troncature horizontale.
	while court.length() > 1 and nom.font.get_string_size(court,HORIZONTAL_ALIGNMENT_LEFT,-1,nom.font_size).x > 225:
		court = court.trim_suffix("…").left(-1) + "…"
	nom.text = court
	var largeur := nom.font.get_string_size(court,HORIZONTAL_ALIGNMENT_LEFT,-1,nom.font_size).x
	fond.scale = Vector3(largeur+22,36,1)
	_mesurer()


func _process(_delta: float) -> void:
	var maintenant := Time.get_ticks_msec()
	if maintenant >= prochaine_mesure:
		prochaine_mesure = maintenant + 100
		_mesurer()

func _mesurer() -> void:
	var camera := get_viewport().get_camera_3d()
	var distance := global_position.distance_to(camera.global_position) if camera else 36.0
	var alpha := 1.0-smoothstep(18,35,distance)
	nom.visible = alpha > 0
	fond.visible = nom.visible
	nom.modulate.a = alpha
	nom.outline_modulate.a = alpha
	fond.modulate.a = .88*alpha
