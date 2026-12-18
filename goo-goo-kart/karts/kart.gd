## Kart arcade : physique de conduite, dérapage à paliers et turbo.
##
## Le kart ne gère QUE le mouvement. Le visuel (KartRig), les effets (KartEffets), la caméra
## et le son écoutent ses signaux et lisent son état public : on peut les remplacer sans
## toucher à ce script. Les réglages sont dans une ressource KartStats.
##
## Repère : l'avant du kart est -Z. Commande « droite » = +1.
class_name Kart
extends CharacterBody3D

enum OrdreRemy { GAUCHE, FREIN, TOUT_DROIT, ITEM, GOOGOO_TIME, DROITE }

const CALQUE_FANTOME := 4
var fantome := false
## Récompenses de tremplin isolées ; inactives hors Course et Speedrun.
var aura := preload("res://karts/aura_kart.gd").new()
var aura_etat: Array:
	get:
		return aura.instantane()
	set(valeur):
		aura.appliquer(valeur, false)

const FACTEUR_GRAVITE_VIDE := 0.4

signal saut
signal atterrissage(force: float)
signal derapage_debut(sens: int)
signal derapage_palier(palier: int)
signal derapage_fin(palier: int)
signal turbo_debut(duree: float)
signal turbo_fin
signal choc(force: float, normale: Vector3)
signal replace
## Le kart est tombé dans le vide. Sans personne à l'écoute, il est seulement replacé.
signal tombe

@export var stats: KartStats
@export var skin: KartSkin
## Couleur de la carrosserie, modifiable avant ou après l'apparition.
@export var couleur := Color("e23b3b"):
	set(valeur):
		couleur = valeur
		var rig := get_node_or_null("KartRig") as KartRig
		if rig and rig.modele:
			rig.appliquer_couleur()
## Source des commandes. Vide = premier enfant KartInput.
@export var commandes: KartInput
## Distance sous le kart où le sol compte encore comme touché (colle aux bosses).
@export var distance_sonde := 0.3
## Altitude sous laquelle le kart est replacé sur la piste.
@export var altitude_chute := -25.0

## Affectée par Partie sur les circuits à gravité locale.
var piste_gravite: Path3D:
	set(valeur):
		piste_gravite = valeur
		_distance_piste = -1.0
		_contact_a_reprendre = true
		var largeur = valeur.get("largeur") if valeur else null
		_demi_largeur_piste = float(largeur) * 0.5 if largeur is float or largeur is int else INF

# --- État public, lu par le visuel, les effets, la caméra et le HUD ---
## Vitesse le long de l'avant du kart (m/s, négative en marche arrière).
var vitesse_avant := 0.0
## Glisse latérale (m/s, positive vers la droite).
var vitesse_laterale := 0.0
## Vitesse volontaire avant le contact, répliquée pour les rebonds décidés par le serveur.
var vitesse_approche := Vector3.ZERO
## Sinus de la pente descendue dans l'axe du kart (0 sur le plat, en montée ou en l'air).
var descente := 0.0
## Volant lissé, de -1 à 1.
var volant := 0.0
var au_sol := false
var normale_sol := Vector3.UP
var en_course := false
var course_bloquee := false:
	set(valeur):
		if valeur and not course_bloquee:
			aura.annuler(self)
			velocity = Vector3.ZERO
			vitesse_avant = 0.0
			vitesse_laterale = 0.0
			turbo_restant = 0.0
		course_bloquee = valeur
var zones_lentes := 0
var terrain_course: Node
var hors_piste := false
var derape := false
## -1 = dérapage à gauche, 1 = à droite.
var sens_derapage := 0
var charge := 0.0
var palier := 0
var facteur_glisse := 1.0
var paralyse := false
var inverse := false
## Pilote endormi : le kart file tout droit, les appuis sur le saut comptent pour le réveil.
var evanoui := false
var coups_reveil := 0
## Vitesse horizontale imposée de l'extérieur (élastique de confiture), nulle le reste du temps.
var aspiration := Vector3.ZERO
var traction := Vector3.ZERO
var ordre := -1
var turbo_restant := 0.0
## Empêche de conduire (compte à rebours, fin de course).
var bloque := false
## Visée aérienne : arrêt temporaire décidé par le serveur.
var frappe_immobile := false
## Revue d'un record : la course pose le kart d'après sa trace à chaque étape.
var rejoue := false
## Fantôme natif sur l'autorité. Son pilote reste disponible pour la conduite
## physique et reçoit les commandes à afficher pendant la lecture.
var trajectoire: RefCounted:
	set(valeur):
		if trajectoire == valeur:
			return
		trajectoire = valeur
		set_physics_process(simule())

