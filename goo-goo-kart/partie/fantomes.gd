extends RefCounted
## Identité commune aux apparitions, aux pairs et au HUD de course.
const MEDAILLES := ["or", "argent", "bronze", "diamant"]
const COULEURS := {"or": Color.GOLD, "argent": Color("#c0d0e2"), "bronze": Color("#cf8b51"), "diamant": Color("#52efff")}

static func medaille(ligne: Dictionary) -> String:
	return ligne.get("bot_medaille", "or" if ligne.get("bot_or", false) else "")

static func couleur(ligne: Dictionary) -> Color:
	return COULEURS.get(medaille(ligne), Color.WHITE)
