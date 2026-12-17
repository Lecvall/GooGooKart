extends "res://bots/or.gd"
## Pilotes autonomes : seules les commandes KartInput sont modifiées.
## Fixer medaille avant add_child(), comme pour les autres réglages du pilote.
## Or n'a de traces qu'en 1000 cc : ailleurs, il pilote ici en plus offensif.
var medaille: String = "argent"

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

func lire(_delta: float) -> void:
	remettre_a_zero()
	if partie.phase != "en_cours" or kart.paralyse or kart.evanoui or kart.ordre >= 0:
		return
	if not course.pilotes.has(id) or course.pilotes[id].temps or course.pilotes[id].abandon:
		return
	piloter_regulier(medaille)
	derapage_appui = derapage and not appui_precedent
	appui_precedent = derapage