# Le délai s'écoule à partir du contact réel, -1 = tentative terminée.
var _delai_derapage := -1.0
var _maintien_derapage_consomme := false
var _saut_en_cours := false
var _envol := false
var _taux_lacet := 0.0
var _point_retour: Transform3D
var _minuteur_retour := 0.0
var _sur_glace := false
var _chute_signalee := false
var _rayon_sol := PhysicsRayQueryParameters3D.new()
var _contact_sol := KinematicCollision3D.new()
var _distance_piste := -1.0
var _position_piste := Vector3.ZERO
var _contact_a_reprendre := false
var _demi_largeur_piste := INF
var _hors_ruban := false


func _ready() -> void:
	if stats == null:
		stats = KartStats.new()
	if commandes == null:
		for enfant in get_children():
			if enfant is KartInput:
				commandes = enfant
				break
	_rayon_sol.exclude = [get_rid()]
	floor_snap_length = distance_sonde + 0.05
	floor_max_angle = deg_to_rad(55.0)
	floor_stop_on_slope = true
	_actualiser_gravite()
	_point_retour = global_transform
	choc.connect(aura.choc)


signal tir_demande

func reapparaitre(point: Transform3D) -> void:
	_point_retour = point
	replacer()

func trajectoire_active() -> bool:
	return trajectoire != null

## Les deux lectures sont posées par Course. Ni le moteur du kart ni les
## tremplins et les plaques ne doivent modifier une pose enregistrée.
func simule() -> bool:
	return not rejoue and not trajectoire_active() and (is_multiplayer_authority() or (en_course and commandes is PlayerKartInput))

func ratio_vitesse() -> float:
	return vitesse_avant / stats.vitesse_max


func turbo_actif() -> bool:
	return turbo_restant > 0.0


func bonus_vitesse_aura() -> float:
	return aura.bonus_vitesse(stats.bonus_aura_max) if en_course else 0.0


func multiplicateur_vitesse(avec_turbo: bool) -> float:
	return (stats.turbo_multiplicateur if avec_turbo else 1.0) + bonus_vitesse_aura()


## Sens où pousse le turbo : 1 en avant, -1 en marche arrière, 0 si le kart recule sans commande.
func sens_turbo() -> int:
	if commandes == null or vitesse_avant > 0.5:
		return 1
	if commandes.frein > 0.05 and commandes.frein >= commandes.gaz:
		return -1
	return 0 if vitesse_avant < -0.5 and commandes.gaz <= 0.05 else 1


## Donne un turbo (dérapage, champignon, plaque d'accélération...).
func turbo(duree: float) -> void:
	if turbo_restant <= 0.0:
		turbo_debut.emit(duree)
	turbo_restant = maxf(turbo_restant, duree)
	var plafond := stats.vitesse_max * multiplicateur_vitesse(true)
	var sens := sens_turbo()
	if sens != 0:
		var v := vitesse_avant * sens
		vitesse_avant = maxf(v, minf(v + stats.turbo_impulsion, plafond)) * sens


## Poussée extérieure (choc d'un autre kart, explosion...).
func pousser(impulsion: Vector3) -> void:
	velocity += impulsion

func haut_effets() -> Vector3:
	return global_basis.y.normalized() if piste_gravite else Vector3.UP

## Remplace la composante qui entre dans le bouclier et conserve l'élan tangent.
func rebondir(normale: Vector3, vitesse: float) -> void:
	if not visible or course_bloquee or frappe_immobile or get_meta("venerarbre_actif", false):
		return
	velocity += normale * maxf(0.0, vitesse - velocity.dot(normale))
	vitesse_approche = velocity
	_annuler_derapage()


## Envol depuis un tremplin : la vitesse verticale échappe au collage au sol.
func propulser(vitesse: Vector3) -> void:
	velocity = vitesse
	_envol = true

## Le tremplin garde le cap et l'élan ; seule sa composante verticale change.
func decoller_aura(impulsion: float) -> void:
	_saut_en_cours = false
	_annuler_derapage()
	propulser(velocity.slide(up_direction) + up_direction * impulsion)
	au_sol = false
	saut.emit()


