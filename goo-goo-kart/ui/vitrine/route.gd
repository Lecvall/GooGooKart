## Le circuit cartoon des menus : une route peinte, bordée d'arbres, de pneus et de champignons.
## Les bords sont sculptés comme les pilotes, en aplats cernés d'un trait épais.
extends "res://karts/visual/modele_sculpte.gd"

## Le décor se répète à cette longueur (voir `motif` dans vitrine_menu.tres).
const MOTIF := 12.0
const REPETITIONS := 6
const TEINTES := {"Tronc": "a8693a", "Feuille": "3f9d3a", "FeuilleClaire": "62c244", "Sapin": "2c8c5a",
	"Pneu": "474b5c", "Rouge": "ee4438", "Blanc": "fff6e0", "Orange": "ff8a1f", "Noir": "20242e",
	"Pied": "ffe2b8", "Ombre": "4d9c36"}

var bords: MeshInstance3D


func _sculpter(_tete: Node3D) -> void:
	# Côté lointain, en haut à droite de l'écran.
	_pneus(-3.75, 0.6)
	_buisson(-4.5, 2.2, 1.0)
	_arbre(-5.6, 3.6, 1.0)
	_champignon(-4.0, 4.9, 1.0)
	_panneau(-4.4, 7.4)
	_sapin(-6.3, 9.0, 1.0)
	_sapin(-7.6, 10.2, 1.3)
	_cone(-3.65, 9.4)
	_cone(-3.65, 10.1)
	_buisson(-5.0, 11.2, 0.8)
	_arbre(-9.5, 6.6, 1.2)
	# Côté proche, en bas à gauche : rien de haut, pour ne pas masquer le kart.
	_champignon(4.1, 1.5, 0.8)
	_pneus(3.8, 5.0)
	_buisson(4.8, 7.6, 0.8)
	_cone(3.7, 10.2)
	_fondre(self, TEINTES)
	bords = get_child(-1)


func _ready() -> void:
	var trait_noir := StandardMaterial3D.new()
	trait_noir.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trait_noir.albedo_color = Color("26303f")
	trait_noir.cull_mode = BaseMaterial3D.CULL_FRONT
	trait_noir.grow = true
	trait_noir.grow_amount = 0.025
	for i in bords.mesh.get_surface_count():
		var mat := bords.mesh.surface_get_material(i) as StandardMaterial3D
		if mat.resource_name == "Ombre":
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			continue
		# Deux tons francs ; la lumière du menu éclaircit, d'où la teinte assombrie.
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mat.albedo_color *= Color(0.82, 0.82, 0.82)
		mat.next_pass = trait_noir
	var affiche := _affiche()
	bords.add_child(affiche)
	bords.position.z = -MOTIF * REPETITIONS / 2.0
	for i in range(1, REPETITIONS):
		var copie := bords.duplicate()
		copie.position.z = bords.position.z + i * MOTIF
		add_child(copie)


## Le portrait de GooGoo sur le panneau du bord de piste.
func _affiche() -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Pas de preload : le portrait doit quitter la mémoire avec le menu.
	mat.albedo_texture = load("res://ui/vitrine/pilotes/googoo.webp")
	var carre := QuadMesh.new()
	carre.size = Vector2(1.05, 1.05)
	carre.material = mat
	var affiche := MeshInstance3D.new()
	affiche.mesh = carre
	affiche.transform = _face_camera(-4.4, 7.4) * Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 0.07))
	return affiche


func _face_camera(x: float, z: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(142)), Vector3(x, 0, z))


func _ombre(x: float, z: float, rayon: float) -> void:
	_bille("Ombre", Vector3(x, 0.012, z), Vector3(rayon, 0.006, rayon))


