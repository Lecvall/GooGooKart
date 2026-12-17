## La planche reste la référence pour les huit incarnations et les parasites.
## Le relief skinné exporté reste utilisable tel quel hors du jeu et dans l'atelier.
extends "res://karts/visual/modele_aleatoire.gd"

# Limites des silhouettes dans la rangée de repos de chaque personnage.
# Chaque point contient ligne, premier pixel et limite droite exclue.
const CONTOURS := [
	[Vector3i(34, 30, 65), Vector3i(38, 35, 61), Vector3i(42, 39, 57)],
	[Vector3i(22, 40, 74), Vector3i(28, 43, 74), Vector3i(34, 47, 71), Vector3i(39, 52, 68)],
	[Vector3i(34, 44, 71), Vector3i(37, 51, 71), Vector3i(41, 58, 69)],
	[Vector3i(20, 42, 71), Vector3i(24, 49, 71), Vector3i(29, 55, 71), Vector3i(36, 61, 69)],
	[Vector3i(28, 36, 59), Vector3i(33, 39, 58), Vector3i(38, 41, 55)],
	[Vector3i(29, 32, 60), Vector3i(34, 32, 55), Vector3i(41, 34, 45)],
	[Vector3i(30, 23, 49), Vector3i(34, 23, 46), Vector3i(38, 26, 42)],
	[Vector3i(34, 25, 48), Vector3i(40, 30, 46)],
]
const CENTRES := [48, 54, 53, 54, 48, 45, 42, 40]
const MENTONS := [39, 36, 37, 34, 35, 38, 35, 38]
static var _portraits: ImageTexture

@onready var squelette := pilote.find_child("Skeleton3D", true, false) as Skeleton3D
@onready var relief := squelette.get_node("Relief") as MeshInstance3D
@onready var os := squelette.find_bone("Tete")
var fige := false


static func _decouper(source: Image) -> ImageTexture:
	# La planche d'origine reste intacte. Une seule découpe pour tous les karts.
	var atlas := Image.create_empty(768, 1440, false, Image.FORMAT_RGBA8)
	for vue in 8:
		var contour: Array = CONTOURS[vue]
		for rang in 15:
			var pose := 0 if rang < 5 else (-1 if rang < 10 else 1)
			var phase := rang % 5
			for y in range(4, 43):
				# Même décalage par ligne que dans outils/aleatoire/preparer.py.
				var haut := minf(1, (68.0 - y) / 57.0)
				var dy := 2 * pose * sin(vue * PI / 4) + int(phase % 3 == 1)
				var ligne := y - roundi(dy * haut)
				var a := 0
				var b := 96
				if ligne > contour[-1].x:
					continue
				if ligne >= contour[0].x and (phase < 3 or y > 30):
					for i in range(1, contour.size()):
						var debut: Vector3i = contour[i - 1]
						var fin: Vector3i = contour[i]
						if ligne <= fin.x:
							var t := inverse_lerp(debut.x, fin.x, ligne)
							var dx := 5 * pose * cos(vue * PI / 4) + (phase % 3 - 1) * .9
							a = roundi(lerpf(debut.y, fin.y, t) + dx * haut)
							b = roundi(lerpf(debut.z, fin.z, t) + dx * haut)
							break
				var point := Vector2i(vue * 96 + a, rang * 96 + y)
				atlas.blit_rect(source, Rect2i(point, Vector2i(b - a, 1)), point)
	return ImageTexture.create_from_image(atlas)


func _ready() -> void:
	if _portraits == null:
		_portraits = _decouper($Avant.texture.get_image())
	$Avant.texture = _portraits
	super()
	relief.hide()
	_placer()


func _placer() -> void:
	# La rangée 39 du dessin passe par le pivot du cou. Les pixels restent
	# verticaux dans l'espace de la tête, y compris avec l'échelle de casque.
	var pivot := squelette.global_transform * squelette.get_bone_global_pose(os)
	global_transform = pivot * Transform3D(Basis(Vector3.UP, PI), Vector3(0, .217, 0))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_placer()
	super(0.0 if fige else delta)
	if fige:
		eclat = 0
	var face := faces[secteur]
	var ligne := face.frame_coords.y
	# Conserver le repérage 8 × 15 (également lu par outils/aleatoire).
	# Une fenêtre de 39 px sur les 96 de chaque case exclut le siège et les bras.
	face.region_enabled = true
	face.region_rect = Rect2(0, 4 + ligne * (96 - 39), 768, 39 * 15)
	# Le torse penche déjà par l'os Colonne. Retirer le déplacement du dessin.
	var signe := 0 if ligne < 5 else (-1 if ligne < 10 else 1)
	face.position = face.basis.z * .088
	face.offset = Vector2(48 - CENTRES[secteur], MENTONS[secteur] - 39)
	face.offset += Vector2(-4 * cos(secteur * PI / 4), 1.6 * sin(secteur * PI / 4)) * signe