## Replace le kart au dernier point sûr.
func replacer() -> void:
	# Les références sont sans replacement. En cas de chute imprévue,
	# laisser le pilote repartir du dernier point validé par le serveur.
	trajectoire = null
	aura.annuler(self)
	global_transform = _point_retour
	velocity = Vector3.ZERO
	vitesse_approche = Vector3.ZERO
	vitesse_avant = 0.0
	vitesse_laterale = 0.0
	volant = 0.0
	_taux_lacet = 0.0
	_saut_en_cours = false
	_envol = false
	au_sol = false
	_distance_piste = -1.0
	_contact_a_reprendre = true
	_actualiser_gravite()
	normale_sol = up_direction
	_annuler_derapage()
	turbo_restant = 0.0
	_chute_signalee = false
	reset_physics_interpolation()
	replace.emit()


func _physics_process(delta: float) -> void:
	vitesse_approche = Vector3.ZERO
	_actualiser_gravite()
	if frappe_immobile:
		velocity = Vector3.ZERO
		vitesse_avant = 0.0
		vitesse_laterale = 0.0
		turbo_restant = 0.0
		return
	if commandes == null or course_bloquee:
		return
	commandes.lire(delta)
	if not commandes.derapage or commandes.derapage_appui:
		_maintien_derapage_consomme = false
	if evanoui and commandes.derapage_appui:
		coups_reveil += 1
	if paralyse:
		commandes.remettre_a_zero()
	elif evanoui:
		commandes.remettre_a_zero()
		commandes.gaz = 1.0
	elif ordre >= 0:
		commandes.remettre_a_zero()
		if ordre == OrdreRemy.GAUCHE:
			commandes.direction = -1.0
		elif ordre == OrdreRemy.DROITE:
			commandes.direction = 1.0
		commandes.gaz = 0.0 if ordre == OrdreRemy.FREIN else 1.0
		commandes.frein = 1.0 if ordre == OrdreRemy.FREIN else 0.0
	elif inverse:
		commandes.direction *= -1
	if en_course:
		aura.commandes(self, delta)
	if commandes.objet_appui:
		tir_demande.emit()
	var gaz := commandes.gaz
	var frein := commandes.frein
	var direction := commandes.direction
	if bloque:
		gaz = 0.0
		frein = 0.0

	if piste_gravite and _contact_a_reprendre:
		# is_on_floor() décrit encore le dernier déplacement avant le replacement.
		_contact_a_reprendre = false
		au_sol = false
		normale_sol = up_direction
	else:
		_sonder_sol()
	if _envol:
		_envol = false
		au_sol = false
		normale_sol = up_direction
	# En dérapage, le volant est plus progressif : de petites touches au clavier dosent l'arc.
	var course := stats.derapage_reactivite_volant if derape else stats.reactivite_volant
	volant = move_toward(volant, direction, course * delta)

	# Décomposition de la vitesse dans le repère du kart, posé sur le sol.
	var haut := normale_sol
	var plan := velocity.slide(haut)
	var vertical := velocity - plan
	if au_sol:
		# Au sol, un changement de pente (haut ou bas d'une descente) oriente la vitesse sans la réduire.
		plan = plan.normalized() * velocity.length()
	var avant := (-global_basis.z).slide(haut).normalized()
	var droite := avant.cross(haut).normalized()
	vitesse_avant = plan.dot(avant)
	vitesse_laterale = plan.dot(droite)
	descente = maxf(-avant.dot(up_direction), 0.0) if au_sol else 0.0

	if commandes.derapage_appui and au_sol and not derape and not bloque:
		# L'impulsion verticale ne pousse pas de côté sur un dévers.
		vertical = up_direction * stats.saut
		au_sol = false
		_maintien_derapage_consomme = true
		_saut_en_cours = true
		_delai_derapage = stats.derapage_tolerance
		_taux_lacet = 0.0
		saut.emit()

	_gerer_derapage(delta, direction)
	_gerer_turbo(delta)
	_accelerer(delta, gaz, frein)
	_tourner(delta)
	_adherer(delta)
	if aspiration != Vector3.ZERO and frein < 0.5 and au_sol and not paralyse:
		var plafond := stats.vitesse_max * (1.0 + aspiration.length())
		if vitesse_avant < plafond:
			vitesse_avant = minf(plafond, vitesse_avant + stats.turbo_acceleration * delta)
		vitesse_laterale += aspiration.dot(droite) * stats.vitesse_max * 8.0 * delta

	# Reconstruction : la vitesse suit le nouveau cap, c'est ce qui donne le côté arcade.
	avant = (-global_basis.z).slide(haut).normalized()
	droite = avant.cross(haut).normalized()
	if au_sol:
		vertical = Vector3.ZERO
	else:
		# Le petit saut retombe sec au-dessus de la piste. Dans le vide, le kart
		# conserve son élan plus longtemps avant le replacement par Course.
		var petit_saut := _saut_en_cours and vertical.dot(up_direction) > -stats.saut
		var gravite := stats.gravite if petit_saut else stats.gravite_chute
		if _hors_ruban:
			gravite = stats.gravite_chute * FACTEUR_GRAVITE_VIDE
		vertical -= up_direction * gravite * delta
	velocity = avant * vitesse_avant + droite * vitesse_laterale + vertical

	if traction != Vector3.ZERO:
		velocity = traction.slide(up_direction) + up_direction * velocity.dot(up_direction)
	else:
		vitesse_approche = velocity
	var vitesse_avant_choc := velocity
	move_and_slide()
	# Au sol, Godot aplatit une vitesse qui descend selon up_direction : en pente,
	# le kart perdrait cos² de sa vitesse à chaque frame. On la recolle au plan où elle
	# a été construite (la normale de Godot reste celle du plat tant qu'on est sur l'arête).
	var alignement := haut.dot(up_direction)
	var vitesse_verticale := vitesse_avant_choc.dot(up_direction)
	if au_sol and is_on_floor() and vitesse_verticale < 0.0 and alignement > 0.01:
		velocity = velocity.slide(up_direction)
		velocity -= up_direction * (velocity.dot(haut) / alignement)
	# Dans un creux on accompagne le sol. En sortant d'une rampe en montée,
	# la vitesse tangente doit emmener le kart au-dessus de la lèvre.
	if au_sol and not is_on_floor():
		if vitesse_verticale > 0.0:
			_sonder_sol()
		if au_sol:
			apply_floor_snap()
	elif not au_sol and is_on_floor():
		_sonder_sol()
		_atterrir(maxf(-vitesse_avant_choc.dot(get_floor_normal()), 0.0), direction)
	if traction == Vector3.ZERO:
		_traiter_chocs(vitesse_avant_choc, delta)
	_surveiller_retour(delta)
	if en_course:
		aura.apres_deplacement(self)


