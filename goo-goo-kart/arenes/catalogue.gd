## Catalogue des arènes de Bataille. Une arène est une scène dont la racine
## contient des Marker3D dans les groupes « points_reapparition » (8),
## « points_cubes » (6) et « emplacements_venerarbre » (3 à 4).
## Une arène dont la scène n'existe pas encore reste « À venir ».
extends RefCounted

const DEFAUT := "essai"
const ARENES := {
	"essai": {"nom": "Arène d'essai", "scene": "res://arenes/arene.tscn"},
	"palais": {"nom": "Palais d'injustice", "scene": "res://arenes/palais/palais.tscn",
		"musique": "res://ui/musique/palais.ogg"},
	"docks": {"nom": "Docks salés", "scene": "res://arenes/docks/docks.tscn",
		"musique": "res://ui/musique/docks.ogg"},
	"mine": {"nom": "Mine de braise", "scene": "res://arenes/mine/mine.tscn",
		"musique": "res://ui/musique/mine.ogg"},
	"toits": {"nom": "Toits du néon", "scene": "res://arenes/toits/toits.tscn",
		"musique": "res://ui/musique/toits.ogg"},
	"lac": {"nom": "Lac gelé", "scene": "res://arenes/lac/lac.tscn",
		"musique": "res://ui/musique/lac.ogg"},
	"casino": {"nom": "Roulette du casino", "scene": "res://arenes/casino/casino.tscn"},
}


static func scene(id: String) -> String:
	return ARENES.get(id, {}).get("scene", "")


static func nom(id: String) -> String:
	return ARENES.get(id, {}).get("nom", id)


static func musique(id: String) -> String:
	return ARENES.get(id, {}).get("musique", "res://ui/musique/partie.ogg")


static func disponible(id: String) -> bool:
	var chemin := scene(id)
	return not chemin.is_empty() and ResourceLoader.exists(chemin, "PackedScene")
