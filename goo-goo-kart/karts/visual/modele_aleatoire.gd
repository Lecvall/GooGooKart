extends Node3D

const NOMS_FACES := [&"Avant", &"AvantDroite", &"Droite", &"ArriereDroite",
		&"Arriere", &"ArriereGauche", &"Gauche", &"AvantGauche"]

const RESPIRATION := [0, 1, 2, 1]
# Chaque case dure 80 ms. Les zéros laissent respirer le dessin entre trois salves.
const BROUILLAGE := [
	0, 0, 0, 0, 0, 3, 3, 4, 3, 0, 0, 0,
	0, 0, 0, 0, 4, 3, 3, 0, 0, 0, 0, 0,
	0, 3, 4, 4, 0, 3, 3, 0, 0, 0, 0, 0,
]
const PAS := 0.08

@onready var pilote := get_parent_node_3d()
@onready var faces: Array[Sprite3D] = [$Avant]
var a_pied := false:
	set(valeur):
		a_pied = valeur
		if valeur:
			var avant := get_node("Avant") as Sprite3D
			avant.vframes = 1
			avant.region_enabled = true
			avant.region_rect = Rect2(0, 4, 768, 39)
			avant.pixel_size = .013
var temps := 0.0
var secteur := 0
var eclat := 0.0


func _ready() -> void:
	# Les huit plans partagent leur centre sur le siège. Leurs normales restent
	# solidaires du kart : -Z pour l'avant, +X pour la droite.
	faces[0].billboard = BaseMaterial3D.BILLBOARD_DISABLED
	faces[0].rotation.y = PI
	for i in range(1, NOMS_FACES.size()):
		var face := faces[0].duplicate() as Sprite3D
		face.name = NOMS_FACES[i]
		face.rotation.y = PI - i * PI / 4
		face.frame_coords = Vector2i(i, 0)
		face.hide()
		add_child(face)
		faces.append(face)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var vue := camera.global_position - global_position
	if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		vue = camera.global_basis.z
	var direction := global_basis.orthonormalized().inverse() * vue
	if Vector2(direction.x, direction.z).length_squared() > 0.000001:
		var nouveau := posmod(roundi(atan2(direction.x, -direction.z) / (PI / 4)), 8)
		if nouveau != secteur:
			faces[secteur].hide()
			secteur = nouveau
			faces[secteur].show()
			eclat = PAS

	var virage := signi(roundi(pilote.rotation.z / deg_to_rad(10.0)))
	var pose := 1 if virage < 0 else (2 if virage > 0 else 0)
	temps = fmod(temps + delta, PAS * BROUILLAGE.size())
	var phase: int = BROUILLAGE[int(temps / PAS)]
	if eclat > 0.0:
		phase = 3
		eclat = maxf(0.0, eclat - delta)
	elif phase == 0:
		phase = RESPIRATION[int(temps * 5) % 4]
	if a_pied:
		# Conserver les huit têtes et leur brouillage, sans le siège ni les bras.
		faces[secteur].region_rect = Rect2(0, 4 + 96 * phase, 768, 39)
	else:
		faces[secteur].frame_coords = Vector2i(secteur, pose * 5 + phase)
