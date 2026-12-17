extends RefCounted
## Références de course Speedrun, première case, en millisecondes.
## Source et protocole : bots/tas/LISEZMOI.md (15 décembre 2026).
## Réservé à l’interface : aucun record ni rang humain n’est créé.
const TEMPS_MS := {
	"googoo": 20916,
	"alpinus": 41415,
	"blocus_2": 38349,
	"voie_lardon": 32949,
	"hmigo": 39332,
}
const MEDAILLES := preload("res://partie/fantomes.gd").MEDAILLES

static func temps(piste: String, cylindree: int) -> int:
	return _temps_or(_catalogue(), piste) if cylindree == 1000 else 0

static func _temps_or(catalogue: Dictionary, piste: String) -> int:
	return int(catalogue.get("or", {}).get(piste, TEMPS_MS.get(piste, 0)))

static func _catalogue() -> Dictionary:
	if ResourceLoader.exists("res://bots/temps_medailles.gd"):
		var source = load("res://bots/temps_medailles.gd")
		if source and source.get("TEMPS_MS") is Dictionary:
			return source.get("TEMPS_MS")
	return {}

## Les autres références viennent du pilote ; aucune durée n'est inventée en son absence.
static func reperes(piste: String, cylindree: int) -> Array[Dictionary]:
	if cylindree != 1000:
		return []
	var catalogue := _catalogue()
	var resultat: Array[Dictionary] = []
	for medaille in MEDAILLES:
		var valeur := _temps_or(catalogue, piste) if medaille == "or" else int(catalogue.get(medaille, {}).get(piste, 0))
		resultat.append({"medaille": medaille, "temps": valeur})
	return resultat

static func couleur(medaille: String) -> Color:
	return {"diamant": Color("#52efff"), "or": Color.GOLD, "argent": Color("#d9e3ed"), "bronze": Color("#e8a56e")}.get(medaille, Color.WHITE)

## Les humains ex aequo passent avant tous les repères de même temps.
static func lignes_medailles(top: Array, references: Array) -> Array[Dictionary]:
	var resultat: Array[Dictionary] = []
	for e: Dictionary in top:
		resultat.append({"humain": e})
	var triees := references.duplicate(true)
	triees.sort_custom(func(a, b): return int(a.temps) > int(b.temps))
	# Insertion inverse : une référence plus rapide se place sans modifier aucun humain.
	for repere: Dictionary in triees:
		var position := resultat.size()
		var egalite := false
		if int(repere.temps) > 0:
			position = 0
			for ligne: Dictionary in resultat:
				var temps_ligne: int = int(ligne.humain.temps) if ligne.has("humain") else int(ligne.reference)
				if temps_ligne > 0 and temps_ligne <= int(repere.temps):
					position += 1
				if ligne.has("humain") and temps_ligne == int(repere.temps):
					egalite = true
		resultat.insert(position, {"medaille": repere.medaille, "reference": int(repere.temps), "egalite": egalite,
			"hors_top": top.size() >= 10 and int(repere.temps) > int(top[-1].temps)})
	return resultat

## Intercaler après tous les humains ex æquo ; préserver ordre, rangs et données API.
## Les enveloppes évitent d’ajouter des champs aux records reçus.
static func lignes(top: Array, reference: int) -> Array[Dictionary]:
	var resultat: Array[Dictionary] = []
	var egalite := false
	var position := 0
	for e: Dictionary in top:
		resultat.append({"humain": e})
		if int(e.temps) <= reference:
			position += 1
		if int(e.temps) == reference:
			egalite = true
	if reference > 0:
		resultat.insert(position, {"reference": reference, "egalite": egalite,
			"hors_top": top.size() >= 10 and position == top.size() and not egalite})
	return resultat