func _arbre(x: float, z: float, e: float) -> void:
	_ombre(x, z, 0.9 * e)
	_tronc("Tronc", Vector3(x, 0, z), Vector3(x, 1.0 * e, z), 0.2 * e, 0.13 * e)
	for b: Array in [[Vector3(0, 1.45, 0), 0.62], [Vector3(-0.35, 1.2, 0.35), 0.48], [Vector3(0.35, 1.2, -0.35), 0.48]]:
		_bille("Feuille", Vector3(x, 0, z) + b[0] * e, Vector3.ONE * b[1] * e)
	_bille("FeuilleClaire", Vector3(x, 1.85 * e, z), Vector3(0.45, 0.4, 0.45) * e)


func _sapin(x: float, z: float, e: float) -> void:
	_ombre(x, z, 0.65 * e)
	_tronc("Tronc", Vector3(x, 0, z), Vector3(x, 0.4 * e, z), 0.13 * e, 0.12 * e)
	for i in 3:
		_tronc("Sapin", Vector3(x, (0.3 + i * 0.42) * e, z), Vector3(x, (1.0 + i * 0.42) * e, z),
				(0.6 - i * 0.14) * e, 0.02)


func _buisson(x: float, z: float, e: float) -> void:
	_ombre(x, z, 0.65 * e)
	_bille("Feuille", Vector3(x, 0.22 * e, z + 0.28 * e), Vector3.ONE * 0.32 * e)
	_bille("Feuille", Vector3(x, 0.22 * e, z - 0.3 * e), Vector3.ONE * 0.3 * e)
	_bille("FeuilleClaire", Vector3(x, 0.34 * e, z), Vector3.ONE * 0.38 * e)


func _pneus(x: float, z: float) -> void:
	_ombre(x, z, 0.5)
	for i in 3:
		_tronc("Rouge" if i == 1 else "Pneu", Vector3(x, 0.02 + i * 0.22, z), Vector3(x, 0.2 + i * 0.22, z), 0.36, 0.36)
	_tronc("Noir", Vector3(x, 0.6, z), Vector3(x, 0.66, z), 0.18, 0.18)


func _cone(x: float, z: float) -> void:
	_ombre(x, z, 0.24)
	_tronc("Orange", Vector3(x, 0, z), Vector3(x, 0.05, z), 0.2, 0.2)
	_tronc("Orange", Vector3(x, 0.05, z), Vector3(x, 0.22, z), 0.145, 0.1)
	_tronc("Blanc", Vector3(x, 0.22, z), Vector3(x, 0.33, z), 0.1, 0.07)
	_tronc("Orange", Vector3(x, 0.33, z), Vector3(x, 0.47, z), 0.07, 0.03)


## Un champignon qui regarde passer les karts.
func _champignon(x: float, z: float, e: float) -> void:
	var pose := _face_camera(x, z) * Transform3D(Basis.from_scale(Vector3.ONE * e), Vector3.ZERO)
	_ombre(x, z, 0.42 * e)
	_tronc("Pied", Vector3.ZERO, Vector3(0, 0.36, 0), 0.2, 0.16, pose)
	_bille("Rouge", Vector3(0, 0.46, 0), Vector3(0.42, 0.27, 0.42), pose)
	for pois: Vector3 in [Vector3(0, 0.66, 0.2), Vector3(-0.27, 0.56, 0.2), Vector3(0.27, 0.55, 0.22)]:
		_bille("Blanc", pois, Vector3(0.08, 0.06, 0.06), pose)
	for cote: float in [-1.0, 1.0]:
		_bille("Noir", Vector3(cote * 0.07, 0.2, 0.18), Vector3(0.028, 0.055, 0.02), pose)


func _panneau(x: float, z: float) -> void:
	var pose := _face_camera(x, z)
	_ombre(x, z, 0.6)
	for cote: float in [-1.0, 1.0]:
		_tronc("Tronc", Vector3(cote * 0.42, 0, 0), Vector3(cote * 0.42, 0.7, 0), 0.06, 0.06, pose)
	var cadre := BoxMesh.new()
	cadre.size = Vector3(1.25, 1.25, 0.12)
	_ajouter("Tronc", cadre, pose * Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 0)))
