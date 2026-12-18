## Statistiques de conduite d'un kart. Une ressource .tres par modèle de kart
## (léger, standard, lourd...) : on règle le feeling ici, jamais dans le code.
class_name KartStats
extends Resource

@export var nom := "Standard"

@export_group("Vitesse")
## Vitesse maximale en m/s sur route (hors turbo).
@export_range(5.0, 80.0, 0.5) var vitesse_max := 14.0
## Accélération de départ en m/s². Elle diminue à l'approche de la vitesse max.
@export_range(1.0, 100.0, 0.5) var acceleration := 17.5
## Forme de la courbe d'accélération : 1 = linéaire, 2+ = reprise nerveuse puis plafonnement doux.
@export_range(0.5, 4.0, 0.05) var nervosite := 1.4
## Poussée minimale en fraction de l'accélération de départ, avant l'adoucissement final au plafond.
@export_range(0.01, 1.0, 0.01) var reprise_min := 0.30
## Freinage en m/s².
@export_range(1.0, 150.0, 0.5) var freinage := 45.0
## Vitesse maximale en marche arrière, m/s.
@export_range(1.0, 30.0, 0.5) var vitesse_arriere := 4.5
## Ralentissement sans gaz, m/s².
@export_range(0.0, 50.0, 0.5) var frein_moteur := 8.0
## Retour à la vitesse max quand on la dépasse (après un turbo), m/s².
@export_range(1.0, 100.0, 0.5) var retour_survitesse := 14.0

@export_group("Direction")
## Vitesse de rotation au maximum de la courbe de braquage, en degrés/s.
@export_range(30.0, 360.0, 1.0) var braquage := 115.0
## Course du volant par seconde (du centre à la butée = 1). Une petite variation du stick passe en un pas.
@export_range(1.0, 40.0, 0.5) var reactivite_volant := 9.0
## Réactivité du lacet (1/s). Plus faible sur un lourd, à la prise de virage comme au relâchement.
@export_range(1.0, 40.0, 0.5) var reactivite_lacet := 17.0
## Braquage selon la vitesse (x : 0 à 1 de la vitesse max, y : facteur). Vide = courbe par défaut.
@export var braquage_selon_vitesse: Curve
## Adhérence latérale : vitesse à laquelle la glisse latérale disparaît (1/s).
@export_range(0.5, 30.0, 0.1) var adherence := 9.0

@export_group("Dérapage")
## Vitesse minimale pour démarrer un dérapage, m/s.
@export_range(0.0, 30.0, 0.5) var derapage_vitesse_min := 5.0
## Fraction du braquage brut à tenir à la retombée pour choisir un côté.
@export_range(0.05, 1.0, 0.05) var derapage_seuil_direction := 0.35
## Tolérance de saisie après le contact réel des roues, en secondes. Au-delà, il faut ressauter.
@export_range(0.0, 0.10, 0.005) var derapage_tolerance := 0.035
## Rotation en degrés/s en contre-braquant à fond. Le kart tourne encore du côté engagé.
@export_range(0.0, 200.0, 1.0) var derapage_ouvert := 12.0
## Rotation en degrés/s quand on lâche la direction pendant le dérapage.
@export_range(0.0, 200.0, 1.0) var derapage_neutre := 52.0
## Rotation en degrés/s en braquant à fond vers l'intérieur.
@export_range(30.0, 360.0, 1.0) var derapage_serre := 88.0
## Course du volant par seconde pendant le dérapage. Plus bas = on dose l'arc plus finement au clavier.
@export_range(0.5, 40.0, 0.5) var derapage_reactivite_volant := 3.0
## Variation de l'angle visuel (degrés) entre neutre et butée : le kart se met plus ou moins de travers.
@export_range(0.0, 20.0, 0.5) var derapage_angle_variation := 8.0
## Adhérence latérale pendant le dérapage (plus bas = plus de glisse).
@export_range(0.1, 20.0, 0.1) var derapage_adherence := 2.6
## Glisse vers l'extérieur du virage, en fraction de la vitesse.
@export_range(0.0, 0.6, 0.01) var derapage_glisse := 0.06
## Angle visuel du kart en dérapage (degrés), purement esthétique.
@export_range(0.0, 60.0, 1.0) var derapage_angle_visuel := 26.0
## Temps de charge (s) pour atteindre les paliers bleu, orange, violet.
@export var paliers_charge := PackedFloat32Array([0.75, 1.6, 2.6])
## Durée du turbo (s) donnée par chaque palier.
@export var paliers_turbo := PackedFloat32Array([0.7, 1.2, 1.9])
## Bonus de charge quand on serre le virage (1 = deux fois plus vite).
@export_range(0.0, 3.0, 0.05) var bonus_charge_serre := 0.9

