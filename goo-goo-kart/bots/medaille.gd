extends "res://bots/or.gd"
## Pilotes autonomes : seules les commandes KartInput sont modifiées.
## Fixer medaille avant add_child(), comme pour les autres réglages du pilote.
## Or n'a de traces qu'en 1000 cc : ailleurs, il pilote ici en plus offensif.
var medaille: String = "argent"

# Départ, enchaînement nord, plaine, puis pont ou route du sanctuaire.
const ARGENT_GOOGOO := [
	Vector4(0.95, 3, 3, 1),
	Vector4(1.2, 2, 2, 1),
	Vector4(1.5, 2, 3, 1),
	Vector4(1.2, 1.4, -1, 1),
	Vector4(1.7, 3, 2, 1),
]

func _ready() -> void:
	assert(medaille in ["or", "argent", "bronze"])
	super._ready()
	# Partager la géométrie des cibles, jamais les trajectoires enregistrées Or.
	trace = null
	trace_grille = null
	trace_relance = null
	profil = Vector4(0.25, 1.0, 0, 0) if medaille == "bronze" else Vector4(0.65, 2.2, 0, 0)
	# Suivre l'ouverture réelle du pont et viser le centre des rampes.
	reglage = Vector4(1, 1, 0, 1)

func lire(delta: float) -> void:
	remettre_a_zero()
	if partie.phase != "en_cours" or kart.paralyse or kart.evanoui or kart.ordre >= 0:
		return
	if not course.pilotes.has(id) or course.pilotes[id].temps or course.pilotes[id].abandon:
		return
	if course.variante and course.cylindree == 1000:
		if medaille == "argent":
			var porte: int = course.pilotes[id].porte
			var secteur := 4 if porte >= 6 and course.variante.phase == 3 else mini(porte / 2, 3)
			profil = Vector4(2.6, 6.2, 2, 3 if secteur in [2, 4] else 2)
			reglage = ARGENT_GOOGOO[secteur]
		else:
			profil = Vector4(2, 4.8, 2, 1)
			reglage = Vector4(1, 1.4, 0, 1.5)
		conduire(delta, false, medaille == "argent")
		if kart.aura.en_vol and not kart.aura.figure and kart.aura.age < 0.2:
			derapage = not appui_precedent
	else:
		piloter_regulier(medaille)
	derapage_appui = derapage and not appui_precedent
	appui_precedent = derapage
