## Hmigo au volant : grandes oreilles noires, pull vert rayé, nœud papillon et gants blancs.
extends "res://karts/visual/modele_sculpte.gd"

## Les noms restent distincts de ceux du kart : le skin ne doit pas les recolorer.
const TEINTES := {"Noir": "16151a", "Peau": "f3bd98", "Blanc": "ffffff", "Vert": "5fae2f",
	"VertClair": "86c440", "Jaune": "f7c52b", "Creme": "f3e58a", "Orange": "ee8526",
	"Brun": "b8551f", "Bouche": "5a2320"}


func _palette() -> bool:
	return true


func _sculpter(tete: Node3D) -> void:
	_buste()
	_fondre(self, TEINTES)
	_visage()
	_fondre(tete, TEINTES)


func _buste() -> void:
	# Pull : un cône arrondi aux épaules, ourlet et rayure.
	_tronc("Vert", Vector3(0, 0.02, 0), Vector3(0, 0.33, 0), 0.2, 0.15)
	_bille("Vert", Vector3(0, 0.32, 0), Vector3(0.155, 0.08, 0.14))
	_tronc("VertClair", Vector3(0, 0, 0), Vector3(0, 0.07, 0), 0.215, 0.21)
	_tronc("Creme", Vector3(0, 0.18, 0), Vector3(0, 0.25, 0), 0.183, 0.171)
	# Nœud papillon.
	var noeud := Transform3D(Basis.from_scale(Vector3(1, 1, 0.45)), Vector3(0, 0.375, -0.13))
	for cote: float in [-1.0, 1.0]:
		_tronc("Jaune", Vector3.ZERO, Vector3(cote * 0.125, 0.005, 0), 0.02, 0.075, noeud)
		_bille("Jaune", Vector3(cote * 0.125, 0.005, 0), Vector3(0.025, 0.075, 0.075), noeud)
	_bille("Jaune", Vector3(0, 0, -0.03), Vector3(0.035, 0.038, 0.06), noeud)

	for cote: float in [-1.0, 1.0]:
		# Bras jusqu'au volant.
		var epaule := Vector3(cote * 0.14, 0.31, -0.01)
		var coude := Vector3(cote * 0.31, 0.17, -0.06)
		var poignet := Vector3(cote * 0.18, 0.2, -0.25)
		_membre("Vert", epaule, coude, 0.062, 0.06)
		_tronc("Creme", epaule.lerp(coude, 0.45), epaule.lerp(coude, 0.75), 0.067, 0.066)
		var manche := coude.lerp(poignet, 0.65)
		_membre("Vert", coude, manche, 0.06, 0.055)
		_tronc("VertClair", manche, coude.lerp(poignet, 0.8), 0.068, 0.068)
		_membre("Noir", manche, poignet, 0.03, 0.03)
		# Gant : paume, bourrelet du poignet, doigts et pouce.
		var main := Vector3(cote * 0.14, 0.21, -0.32)
		_bille("Blanc", poignet, Vector3(0.052, 0.045, 0.045))
		_bille("Blanc", main, Vector3(0.07, 0.065, 0.07))
		for i in 3:
			_bille("Blanc", main + Vector3(cote * (0.035 - i * 0.04), -0.01, -0.055), Vector3(0.024, 0.045, 0.032))
		_bille("Blanc", main + Vector3(-cote * 0.06, 0.045, 0.01), Vector3(0.03, 0.04, 0.03))
		# Jambes : les genoux dépassent de part et d'autre du volant.
		var genou := Vector3(cote * 0.2, 0.1, -0.27)
		var pied := Vector3(cote * 0.2, 0.02, -0.58)
		_membre("Orange", Vector3(cote * 0.1, 0.03, -0.04), genou, 0.085, 0.075)
		_membre("Orange", genou, pied, 0.075, 0.06)
		_bille("Brun", pied + Vector3(0, 0.02, -0.08), Vector3(0.075, 0.06, 0.12))


func _visage() -> void:
	# La tête penche toujours un peu, l'air de ne pas être tout à fait là.
	var penche := Transform3D(Basis.from_euler(Vector3(0, 0, deg_to_rad(9))), Vector3.ZERO)
	_tronc("Noir", Vector3(0, -0.06, 0), Vector3(0, 0.14, 0), 0.045, 0.045)
	_bille("Noir", Vector3(0, 0.3, 0.03), Vector3(0.205, 0.215, 0.2), penche)
	for cote: float in [-1.0, 1.0]:
		_bille("Noir", Vector3(cote * 0.235, 0.555, 0.04), Vector3(0.145, 0.15, 0.04), penche)
		# Le front : deux lobes clairs séparés par la pointe des cheveux.
		_bille("Peau", Vector3(cote * 0.073, 0.36, -0.1), Vector3(0.095, 0.125, 0.1), penche)
		_bille("Peau", Vector3(cote * 0.09, 0.2, -0.1), Vector3(0.105, 0.085, 0.11), penche)
		_bille("Blanc", Vector3(cote * 0.05, 0.355, -0.178), Vector3(0.038, 0.078, 0.035), penche)
		_bille("Noir", Vector3(cote * 0.045, 0.335, -0.207), Vector3(0.018, 0.038, 0.014), penche)
		_tube("Noir", [Vector3(cote * 0.035, 0.462, -0.163), Vector3(cote * 0.055, 0.476, -0.152),
				Vector3(cote * 0.08, 0.475, -0.147), Vector3(cote * 0.1, 0.462, -0.152)], 0.006, penche)
	_bille("Peau", Vector3(0, 0.2, -0.12), Vector3(0.15, 0.105, 0.12), penche)
	# Museau allongé, truffe au bout.
	_bille("Peau", Vector3(0, 0.235, -0.25), Vector3(0.08, 0.068, 0.12), penche)
	_bille("Noir", Vector3(0, 0.262, -0.375), Vector3(0.06, 0.047, 0.048), penche)
	_bille("Blanc", Vector3(-0.02, 0.285, -0.412), Vector3(0.014, 0.009, 0.008), penche)
	# Sourire en coin, plus haut d'un côté.
	var bouche: Array[Vector3] = []
	for i in 13:
		var x := lerpf(-0.135, 0.12, i / 12.0)
		bouche.append(Vector3(x, 0.16 + 2.6 * x * x + 0.1 * x, -0.235 + 4.2 * x * x))
	_tube("Bouche", bouche, 0.008, penche)
