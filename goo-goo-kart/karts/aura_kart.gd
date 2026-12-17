extends RefCounted
## État de figure séparé de la conduite. Les points appartiennent à l'autorité du kart.
const GAIN := 20.0
const PERTE := 15.0
const AVANT := 0.30
const APRES := 0.25
const BOOST := 1.0
## Pris par un adversaire qui touche ce kart, dans la limite de ses points.
const VOL := 10.0
## Après un vol, la victime est à l'abri 2 s : un sbire ou une salve ne la vident pas.
const ABRI_VOL_MS := 2000
const CHUTE := 10.0
## Klaxonner juste après une figure ou un vol rapporte une fois KLAXON points.
const KLAXON := 5.0
const FENETRE_KLAXON_MS := 2000
## Dérapage relâché au dernier palier (violet), en Course.
const DERAPAGE_MAX := 3.0

var points := 0.0
var en_vol := false
var figure := false
var anneau := false
var age := 0.0
var duree := 0.7
var touche := INF
var message := ""
var retour := 0.0
var rampe: Node3D
var origine := Vector3.ZERO
var _vu_en_air := false
var _touche_mur := false
var _abri_vol_ms := 0
## Fin de la fenêtre de klaxon, en horloge locale (reconstruite chez le client).
var klaxon_fin_ms := 0
## Serveur : victime du dernier vol, dont il faut rester près ; 0 après une figure.
var klaxon_cible := 0

func multiplicateur(en_course: bool) -> float:
	return 1.0 + clampf(points, 0.0, 100.0) * 0.005 if en_course else 1.0

func commandes(kart, delta: float) -> void:
	touche += delta
	retour = maxf(0.0, retour - delta)
	if kart.commandes.derapage_appui and not kart.bloque and not kart.paralyse and not kart.evanoui:
		touche = 0.0
		if en_vol and age <= APRES:
			figure = true
	if not en_vol:
		return
	age += delta
	if kart.course_bloquee or not kart.visible:
		annuler(kart)

func decoller(kart, tremplin: Node3D) -> bool:
	if en_vol or not kart.en_course or kart.course_bloquee or kart.bloque or kart.paralyse or kart.evanoui:
		return false
	en_vol = true
	figure = touche <= AVANT
	anneau = false
	age = 0.0
	rampe = tremplin
	origine = kart.global_position
	_vu_en_air = false
	_touche_mur = false
	# Même hauteur dans chaque cylindrée, avec une durée adaptée à sa gravité.
	var impulsion := sqrt(2.0 * kart.stats.gravite_chute * 1.8)
	duree = 2.0 * impulsion / kart.stats.gravite_chute
	kart.decoller_aura(impulsion)
	return true

func apres_deplacement(kart) -> void:
	if not en_vol:
		return
	_vu_en_air = _vu_en_air or not kart.au_sol
	if is_instance_valid(rampe):
		var local: Vector3 = rampe.to_local(kart.global_position)
		# Anneau ouvert : pas de collision invisible. La traversée est balayée à haute vitesse.
		var precedent: Vector3 = rampe.to_local(origine)
		if precedent.z >= -7.0 and local.z < -7.0:
			var p := precedent.lerp(local, (precedent.z + 7.0) / (precedent.z - local.z))
			anneau = Vector2(p.x / 2.5, (p.y - 2.5) / 2.5).length_squared() <= 1.0
		origine = kart.global_position
	if _vu_en_air and kart.au_sol and age > 0.10:
		terminer(kart, figure and anneau and not _touche_mur)
	elif age > 2.5:
		terminer(kart, false)

func choc(force: float, _normale: Vector3) -> void:
	if en_vol and force > 4.0:
		_touche_mur = true

func terminer(kart, reussite: bool) -> void:
	if not en_vol:
		return
	en_vol = false
	figure = false
	rampe = null
	message = "FIGURE ! +20 · TURBO" if reussite else "SAUT RATÉ · −15"
	retour = 1.8
	if kart.is_multiplayer_authority():
		points = clampf(points + (GAIN if reussite else -PERTE), 0.0, 100.0)
		if reussite:
			ouvrir_klaxon(0)
	# Prédiction du turbo local ; la correction et les points viennent du serveur.
	if reussite:
		kart.turbo(BOOST / sqrt(kart.stats.gravite_chute / 30.0))

