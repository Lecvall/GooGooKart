## Contrat cosmétique fermé : aucun identifiant reçu ne devient un chemin de ressource.
extends RefCounted

const IDS := ["standard", "rouge", "bleu", "violet", "bronze", "argent", "or", "diamant"]
const TEINTES := {
	"rouge": Color("#e13f45"),
	"bleu": Color("#4d8de5"),
	"violet": Color("#9659c6"),
}
const MEDAILLES := preload("res://karts/livrees/medailles.gd")

static func normaliser(valeur: Variant) -> String:
	return valeur if valeur is String and valeur in IDS else "standard"

## or_autorise vient exclusivement de la vérification d'identité du serveur.
## Le booléen historique garde sa priorité, y compris si un appel est contradictoire.
static func autoriser(valeur: Variant, demande_or := false, or_autorise := false) -> String:
	var id := normaliser(valeur)
	if demande_or or id == "or":
		return "or" if or_autorise else "standard"
	return id

## Les branches Or et Standard restent celles de KartRig, comme auparavant.
static func appliquer(modele: Node3D, valeur: Variant) -> bool:
	var id := normaliser(valeur)
	if TEINTES.has(id):
		var peinture := KartSkin.new()
		peinture.couleurs["Paint"] = TEINTES[id]
		peinture.appliquer(modele)
		return true
	if id in ["bronze", "argent", "diamant"]:
		MEDAILLES.appliquer(modele, id)
		return true
	return false