func _actualiser_gravite() -> void:
	var haut := Vector3.UP
	_hors_ruban = false
	if is_instance_valid(piste_gravite) and piste_gravite.curve:
		var courbe := piste_gravite.curve
		var longueur := courbe.get_baked_length()
		if longueur > 0.0:
			var position_locale := piste_gravite.to_local(global_position)
			if _distance_piste < 0.0:
				_distance_piste = _abscisse_initiale(courbe, position_locale, longueur)
			else:
				# Une branche voisine ne peut prendre le relais que si on l'atteint
				# en parcourant la courbe. On suit aussi les déplacements en marche arrière.
				var portee := 1.0 + 2.0 * position_locale.distance_to(_position_piste)
				_distance_piste = _projeter_piste(courbe, position_locale,
					_distance_piste - portee, _distance_piste + portee, longueur)
			_position_piste = position_locale
			var repere: Transform3D = piste_gravite.call("repere", _distance_piste)
			var ecart := position_locale - repere.origin
			_hors_ruban = absf(ecart.dot(repere.basis.x)) > _demi_largeur_piste or ecart.dot(repere.basis.y) < -0.75
			haut = (piste_gravite.global_basis * repere.basis.y).normalized()
	if not piste_gravite and up_direction == Vector3.UP:
		return
	var ancien_haut := global_basis.y.normalized()
	if not ancien_haut.is_equal_approx(haut):
		# Transporte le cap sur le nouveau plan tangent sans lacet Monde.
		var rotation_gravite := Quaternion(ancien_haut, haut)
		if ancien_haut.dot(haut) < -0.99999:
			rotation_gravite = Quaternion(global_basis.z.normalized(), PI)
		var avant := rotation_gravite * -global_basis.z
		global_basis = Basis.looking_at(avant.slide(haut).normalized(), haut)
		if au_sol:
			velocity = rotation_gravite * velocity
			normale_sol = rotation_gravite * normale_sol
	up_direction = haut


