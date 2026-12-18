extends RefCounted

const DEFAUT := 300
const FACTEURS := {300: 2.0, 500: 2.5, 1000: 3.5}
## Bonus à 100 points, ajouté au multiplicateur du turbo.
const AURA_MAX := {300: 0.30, 500: 0.22, 1000: 0.12}
const TURBO_MULTIPLICATEUR := 1.26
## Paliers bleu, orange et violet, avant la mise à l'échelle par cylindrée.
const PALIERS_TURBO := [0.55, 0.95, 1.35]

## Une ancienne sélection ou une classe inconnue revient au choix par défaut.
static func normaliser(cc: int) -> int:
	return cc if cc in FACTEURS else DEFAUT

## Conserver le temps pour atteindre chaque impact après l'annonce.
static func impacts(facteur: float) -> Array[int]:
	return [roundi(16 * facteur), roundi(24 * facteur), roundi(32 * facteur)]

## Le .tres standard est partagé avec la Bataille. Partir de l'original à chaque
## raccordement, y compris pour les karts déjà présents lors de l'inscription.
static func reglages(cc: int) -> KartStats:
	var stats: KartStats = preload("res://karts/stats/standard.tres").duplicate()
	cc = normaliser(cc)
	var f: float = FACTEURS[cc]
	var reponse := sqrt(f)
	stats.vitesse_max *= f
	stats.acceleration *= f
	stats.freinage *= f
	stats.frein_moteur *= reponse
	stats.retour_survitesse *= f
	stats.gravite_pente *= f
	# Le rayon minimal à fond augmente avec la classe. Freiner permet de
	# retrouver un virage court sans rendre le volant trop vif sur la ligne droite.
	stats.braquage *= reponse
	stats.sous_virage = 0.25
	stats.reactivite_volant *= reponse
	stats.reactivite_lacet *= reponse
	stats.adherence *= reponse
	stats.derapage_adherence *= reponse
	stats.derapage_reactivite_volant *= reponse
	stats.derapage_ouvert *= reponse
	stats.derapage_neutre *= reponse
	stats.derapage_serre *= reponse
	stats.derapage_vitesse_min *= reponse
	# Resource.duplicate() partage les tableaux compactés. Chaque kart doit
	# partir des mêmes durées, quel que soit son ordre d’inscription.
	stats.paliers_charge = stats.paliers_charge.duplicate()
	stats.paliers_turbo = PackedFloat32Array(PALIERS_TURBO)
	for i in stats.paliers_charge.size():
		stats.paliers_charge[i] /= reponse
		stats.paliers_turbo[i] /= reponse
	stats.bonus_aura_max = AURA_MAX[cc]
	stats.turbo_multiplicateur = TURBO_MULTIPLICATEUR
	stats.turbo_impulsion *= f
	stats.turbo_acceleration *= f
	# Même hauteur de saut, durée réduite. La chute suit les changements
	# de pente plus rapides, y compris dans le repère magnétique.
	stats.saut *= reponse
	stats.gravite *= f
	stats.gravite_chute *= f
	stats.camera_suivi_cap *= reponse
	stats.camera_suivi_hauteur *= reponse
	stats.camera_fov_vitesse += 3.0 * (f - 1.0)
	stats.camera_secousse_choc /= f
	stats.camera_secousse_atterrissage /= reponse
	return stats
