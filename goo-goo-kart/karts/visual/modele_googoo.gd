## GooGoo au volant : tête grise en œuf, casquette verte, t-shirt jaune et jet de vomi.
extends "res://karts/visual/modele_sculpte.gd"

## Les noms restent distincts de ceux du kart : le skin ne doit pas les recolorer.
const TEINTES := {"Tete": "c3c5c9", "Corps": "dfe1e6", "Oeil": "f2f2f4", "Noir": "121214",
	"Casquette": "35a03c", "Blanc": "ffffff", "Maillot": "f5c518", "Col": "d9a90d",
	"Chaussure": "b5702c", "Gorge": "14461a", "Vomi": "4cc93a"}
const RUGOSITES := {"Vomi": 0.2, "Oeil": 0.35, "Noir": 0.25}


func _palette() -> bool:
	return true


func _sculpter(tete: Node3D) -> void:
	_buste()
	_fondre(self, TEINTES, RUGOSITES)
	_visage()
	_casquette()
	_vomi()
	_fondre(tete, TEINTES, RUGOSITES)


func _buste() -> void:
	# T-shirt un peu évasé, col rond et cou.
	var maillot := Transform3D(Basis.from_scale(Vector3(1, 1, 0.85)), Vector3.ZERO)
	_bille("Corps", Vector3(0, 0.03, 0), Vector3(0.18, 0.09, 0.16))
	_tronc("Maillot", Vector3(0, 0.05, 0), Vector3(0, 0.31, 0), 0.195, 0.16, maillot)
	_bille("Maillot", Vector3(0, 0.31, 0), Vector3(0.16, 0.085, 0.136))
	_tronc("Col", Vector3(0, 0.36, 0), Vector3(0, 0.39, 0), 0.105, 0.085)
	_tronc("Tete", Vector3(0, 0.34, 0), Vector3(0, 0.44, 0), 0.075, 0.07)

	for cote: float in [-1.0, 1.0]:
		# Manche courte, puis bras tout fin jusqu'au volant.
		var epaule := Vector3(cote * 0.135, 0.315, 0)
		var coude := Vector3(cote * 0.275, 0.15, -0.07)
		var poignet := Vector3(cote * 0.175, 0.19, -0.2)
		_bille("Maillot", epaule, Vector3.ONE * 0.075)
		_tronc("Maillot", epaule, epaule.lerp(coude, 0.5), 0.075, 0.08)
		_tronc("Col", epaule.lerp(coude, 0.49), epaule.lerp(coude, 0.51), 0.081, 0.081)
		_membre("Corps", epaule, coude, 0.046, 0.042)
		_membre("Corps", coude, poignet, 0.042, 0.04)
		# Main refermée sur le volant.
		var main := Vector3(cote * 0.145, 0.21, -0.26)
		_bille("Corps", main, Vector3(0.06, 0.06, 0.065))
		for i in 4:
			_bille("Corps", main + Vector3(-cote * 0.035, 0.045 - i * 0.028, -0.045 + i * 0.01),
					Vector3(0.042, 0.018, 0.026))
		_bille("Corps", main + Vector3(-cote * 0.04, 0.055, 0.03), Vector3(0.022, 0.03, 0.022))
		# Jambes blanches, grosses chaussures dressées, semelle vers l'avant.
		var genou := Vector3(cote * 0.2, 0.12, -0.27)
		var pied := Vector3(cote * 0.2, 0.06, -0.5)
		_membre("Corps", Vector3(cote * 0.1, 0.04, -0.04), genou, 0.08, 0.07)
		_membre("Corps", genou, pied, 0.07, 0.055)
		_bille("Chaussure", pied + Vector3(0, -0.04, -0.06), Vector3(0.09, 0.07, 0.095))
		_tronc("Chaussure", pied + Vector3(0, -0.04, -0.06), pied + Vector3(0, 0.06, -0.06), 0.09, 0.088)
		_bille("Chaussure", pied + Vector3(0, 0.06, -0.06), Vector3(0.088, 0.075, 0.09))
		_tronc("Blanc", pied + Vector3(0, -0.02, -0.06), pied + Vector3(0, 0.005, -0.06), 0.094, 0.094)


func _visage() -> void:
	_oeuf()
	for cote: float in [-1.0, 1.0]:
		# Gros yeux globuleux, qui se touchent presque, sous une paupière qui les coiffe par l'arrière.
		var oeil := Vector3(cote * 0.103, 0.285, -0.17)
		_bille("Oeil", oeil, Vector3(0.101, 0.104, 0.095))
		var paupiere := Basis(Vector3.RIGHT, deg_to_rad(62)) * Basis.from_scale(Vector3(0.109, 0.11, 0.112))
		_dome("Tete", Transform3D(paupiere, oeil))
		_bille("Noir", oeil + Vector3(-cote * 0.012, -0.002, -0.088), Vector3(0.031, 0.046, 0.014))
		_bille("Blanc", oeil + Vector3(-cote * 0.012 + 0.009, 0.019, -0.1), Vector3(0.007, 0.009, 0.004))
	# Bouche grande ouverte, bourrelet de lèvres.
	var levres := TorusMesh.new()
	levres.inner_radius = 0.75
	levres.outer_radius = 1.2
	levres.rings = 20
	levres.ring_segments = 8
	var debout := Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(0.088, 0.08, 0.06))
	_ajouter("Tete", levres, Transform3D(Basis(Vector3.RIGHT, -0.12) * debout, Vector3(0, 0.11, -0.215)))
	_bille("Gorge", Vector3(0, 0.11, -0.2), Vector3(0.085, 0.055, 0.03))