func _abscisse_initiale(courbe: Curve3D, position_locale: Vector3, longueur: float) -> float:
	var distance := courbe.get_closest_offset(position_locale)
	var repere: Transform3D = piste_gravite.call("repere", distance)
	var haut := (piste_gravite.global_basis * repere.basis.y).normalized()
	if haut.dot(global_basis.y) > 0.98:
		return distance
	# Le repère de départ / checkpoint départage des rubans superposés.
	# Une orientation opposée pénalise la branche de passage même si elle est
	# légèrement plus proche que le véritable ruban du checkpoint.
	var meilleur_score := repere.origin.distance_squared_to(position_locale) + 9.0 * (1.0 - haut.dot(global_basis.y))
	var nombre := maxi(1, ceili(longueur))
	for i in nombre:
		var debut := i * longueur / nombre
		var fin := (i + 1) * longueur / nombre
		var candidat := _projeter_piste(courbe, position_locale, debut, fin, longueur)
		var ecart := courbe.sample_baked(candidat).distance_squared_to(position_locale)
		if ecart >= meilleur_score:
			continue
		repere = piste_gravite.call("repere", candidat)
		haut = (piste_gravite.global_basis * repere.basis.y).normalized()
		var score := ecart + 9.0 * (1.0 - haut.dot(global_basis.y))
		if score < meilleur_score:
			meilleur_score = score
			distance = candidat
	return distance


func _projeter_piste(courbe: Curve3D, pos: Vector3, debut: float, fin: float, longueur: float) -> float:
	if not courbe.closed:
		debut = clampf(debut, 0.0, longueur)
		fin = clampf(fin, 0.0, longueur)
	var nombre := maxi(1, ceili((fin - debut) / 0.5))
	var distance := debut
	var meilleur_ecart := INF
	var a := courbe.sample_baked(fposmod(debut, longueur) if courbe.closed else debut)
	for i in nombre:
		var suivante := lerpf(debut, fin, float(i + 1) / nombre)
		var b := courbe.sample_baked(fposmod(suivante, longueur) if courbe.closed else suivante)
		var segment := b - a
		var poids := 0.0
		if segment.length_squared() > 0.000001:
			poids = clampf((pos - a).dot(segment) / segment.length_squared(), 0.0, 1.0)
		var ecart := pos.distance_squared_to(a + segment * poids)
		if ecart < meilleur_ecart:
			meilleur_ecart = ecart
			distance = suivante - (1.0 - poids) * (fin - debut) / nombre
		a = b
	return fposmod(distance, longueur) if courbe.closed else distance


