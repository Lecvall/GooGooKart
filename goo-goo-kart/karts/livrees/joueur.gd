extends RefCounted

const Selection := preload("res://karts/livrees/selection.gd")
const CLE_SOLO := "livree_solo"

const MEDAILLES := {"bronze": "Bronze", "argent": "Argent", "or": "Or", "diamant": "Diamant"}

static func autoriser(livree: Variant, debloquees: Array) -> String:
	var id := Selection.normaliser(livree)
	return "standard" if id in MEDAILLES and id not in debloquees else id

static func appliquer_record(kart: Kart, record: Dictionary) -> void:
	var livree := Selection.autoriser(record.get("livree", "standard"), false, true)
	var rig := kart.get_node("KartRig") as KartRig
	rig.dore = livree == "or"
	rig.livree = livree
	kart.set_meta("livree", livree)
	kart.couleur = Color.GOLD if rig.dore else Color.from_string(str(record.get("couleur", "")), kart.couleur)
