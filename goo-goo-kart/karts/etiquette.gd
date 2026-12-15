extends Node3D

const Pilotes := preload("res://karts/pilotes.gd")

# Le réseau et le tableau final conservent le pseudo intégral.
var text := ""
var prochaine_mesure := 0
var vie: Sprite3D
var fond_vie: Sprite3D
@onready var nom: Label3D = $Nom
@onready var fond: Sprite3D = $Fond

func _ready() -> void:
	if not visible or DisplayServer.get_name() == "headless":
		set_process(false)
		return
	var court := text + " · Fantôme" if get_parent() is Kart and get_parent().fantome else Pilotes.nom_affiche(text)
	var largeur_max := 280 if get_parent() is Kart and get_parent().fantome else 225
	# Label3D ne propose pas de troncature horizontale.
	while court.length() > 1 and nom.font.get_string_size(court,HORIZONTAL_ALIGNMENT_LEFT,-1,nom.font_size).x > largeur_max:
		court = court.trim_suffix("…").left(-1) + "…"
	nom.text = court
	var largeur := nom.font.get_string_size(court,HORIZONTAL_ALIGNMENT_LEFT,-1,nom.font_size).x
	fond.scale = Vector3(largeur+22,36,1)
	var kart := get_parent() as Kart
	if kart and not kart.en_course and int(str(kart.name)) != multiplayer.get_unique_id():
		# Deux petits quads sans ombre, mis à jour avec la mesure du pseudo à 10 Hz.
		fond_vie = _bande_vie(Vector2(164, 9), Color("#17342e"))
		vie = _bande_vie(Vector2(160, 5), Color("#84d85d"))
		vie.render_priority = 1
	_mesurer()

func _bande_vie(taille: Vector2, couleur: Color) -> Sprite3D:
	var bande := Sprite3D.new()
	bande.texture = fond.texture
	bande.pixel_size = .006
	bande.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bande.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bande.scale = Vector3(taille.x, taille.y, 1)
	bande.position.y = .19
	bande.modulate = couleur
	add_child(bande)
	return bande


func _process(_delta: float) -> void:
	var maintenant := Time.get_ticks_msec()
	if maintenant >= prochaine_mesure:
		prochaine_mesure = maintenant + 100
		_mesurer()

func _mesurer() -> void:
	var camera := get_viewport().get_camera_3d()
	var distance := global_position.distance_to(camera.global_position) if camera else 36.0
	var alpha := 1.0-smoothstep(18,35,distance)
	var kart := get_parent() as Kart
	if kart and kart.fantome:
		# Un fantôme entre la caméra et le joueur ne doit pas recouvrir la piste
		# avec une étiquette géante. Le départ commun (caméra à ~5 m) reste lisible.
		scale = Vector3.ONE * minf(1.0, distance / 5.0)
		alpha *= lerpf(0.12, 1.0, smoothstep(2.4, 4.5, distance))
	nom.visible = alpha > 0
	fond.visible = nom.visible
	nom.modulate.a = alpha
	nom.outline_modulate.a = alpha
	fond.modulate.a = .88*alpha
	if vie:
		var pv := clampf(float(kart.get_meta("pv_affiches", 100)) / 100, 0, 1)
		vie.visible = alpha > 0 and pv > 0 and not kart.en_course
		fond_vie.visible = vie.visible
		vie.scale.x = 160 * pv
		# L'offset reste dans le plan du billboard, même quand le kart tourne.
		vie.offset.x = (pv - 1) / maxf(.001, 2 * pv)
		vie.modulate = (Color("#eb6554") if pv <= .3 else Color("#edc85b") if pv <= .6 else Color("#84d85d"))
		vie.modulate.a = .85 * alpha
		fond_vie.modulate.a = .72 * alpha
