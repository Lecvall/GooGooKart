## Catalogue des arènes de Bataille. Une arène est une scène dont la racine
## contient des Marker3D dans les groupes « points_reapparition » (8),
## « points_cubes » (6) et « emplacements_venerarbre » (3 à 4).
## Une arène dont la scène n'existe pas encore reste « À venir ».
extends RefCounted

const DEFAUT := "palais"
const ARENES := {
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

static func id_salon(salon: Dictionary) -> String:
	var id := str(salon.get("arene_id", ""))
	if id in ARENES:
		return id
	var lieu: String = salon.get("arene", "")
	for cle: String in ARENES:
		if lieu == cle or lieu == nom(cle):
			return cle
	return ""

static func scene_salon(salon: Dictionary) -> String:
	if salon.get("mode") != "Course":
		return scene(id_salon(salon))
	var piste := str(salon.get("piste_id", ""))
	return "" if piste.is_empty() else "res://modes/course/%s/%s.tscn" % [piste, piste]


static func disponible(id: String) -> bool:
	var chemin := scene(id)
	return not chemin.is_empty() and (ResourceLoader.exists(chemin, "PackedScene")
		or preload("res://core/cartes_web.gd").connue(chemin))