@export_group("Turbo")
## Multiplicateur de vitesse max pendant un turbo.
@export_range(1.0, 2.5, 0.01) var turbo_multiplicateur := 1.32
## Bonus de vitesse à 100 points d'aura. Seuls les réglages de Course le renseignent.
var bonus_aura_max := 0.0
## Coup de pied instantané à l'activation, m/s.
@export_range(0.0, 30.0, 0.5) var turbo_impulsion := 3.0
## Accélération supplémentaire pendant le turbo, m/s².
@export_range(0.0, 150.0, 1.0) var turbo_acceleration := 60.0

@export_group("Sol et air")
## Facteur de vitesse max hors piste (herbe, sable).
@export_range(0.1, 1.0, 0.01) var hors_piste := 0.55
## Gravité du petit saut en m/s² (plus que la vraie pour un dérapage nerveux).
@export_range(5.0, 80.0, 0.5) var gravite := 60.0
## Gravité après un tremplin ou en chute, m/s². Plus bas = le kart plane et garde son élan plus loin.
@export_range(5.0, 80.0, 0.5) var gravite_chute := 30.0
## Vitesse verticale du saut de dérapage, m/s.
@export_range(0.0, 15.0, 0.1) var saut := 6.4
## Contrôle de la direction après un tremplin ou en chute (fraction). Le petit saut conserve son cap.
@export_range(0.0, 1.0, 0.01) var controle_air := 0.35
## Poussée d'une descente, en m/s² pour une pente verticale (proportionnelle au sinus de la pente).
@export_range(0.0, 80.0, 0.5) var gravite_pente := 20.0
## Vitesse max gagnée en descente, en fraction par unité de sinus (0,6 : +18 % à 17°, +30 % à 30°).
@export_range(0.0, 2.0, 0.05) var bonus_descente := 0.6

@export_group("Caméra de poursuite")
## Distance derrière le kart à l'arrêt, en mètres.
@export var camera_distance := 4.2
## Recul supplémentaire à pleine vitesse, en mètres.
@export var camera_recul_vitesse := 0.7
## Hauteur du point de vue au-dessus du kart, en mètres.
@export var camera_hauteur := 1.8
## Hauteur du point visé au-dessus du kart, en mètres.
@export var camera_regard_hauteur := 0.9
## Distance de visée devant le kart, en mètres.
@export var camera_regard_avance := 3.0
## Vitesse de rattrapage du cap physique (1/s), identique à l'entrée et à la sortie du dérapage.
@export_range(1.0, 30.0, 0.5) var camera_suivi_cap := 9.0
## Vitesse de suivi du relief (1/s). La caméra absorbe une partie du petit saut.
@export_range(1.0, 30.0, 0.5) var camera_suivi_hauteur := 10.0
## Décalage latéral maximal en dérapage, en mètres.
@export_range(0.0, 2.0, 0.05) var camera_decalage_derapage := 0.35
## Champ de vision à l'arrêt, en degrés.
@export var camera_fov_base := 65.0
## Ouverture supplémentaire à pleine vitesse, en degrés.
@export var camera_fov_vitesse := 8.0
## Ouverture supplémentaire pendant le turbo, en degrés.
@export var camera_fov_turbo := 9.0
## Amplitude du sursaut vertical par m/s d'impact contre un obstacle.
@export var camera_secousse_choc := 0.02
## Amplitude du sursaut vertical par m/s d'impact au-delà d'une réception de petit saut.
@export var camera_secousse_atterrissage := 0.012

@export_group("Chocs")
## Masse relative : un kart lourd pousse les légers.
@export_range(0.3, 3.0, 0.05) var poids := 1.0
## Vitesse perdue contre un mur (fraction de la vitesse d'impact).
@export_range(0.0, 1.0, 0.01) var perte_mur := 0.45
## Rebond contre un mur.
@export_range(0.0, 1.5, 0.01) var rebond_mur := 0.35


## Réduction supplémentaire du braquage à pleine vitesse dans les classes rapides.
var sous_virage := 0.0

## Facteur de braquage pour une vitesse donnée (0 à 1 de la vitesse max).
func facteur_braquage(ratio: float) -> float:
	ratio = clampf(absf(ratio), 0.0, 1.5)
	if braquage_selon_vitesse:
		return braquage_selon_vitesse.sample_baked(minf(ratio, 1.0))
	# Par défaut : on tourne peu à l'arrêt, au maximum vers 35 % puis un peu moins à fond.
	if ratio < 0.35:
		return lerpf(0.25, 1.0, ratio / 0.35)
	return lerpf(1.0, 0.82, minf((ratio - 0.35) / 0.65, 1.0))


## Palier atteint (0 = aucun, 1 bleu, 2 orange, 3 violet) pour un temps de charge.
func palier_pour(charge: float) -> int:
	var palier := 0
	for i in paliers_charge.size():
		if charge >= paliers_charge[i]:
			palier = i + 1
	return palier
