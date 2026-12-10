extends RefCounted

const MODELE := preload("res://karts/visual/modele_provisoire.tscn")
const FICHES := [
	["Menthe", "#57dbb2", "#124b46", Vector3(1.0, 0.9, 1.0), preload("res://ui/vitrine/pilotes/menthe.webp")],
	["Piment", "#fa634d", "#722735", Vector3(1.12, 0.93, 1.03), preload("res://ui/vitrine/pilotes/piment.webp")],
	["Myrtille", "#9d82ff", "#39216e", Vector3(0.94, 1.19, 0.97), preload("res://ui/vitrine/pilotes/myrtille.webp")],
	["Citron", "#e6f650", "#536225", Vector3(0.84, 1.06, 1.0), preload("res://ui/vitrine/pilotes/citron.webp")],
	["Bulle", "#78cdff", "#1a557e", Vector3(1.13, 1.1, 1.13), preload("res://ui/vitrine/pilotes/bulle.webp")],
	["Praline", "#f79bc8", "#793956", Vector3(1.03, 1.19, 0.94), preload("res://ui/vitrine/pilotes/praline.webp")],
	["Biscuit", "#ffba62", "#79451f", Vector3(1.15, 0.81, 1.11), preload("res://ui/vitrine/pilotes/biscuit.webp")],
	["Réglisse", "#777d96", "#2d3144", Vector3(0.96, 0.87, 1.2), preload("res://ui/vitrine/pilotes/reglisse.webp")],
]

static func valide(indice: int) -> bool:
	return indice >= 0 and indice < FICHES.size()

static func skin(indice: int) -> KartSkin:
	var fiche: Array = FICHES[indice]
	var apparence := KartSkin.new()
	apparence.nom = fiche[0]
	apparence.modele = MODELE
	apparence.couleurs = {"Helmet": Color(fiche[1]), "Accent": Color(fiche[1]),
		"Suit": Color(fiche[2])}
	apparence.echelle_casque = fiche[3]
	return apparence