## Serveur. Retire au plus VOL points et renvoie ce qui a été pris (0 pendant l'abri).
func ceder() -> float:
	var maintenant := Time.get_ticks_msec()
	if maintenant < _abri_vol_ms:
		return 0.0
	_abri_vol_ms = maintenant + ABRI_VOL_MS
	var pris := minf(VOL, points)
	if pris > 0.0:
		points -= pris
		annoncer("AURA VOLÉE · −%d" % roundi(pris))
	return pris

## Serveur. Le voleur gagne exactement ce que la victime a perdu.
func recevoir(montant: float, victime := 0) -> void:
	if montant <= 0.0:
		return
	points = minf(100.0, points + montant)
	annoncer("VOL D'AURA · +%d" % roundi(montant))
	ouvrir_klaxon(victime)

func ouvrir_klaxon(cible: int) -> void:
	klaxon_fin_ms = Time.get_ticks_msec() + FENETRE_KLAXON_MS
	klaxon_cible = cible

func klaxon_possible() -> bool:
	return Time.get_ticks_msec() < klaxon_fin_ms

## Serveur. Une seule récompense par fenêtre ; la portée est vérifiée par l'appelant.
func klaxonner() -> bool:
	if not klaxon_possible():
		return false
	klaxon_fin_ms = 0
	klaxon_cible = 0
	points = minf(100.0, points + KLAXON)
	annoncer("KLAXON ! +%d" % roundi(KLAXON))
	return true

## Autorité. Un dérapage annulé (choc, vitesse) ne passe pas par ici : seul
## le relâchement qui donne le turbo violet rapporte. Les bots de référence
## (or, argent, bronze) n'y ont pas droit : leurs temps fixent les médailles et
## le Bot or rejoue une trace enregistrée sans ce bonus. Diamant suit la règle humaine.
func derapage_max(kart) -> void:
	if not kart.en_course or kart.course_bloquee or not kart.is_multiplayer_authority():
		return
	if String(kart.get_meta("bot_medaille", "")) in ["or", "argent", "bronze"]:
		return
	points = minf(100.0, points + DERAPAGE_MAX)
	annoncer("DÉRAPAGE MAX · +%d" % roundi(DERAPAGE_MAX))

## Serveur. Une chute pendant un saut garde la seule pénalité du saut.
func chuter() -> void:
	if en_vol or points <= 0.0:
		return
	var perte := minf(CHUTE, points)
	points -= perte
	annoncer("CHUTE · −%d" % roundi(perte))

func annoncer(texte: String) -> void:
	message = texte
	retour = 1.8

func annuler(kart) -> void:
	if en_vol:
		terminer(kart, false)
	touche = INF

func reinitialiser() -> void:
	points = 0.0
	en_vol = false
	figure = false
	anneau = false
	rampe = null
	touche = INF
	age = 0.0
	retour = 0.0
	_abri_vol_ms = 0
	klaxon_fin_ms = 0
	klaxon_cible = 0
	message = ""

func instantane() -> Array:
	return [points, en_vol, figure, age, duree, message, retour,
		maxi(0, klaxon_fin_ms - Time.get_ticks_msec())]

func appliquer(etat: Array, predit: bool) -> void:
	if etat.size() != 8:
		return
	points = clampf(float(etat[0]), 0.0, 100.0)
	message = etat[5]
	retour = etat[6]
	var restant := int(etat[7])
	klaxon_fin_ms = Time.get_ticks_msec() + restant if restant > 0 else 0
	if not predit:
		en_vol = etat[1]
		figure = etat[2]
		age = etat[3]
		duree = etat[4]

func rotation_figure() -> Basis:
	if not en_vol or not figure:
		return Basis.IDENTITY
	var t := clampf(age / maxf(0.15, duree * 0.88), 0.0, 1.0)
	var angle := TAU * smoothstep(0.0, 1.0, t)
	return Basis(Vector3.UP, angle) * Basis(Vector3.FORWARD, sin(t * PI) * 0.35)