func _accelerer(delta: float, gaz: float, frein: float) -> void:
	if not au_sol:
		return
	if paralyse:
		vitesse_avant = move_toward(vitesse_avant, 0, stats.freinage * delta)
		return
	var avec_turbo := turbo_actif()
	var vmax := stats.vitesse_max * facteur_glisse * multiplicateur_vitesse(avec_turbo)
	if not avec_turbo and (hors_piste or zones_lentes > 0 or (terrain_course and terrain_course.ralentit(global_position))):
		vmax *= stats.hors_piste
	# En descente, la pente pousse le kart et relève son plafond.
	vmax *= 1.0 + stats.bonus_descente * descente
	var pousse_pente := stats.gravite_pente * descente if vitesse_avant >= 0.0 else 0.0

	# Le turbo force les commandes dans le sens de conduite, sans jamais freiner le kart.
	var sens := sens_turbo() if turbo_actif() and ordre < 0 else 0
	if en_course and frein >= 0.5 and vitesse_avant > 0.5 and sens > 0:
		# Une plaque ne doit pas interdire de freiner avant l'épingle.
		turbo_restant = 0.0
		turbo_fin.emit()
		sens = 0
	if sens != 0:
		gaz = 1.0 if sens > 0 else 0.0
		frein = 1.0 if sens < 0 else 0.0

	if gaz > 0.05 and frein < 0.5:
		var cible := vmax * gaz
		if vitesse_avant < 0.0:
			vitesse_avant += (stats.freinage + (stats.turbo_acceleration if sens > 0 else 0.0)) * delta
		elif vitesse_avant < cible:
			var r := clampf(vitesse_avant / vmax, 0.0, 1.0)
			var poussee := maxf(1.0 - pow(r, stats.nervosite), stats.reprise_min)
			# La poussée s'éteint progressivement dans les derniers km/h.
			var acc := stats.acceleration * minf(poussee, sqrt(1.0 - r))
			if turbo_actif():
				acc += stats.turbo_acceleration
			vitesse_avant = minf(vitesse_avant + (acc + pousse_pente) * delta, cible)
		else:
			var retour := stats.retour_survitesse * (2.5 if hors_piste else 1.0)
			vitesse_avant = move_toward(vitesse_avant, cible, retour * delta)
	elif frein > 0.05:
		if vitesse_avant > 0.5:
			vitesse_avant = move_toward(vitesse_avant, 0.0, stats.freinage * frein * delta)
		elif sens < 0:
			vitesse_avant = move_toward(vitesse_avant, -vmax,
					(stats.acceleration + stats.turbo_acceleration) * delta)
		else:
			vitesse_avant = move_toward(vitesse_avant, -stats.vitesse_arriere * frein,
					stats.acceleration * 0.7 * delta)
	else:
		# Sans gaz, la pente compense le frein moteur, et une pente raide fait même rouler le kart.
		var pente_nette := pousse_pente - stats.frein_moteur
		if pente_nette < 0.0:
			vitesse_avant = move_toward(vitesse_avant, 0.0, -pente_nette * delta)
		elif vitesse_avant < vmax:
			vitesse_avant = minf(vitesse_avant + pente_nette * delta, vmax)
		if vitesse_avant > vmax:
			vitesse_avant = move_toward(vitesse_avant, vmax, stats.retour_survitesse * delta)


func _tourner(delta: float) -> void:
	if _saut_en_cours:
		return
	var taux: float  # degrés par seconde, positif = vers la droite
	if derape:
		var serre := volant * sens_derapage
		var butee := stats.derapage_serre if serre >= 0.0 else stats.derapage_ouvert
		taux = sens_derapage * lerpf(stats.derapage_neutre, butee, absf(serre))
	else:
		taux = volant * stats.braquage * stats.facteur_braquage(ratio_vitesse())
		# Pas de rotation sur place, et direction inversée en marche arrière.
		taux *= clampf(absf(vitesse_avant) / 3.0, 0.0, 1.0) * signf(vitesse_avant)
	if stats.sous_virage > 0.0:
		taux *= 1.0 - stats.sous_virage * smoothstep(0.65, 1.0, ratio_vitesse())
	if not au_sol:
		taux *= stats.controle_air
	_taux_lacet = lerpf(_taux_lacet, taux, 1.0 - exp(-stats.reactivite_lacet * delta))
	var angle := -deg_to_rad(_taux_lacet) * delta
	if piste_gravite:
		rotate_object_local(Vector3.UP, angle)
	else:
		rotate_y(angle)


func _adherer(delta: float) -> void:
	var adherence := stats.derapage_adherence if derape else stats.adherence
	if not au_sol:
		adherence *= 0.15
	elif _sur_glace:
		adherence *= 0.92 if derape else 0.85
	var cible := 0.0
	if derape:
		cible = -sens_derapage * stats.derapage_glisse * vitesse_avant
	vitesse_laterale = lerpf(vitesse_laterale, cible, 1.0 - exp(-adherence * delta))


func _gerer_derapage(delta: float, direction: float) -> void:
	if not commandes.derapage or bloque:
		_delai_derapage = -1.0
		if derape:
			_finir_derapage()
		return
	if derape:
		if vitesse_avant < stats.derapage_vitesse_min * 0.5:
			_annuler_derapage()
			return
		if au_sol:
			var serre := maxf(direction * sens_derapage, 0.0)
			charge += delta * (1.0 + stats.bonus_charge_serre * serre)
			var nouveau := stats.palier_pour(charge)
			if nouveau != palier:
				palier = nouveau
				derapage_palier.emit(palier)
		return

	if not _saut_en_cours and _delai_derapage >= 0.0:
		_delai_derapage -= delta
		if au_sol:
			_essayer_derapage(direction)