## Le crâne : une bille dont le bas se resserre vers le menton.
func _oeuf() -> void:
	_bille("Tete", Vector3.ZERO, Vector3.ONE)
	var sommets: PackedVector3Array = _lots["Tete"][0]
	var normales: PackedVector3Array = _lots["Tete"][1]
	for i in sommets.size():
		var p := sommets[i]
		# Des flancs droits : l'œuf tire vers le cylindre arrondi.
		var rond := maxf(Vector2(p.x, p.z).length(), 0.001)
		var largeur := pow(rond, 0.62) / rond * lerpf(0.212, 0.232, p.y * 0.5 + 0.5)
		sommets[i] = Vector3(p.x * largeur, 0.24 + p.y * 0.265, p.z * largeur)
		var n := normales[i]
		normales[i] = Vector3(n.x / 0.23, n.y / 0.265, n.z / 0.23).normalized()
	_lots["Tete"][0] = sommets
	_lots["Tete"][1] = normales


func _casquette() -> void:
	# Enfoncée sur la nuque, relevée devant.
	var pose := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(11)), Vector3(0, 0.375, 0.005))
	_dome("Casquette", pose * Transform3D(Basis.from_scale(Vector3(0.252, 0.25, 0.265)), Vector3.ZERO))
	_tronc("Casquette", Vector3(0, -0.025, 0), Vector3(0, 0.0, 0), 0.25, 0.252,
			pose * Transform3D(Basis.from_scale(Vector3(1, 1, 1.05)), Vector3.ZERO))
	_bille("Casquette", Vector3(0, 0.251, 0), Vector3(0.025, 0.012, 0.025), pose)

	# Visière : un disque aplati, cintré vers le bas sur les côtés.
	var debut: int = _lots["Casquette"][0].size()
	_bille("Casquette", Vector3.ZERO, Vector3(0.262, 0.024, 0.3))
	var sommets: PackedVector3Array = _lots["Casquette"][0]
	var normales: PackedVector3Array = _lots["Casquette"][1]
	var base := pose * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-9)), Vector3(0, 0.03, -0.23))
	for i in range(debut, sommets.size()):
		var p := sommets[i]
		var n := normales[i]
		normales[i] = (base.basis * Vector3(n.x + 2.2 * p.x * n.y, n.y, n.z)).normalized()
		sommets[i] = base * Vector3(p.x, p.y - 1.1 * p.x * p.x, p.z)
	_lots["Casquette"][0] = sommets
	_lots["Casquette"][1] = normales

	# Médaillon blanc frappé d'un L, plaqué sur le devant.
	var angle := deg_to_rad(33)
	var medaillon := pose * Transform3D(Basis(Vector3.RIGHT, angle),
			Vector3(0, 0.243 * sin(angle), -0.256 * cos(angle)))
	_bille("Blanc", Vector3.ZERO, Vector3(0.1, 0.085, 0.028), medaillon)
	_barre(Vector3(0.025, 0.083, 0.02), Vector3(0.021, 0, -0.018), medaillon)
	_barre(Vector3(0.067, 0.023, 0.02), Vector3(-0.0005, -0.03, -0.018), medaillon)


## Une demi-sphère au bord net.
func _dome(teinte: String, repere: Transform3D) -> void:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 1.0
	m.is_hemisphere = true
	m.radial_segments = 24
	m.rings = 8
	_ajouter(teinte, m, repere)


func _barre(taille: Vector3, centre: Vector3, repere: Transform3D) -> void:
	var m := BoxMesh.new()
	m.size = taille
	_ajouter("Casquette", m, repere * Transform3D(Basis.IDENTITY, centre))


func _vomi() -> void:
	# Le jet part de la bouche et le vent le rabat sur le côté.
	_bille("Vomi", Vector3(0, 0.085, -0.215), Vector3(0.07, 0.032, 0.03))
	_membre("Vomi", Vector3(-0.01, 0.09, -0.22), Vector3(-0.07, 0.095, -0.3), 0.036, 0.026)
	_membre("Vomi", Vector3(-0.07, 0.095, -0.3), Vector3(-0.14, 0.075, -0.37), 0.026, 0.03)
	_membre("Vomi", Vector3(-0.14, 0.075, -0.37), Vector3(-0.22, 0.05, -0.42), 0.03, 0.05)
	_bille("Vomi", Vector3(-0.08, 0.115, -0.31), Vector3(0.026, 0.024, 0.026))
	# Coulures et gouttes.
	for goutte: Array in [[Vector3(-0.08, 0.09, -0.31), 0.06, 0.018], [Vector3(-0.165, 0.065, -0.385), 0.09, 0.022]]:
		var bas: Vector3 = goutte[0] - Vector3(0, goutte[1], 0)
		_membre("Vomi", goutte[0], bas, goutte[2] * 0.8, goutte[2])
	_bille("Vomi", Vector3(-0.19, 0.16, -0.36), Vector3.ONE * 0.013)
	_membre("Vomi", Vector3(-0.3, 0.12, -0.4), Vector3(-0.255, 0.1, -0.4), 0.034, 0.008)
