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
	var argent := medaille != "bronze"
	var dore := medaille == "or"
	var vitesse := maxf(kart.vitesse_avant, 0)
	var stats := kart.stats
	var d: float = course.abscisse_kart(kart)
	var normale := Vector3.UP
	if piste.gravite_piste:
		normale = (piste.global_basis * piste.repere(d).basis.y).normalized()
	var avant := (-kart.global_basis.z).slide(normale).normalized()
	var droite := avant.cross(normale)
	var avance := clampf(4 + vitesse * 0.26, 6, 15)
	var vers := (cible(d, avance) - kart.global_position).slide(normale)
	var angle := atan2(vers.dot(droite), vers.dot(avant))
	direction = clampf(angle * 2.9, -1, 1)
	var courbure := 2 * absf(sin(clampf(angle, -PI / 2, PI / 2))) / maxf(vers.length(), 2)
	var lacet := deg_to_rad(stats.braquage) * stats.facteur_braquage(1) * (1 - stats.sous_virage)
	var limite := lacet * (1.2 if dore else 0.95 if argent else 0.78) / maxf(courbure, 0.001)
	var allure := 1.0 if dore else 0.98 if argent else 0.92
	# En 300 et 500 cc, Argent garde une nette marge derrière Or.
	if medaille == "argent" and course.cylindree != 1000:
		allure = 0.86
	# Les enchaînements de montagne demandent davantage de marge, même
	# quand une bonne ligne esquive les obstacles mobiles après relance.
	if medaille == "argent" and course.cylindree == 1000 and course.chemin.contains("/alpinus/"):
		allure = 0.86
	gaz = clampf(limite / stats.vitesse_max, 0.30, allure)
	# Une plaque ou une descente reste physique : freiner si le prochain
	# virage ne peut plus être pris à la vitesse courante.
	if vitesse > maxf(limite + 1.5, stats.vitesse_max * 0.30):
		gaz = 0
		frein = 1
	# Argent sait faire une figure sur les tremplins. Bronze se concentre
	# sur la trajectoire ; aucun des deux ne saute à répétition sur le plat.
	if argent and kart.aura.en_vol and not kart.aura.figure and kart.aura.age < 0.2:
		derapage = not appui_precedent
	derapage_appui = derapage and not appui_precedent
	appui_precedent = derapage