func _essayer_derapage(direction: float) -> void:
	if _delai_derapage < 0.0 or absf(direction) < stats.derapage_seuil_direction:
		return
	if vitesse_avant < stats.derapage_vitesse_min:
		return
	_delai_derapage = -1.0
	derape = true
	sens_derapage = 1 if direction > 0.0 else -1
	# Le dérapage commence sur l'arc neutre : la touche tenue le resserre ensuite progressivement.
	volant = 0.0
	derapage_debut.emit(sens_derapage)


func _finir_derapage() -> void:
	var gain := palier
	_annuler_derapage()
	if gain > 0:
		turbo(stats.paliers_turbo[mini(gain, stats.paliers_turbo.size()) - 1])
		if gain >= stats.paliers_charge.size():
			aura.derapage_max(self)


func _annuler_derapage() -> void:
	_delai_derapage = -1.0
	if derape:
		derape = false
		derapage_fin.emit(palier)
	sens_derapage = 0
	charge = 0.0
	palier = 0


func _gerer_turbo(delta: float) -> void:
	if turbo_restant > 0.0:
		turbo_restant -= delta
		if turbo_restant <= 0.0:
			turbo_restant = 0.0
			turbo_fin.emit()


func _atterrir(force: float, direction: float) -> void:
	if force > 1.0 or _saut_en_cours:
		atterrissage.emit(force)
	var amorce := _saut_en_cours
	if commandes.derapage and not _maintien_derapage_consomme and not derape and not bloque:
		# La chute tient lieu de saut. Consommer le maintien même si le dérapage échoue.
		_maintien_derapage_consomme = true
		_delai_derapage = stats.derapage_tolerance
		amorce = true
	if _saut_en_cours:
		_saut_en_cours = false
		if is_zero_approx(direction):
			volant = 0.0
	if amorce:
		_essayer_derapage(direction)


func _traiter_chocs(vitesse_avant_choc: Vector3, delta: float) -> void:
	if _reprendre_glisse(vitesse_avant_choc, delta):
		return
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var n := collision.get_normal()
		if n.dot(up_direction) > cos(floor_max_angle):
			continue
		var impact := -vitesse_avant_choc.dot(n)
		if impact < 1.5:
			continue
		var autre := collision.get_collider()
		if autre is Kart:
			var part := (autre as Kart).stats.poids / (stats.poids + (autre as Kart).stats.poids)
			pousser(n * impact * part * 1.3)
			(autre as Kart).pousser(-n * impact * (1.0 - part) * 1.3)
		else:
			var frontal := clampf(impact / maxf(vitesse_avant_choc.length(), 1.0), 0.0, 1.0)
			velocity *= 1.0 - stats.perte_mur * frontal
			velocity += n * impact * stats.rebond_mur
			if derape and frontal > 0.6:
				_annuler_derapage()
		choc.emit(impact, n)
		break


## Le glissement de CharacterBody peut annuler la vitesse entre deux pans
## presque alignés. Récupérer seulement la tangente que la capsule peut suivre.
func _reprendre_glisse(approche: Vector3, delta: float) -> bool:
	if not au_sol or get_slide_collision_count() == 0:
		return false
	var plan := approche.slide(normale_sol)
	var vitesse := plan.length()
	if vitesse < 4.0:
		return false
	var opposition := 0.0
	var paroi := Vector3.ZERO
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		var normale := contact.get_normal()
		if normale.dot(up_direction) > cos(floor_max_angle):
			continue
		var corps := contact.get_collider()
		if absf(normale.dot(up_direction)) > 0.12 or not corps is StaticBody3D or corps is AnimatableBody3D:
			return false
		var laterale := normale.slide(normale_sol).normalized()
		var frein := -plan.dot(laterale)
		if frein > vitesse * 0.21:
			return false
		if frein > opposition:
			opposition = frein
			paroi = laterale
	if paroi == Vector3.ZERO:
		return false
	if velocity.slide(normale_sol).length() >= vitesse * 0.35:
		if opposition >= 1.5:
			return false
		# Sous le seuil du rebond, le frottement freine quand même le kart.
		velocity *= exp(-1.5 * delta)
		return true
	# Rentrer de quelques degrés dans la voie pour passer le pan suivant.
	var glisse := (plan.slide(paroi) + paroi * vitesse * 0.06).limit_length(vitesse) * 0.90
	# Laisser une marge à la sonde au-dessus du sol triangulé.
	if test_move(global_transform.translated(normale_sol * 0.008), glisse * delta):
		return false
	velocity = glisse
	if opposition >= 1.5:
		choc.emit(opposition, paroi)
	return true


## Sonde le sol par un rayon sous le kart : plus stable que is_on_floor() sur les
## jointures de maillage, et donne la normale et la surface (groupe « hors_piste »).
func _sonder_sol() -> void:
	_sur_glace = false
	if not au_sol and not is_on_floor():
		normale_sol = up_direction
		hors_piste = false
		return
	var haut := up_direction
	var axe_sonde := haut if piste_gravite else global_basis.y
	_rayon_sol.from = global_position + axe_sonde * 0.5
	_rayon_sol.to = global_position - axe_sonde * distance_sonde
	_rayon_sol.collision_mask = collision_mask
	var touche := get_world_3d().direct_space_state.intersect_ray(_rayon_sol)
	# La sonde prolonge un contact existant sur une jointure. Une fois en l'air,
	# seul le contact de move_and_slide() peut faire atterrir le kart.
	var rayon_sur_sol := not touche.is_empty() and (touche.normal as Vector3).dot(haut) > cos(floor_max_angle)
	if not is_on_floor() and (touche.is_empty() or (piste_gravite and not rayon_sur_sol)):
		# En montée, la capsule horizontale porte par son nez : le rayon central
		# peut manquer le sol alors que le volume le touche encore. Prolonger ce
		# contact sur le même plan, sans retenir le kart à la sortie d'un tremplin.
		if test_move(global_transform, -haut * 0.05, _contact_sol):
			var n := _contact_sol.get_normal()
			if n.dot(haut) > cos(floor_max_angle) and n.dot(normale_sol) > 0.999:
				return
		au_sol = false
		normale_sol = haut
		hors_piste = false
		return
	au_sol = true
	if touche.is_empty() or (piste_gravite and not rayon_sur_sol):
		normale_sol = get_floor_normal()
		hors_piste = false
		return
	var n: Vector3 = touche.normal
	normale_sol = n if rayon_sur_sol else haut
	if not piste_gravite and test_move(global_transform, -haut * 0.05, _contact_sol):
		# Sur un dévers triangulé, le rayon central peut lire un triangle raide
		# pendant que le nez ou l'arrière de la capsule porte sur son voisin.
		# Construire la vitesse sur l'appui du volume évite de plonger dans
		# ce triangle puis d'être repoussé à la prochaine étape physique.
		var appui := _contact_sol.get_normal()
		if appui.dot(haut) > cos(floor_max_angle):
			# Une arête de dalle peut donner à la capsule une normale oblique
			# au-dessus d'un sol plat. Confirmer ce seul cas au point d'appui ;
			# un triangle voisin réellement incliné garde sa normale de volume.
			# La face confirmée doit appartenir à la forme touchée : un sol
			# aperçu derrière un tremplin ne remplace jamais son appui.
			# Conserver aussi l'appui de bord pendant une reprise hors piste.
			if (n.is_equal_approx(haut) and appui.dot(n) < 0.999
					and not (touche.collider is Node and (touche.collider as Node).is_in_group("hors_piste"))):
				var point := _contact_sol.get_position()
				_rayon_sol.from = point + haut * 0.2
				_rayon_sol.to = point - haut * 0.2
				var surface := get_world_3d().direct_space_state.intersect_ray(_rayon_sol)
				if (not surface.is_empty() and surface.collider == _contact_sol.get_collider()
						and int(surface.shape) == _contact_sol.get_collider_shape_index()
						and (surface.normal as Vector3).is_equal_approx(n)):
					appui = n
			normale_sol = appui
	var sol: Object = touche.collider
	hors_piste = sol is Node and (sol as Node).is_in_group("hors_piste")
	_sur_glace = sol is Node and (sol as Node).is_in_group("sol_glace")


func _surveiller_retour(delta: float) -> void:
	# Course surveille les sorties de ruban dans son propre repère.
	var dans_le_vide := not piste_gravite and global_position.y < altitude_chute
	if commandes.retour_appui or (dans_le_vide and tombe.get_connections().is_empty()):
		replacer()
		return
	if dans_le_vide:
		if not _chute_signalee:
			_chute_signalee = true
			tombe.emit()
		return
	_minuteur_retour -= delta
	if not en_course and au_sol and not hors_piste and _minuteur_retour <= 0.0 and normale_sol.dot(up_direction) > 0.9:
		_minuteur_retour = 0.5
		_point_retour = global_transform
