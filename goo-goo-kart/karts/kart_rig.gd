## Visuel du kart : instancie le modèle du skin et l'anime d'après l'état du Kart parent.
## Tout est cosmétique : inclinaison au sol, angle de dérapage, roulis et tangage à ressort,
## écrasement au saut et à l'atterrissage, roues, pilote qui regarde dans le virage.
class_name KartRig
extends Node3D

signal modele_change(modele: Node3D)

const LIVREES := preload("res://karts/livrees/medailles.gd")
const SELECTION := preload("res://karts/livrees/selection.gd")

@export_group("Ressorts")
## Raideur et amortissement des ressorts de caisse : plus raide = plus sec, moins amorti = plus élastique.
@export var raideur := 180.0
@export var amortissement := 14.0
@export_group("Amplitudes (degrés)")
@export var roulis_virage := 7.0
@export var roulis_derapage := 9.0
@export var tangage_acceleration := 4.0
@export var braquage_roues := 28.0
@export var contre_braquage := 18.0
@export var tete_virage := 35.0
@export var penche_pilote := 10.0
@export_group("Écrasement")
@export var ecrasement_saut := 0.18
@export var ecrasement_atterrissage := 0.012
@export_group("Danse")
## Déhanchés par seconde : un balancement à gauche puis à droite.
@export var tempo_danse := 1.0
@export var roulis_danse := 13.0
@export var lacet_danse := 9.0
@export var pilote_danse := 18.0
@export var tete_danse := 12.0

## Pilote touché par DJ Alpinus : la caisse se déhanche en rythme.
var danse := false

var dore := false
## Livrée de référence renseignée avant ready. Les livrées personnalisées priment sur dore.
var medaille: String = ""
## Apparence humaine reçue à l'apparition, distincte du rôle des bots médaillés.
var livree := "standard"
var kart: Kart
var modele: Node3D
var corps: Node3D
var pilote: Node3D
var tete: Node3D
## Pivots des roues par nom (WheelFL...) et leur maillage qui tourne.
var roues := {}
var maillages_roues := {}
var rayons_roues := {}

var _normale := Vector3.UP
var _normale_contact := Vector3.UP
var _lacet := 0.0
var _rotation_roues := 0.0
var _vitesse_precedente := 0.0
var _ressorts := {}
var _danse := 0.0
var _temps_danse := 0.0
var _tete_repos := 0.0
var _position_chassis := Vector3.ZERO
var _debattement := 0.0
var _fantome_visuel: RefCounted


func _ready() -> void:
	kart = get_parent() as Kart
	assert(kart != null, "KartRig doit être enfant d'un Kart")
	# Échantillonne le châssis après la conduite ou la pose du tampon réseau.
	process_physics_priority = 1
	kart.replace.connect(_recaler_suspension)
	_recaler_suspension()
	kart.saut.connect(func(): _impulsion("ecrasement", -ecrasement_saut * 10.0))
	kart.atterrissage.connect(func(force: float):
		_impulsion("ecrasement", minf(force, 15.0) * ecrasement_atterrissage * 10.0))
	kart.derapage_palier.connect(func(_p: int): _impulsion("ecrasement", 0.8))
	kart.turbo_debut.connect(func(_d: float): _impulsion("tangage", 3.0))
	kart.choc.connect(func(force: float, _n: Vector3): _impulsion("roulis", force * 0.08))
	charger_skin(kart.skin)
	set_process(kart.fantome)


## Change le modèle et les couleurs (peut être appelé en jeu).
## La couleur du joueur ne modifie aucune ressource partagée.
func appliquer_couleur() -> void:
	if _fantome_visuel:
		_fantome_visuel.restaurer()
	if LIVREES.LIVREES.has(medaille):
		LIVREES.appliquer(modele, medaille)
	elif dore:
		for piece: MeshInstance3D in modele.get_node("Body").find_children("*", "MeshInstance3D", true, false):
			for surface in piece.mesh.get_surface_count():
				piece.set_surface_override_material(surface, preload("res://karts/or.tres"))
	elif SELECTION.appliquer(modele, livree):
		pass
	else:
		var teinte := KartSkin.new()
		teinte.couleurs["Paint"] = kart.couleur
		teinte.appliquer(modele)
	if kart.fantome:
		if _fantome_visuel == null:
			_fantome_visuel = preload("res://karts/livrees/fantome_visuel.gd").new()
			if kart.has_meta("record_personnel"):
				_fantome_visuel.opacite_loin = 0.58
				_fantome_visuel.opacite = _fantome_visuel.opacite_loin
		_fantome_visuel.configurer(modele)


func _process(delta: float) -> void:
	if _fantome_visuel:
		_fantome_visuel.actualiser(kart, delta)


func charger_skin(skin: KartSkin) -> void:
	if modele:
		modele.queue_free()
	if skin:
		modele = skin.instancier()
	else:
		modele = preload("res://karts/visual/modele_googoo.tscn").instantiate()
	add_child(modele)
	appliquer_couleur()
	corps = modele.get_node_or_null("Body")
	pilote = modele.get_node_or_null("Body/Driver")
	tete = modele.get_node_or_null("Body/Driver/Head")
	_tete_repos = tete.rotation.x if tete else 0.0
	roues.clear()
	maillages_roues.clear()
	for nom in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		var pivot := modele.get_node_or_null(nom) as Node3D
		if pivot == null:
			push_warning("Modèle de kart sans %s" % nom)
			continue
		roues[nom] = pivot
		var maillage := pivot.get_node_or_null("Mesh") as Node3D
		maillages_roues[nom] = maillage if maillage else pivot
		# Contrat : origine du modèle au sol, pivot au centre de la roue => hauteur = rayon.
		rayons_roues[nom] = maxf(pivot.position.y, 0.1)
	modele_change.emit(modele)


func _physics_process(delta: float) -> void:
	if kart == null or modele == null:
		return
	var vitesse := kart.vitesse_avant
	_actualiser_suspension(delta)

	# Sur les pistes magnétiques, le parent fournit déjà le roulis, même en réseau.
	var inclinaison := Quaternion.IDENTITY
	if not kart.piste_gravite:
		var cible_normale := kart.normale_sol if kart.au_sol else Vector3.UP
		# Deux filtres gardent le même ordre de retard que l'ancien filtre à
		# 10/s, tout en absorbant le changement de normale entre deux triangles.
		var suivi := 1.0 - exp(-18.0 * delta)
		_normale_contact = _normale_contact.lerp(cible_normale, suivi).normalized()
		_normale = _normale.lerp(_normale_contact, suivi).normalized()
		var haut_local := (kart.global_basis.inverse() * _normale).normalized()
		var axe := Vector3.UP.cross(haut_local)
		if axe.length() > 0.0001:
			inclinaison = Quaternion(axe.normalized(), Vector3.UP.angle_to(haut_local))

	# Le nez reste engagé, même lorsqu'on ouvre la trajectoire au volant.
	var cible_lacet := 0.0
	if kart.derape:
		var serre := clampf(kart.volant * kart.sens_derapage, -1.0, 1.0)
		cible_lacet = -kart.sens_derapage * deg_to_rad(
				kart.stats.derapage_angle_visuel + serre * kart.stats.derapage_angle_variation)
	else:
		cible_lacet = -clampf(kart.vitesse_laterale * 0.04, -0.3, 0.3)
	_lacet = lerp_angle(_lacet, cible_lacet, 1.0 - exp(-9.0 * delta))

	# La danse monte et retombe en douceur, et repart toujours du centre.
	_danse = move_toward(_danse, 1.0 if danse else 0.0, 4.0 * delta)
	_temps_danse = _temps_danse + delta if _danse > 0.0 else 0.0
	var balancement := sin(_temps_danse * TAU * tempo_danse) * _danse
	var hochement := sin(_temps_danse * TAU * tempo_danse * 2.0) * _danse
	basis = Basis(inclinaison) * Basis(Vector3.UP, _lacet + balancement * deg_to_rad(lacet_danse))
	if kart.en_course:
		basis *= kart.aura.rotation_figure()

	# Roulis (la caisse part vers l'extérieur) et tangage (le nez se lève à l'accélération).
	var acceleration := (vitesse - _vitesse_precedente) / maxf(delta, 0.0001)
	_vitesse_precedente = vitesse
	var ratio := clampf(absf(kart.ratio_vitesse()), 0.0, 1.0)
	var cible_roulis := kart.volant * deg_to_rad(roulis_virage) * ratio
	if kart.derape:
		cible_roulis = kart.sens_derapage * deg_to_rad(roulis_derapage)
	var cible_tangage := clampf(acceleration * 0.02, -1.0, 1.0) * deg_to_rad(tangage_acceleration)
	var roulis := _ressort("roulis", cible_roulis, delta)
	var tangage := _ressort("tangage", cible_tangage, delta)
	var ecrasement := _ressort("ecrasement", 0.0, delta, 1.6)

	if corps:
		corps.rotation = Vector3(tangage, 0.0, roulis + balancement * deg_to_rad(roulis_danse))
		# La caisse s'écrase un peu à chaque temps, au bout du déhanché.
		var e := clampf(ecrasement * 0.1, -0.35, 0.35) + absf(balancement) * 0.07
		corps.scale = Vector3(1.0 + e * 0.6, 1.0 - e, 1.0 + e * 0.6)

	# Roues : rotation selon la distance parcourue, braquage et contre-braquage en dérapage.
	_rotation_roues += vitesse * delta
	var angle_braquage := -kart.volant * deg_to_rad(braquage_roues)
	if kart.derape:
		angle_braquage = kart.sens_derapage * deg_to_rad(contre_braquage)
	for nom in roues:
		var rayon: float = rayons_roues[nom]
		(maillages_roues[nom] as Node3D).rotation.x = -_rotation_roues / rayon
		if nom.begins_with("WheelF"):
			var pivot := roues[nom] as Node3D
			pivot.rotation.y = lerp_angle(pivot.rotation.y, angle_braquage, 1.0 - exp(-14.0 * delta))

	# Pilote : la tête regarde dans le virage, le buste penche vers l'intérieur.
	var regard := kart.volant
	if kart.derape:
		regard = kart.sens_derapage * 1.2
	if tete:
		tete.rotation.y = lerp_angle(tete.rotation.y, -regard * deg_to_rad(tete_virage), 1.0 - exp(-8.0 * delta))
		tete.rotation.x = _tete_repos + hochement * deg_to_rad(tete_danse)
	if pilote:
		# Le buste part à contretemps de la caisse.
		var penche := -regard * deg_to_rad(penche_pilote) - balancement * deg_to_rad(pilote_danse)
		pilote.rotation.z = lerp_angle(pilote.rotation.z, penche, 1.0 - exp(-8.0 * delta))


func _recaler_suspension() -> void:
	_position_chassis = kart.global_position
	_normale = kart.normale_sol if kart.au_sol else kart.up_direction
	_normale_contact = _normale
	_debattement = 0.0
	if position.y != 0.0:
		position.y = 0.0
		reset_physics_interpolation()


func _actualiser_suspension(delta: float) -> void:
	var origine := kart.global_position
	if kart.piste_gravite:
		# Sur le ruban, amortit les petites corrections de contact selon son haut local.
		# Limite le débattement du modèle à 3,5 cm au-dessus et au-dessous du châssis.
		if kart.au_sol:
			_debattement += (_position_chassis - origine).dot(kart.global_basis.y)
		_debattement = clampf(_debattement * exp(-24.0 * delta), -0.035, 0.035)
	else:
		# Le déplacement tangent est le relief voulu. Seules les corrections
		# perpendiculaires au sol alimentent la suspension cosmétique.
		if kart.au_sol:
			_debattement += (_position_chassis - origine).dot(_normale)
		_debattement = clampf(_debattement * exp(-18.0 * delta), -0.12, 0.12)
	if not is_equal_approx(position.y, _debattement):
		position.y = _debattement
	_position_chassis = origine


func _ressort(nom: String, cible: float, delta: float, souplesse := 1.0) -> float:
	var etat: Vector2 = _ressorts.get(nom, Vector2.ZERO)  # x = valeur, y = vitesse
	var force := (cible - etat.x) * raideur / souplesse - etat.y * amortissement / sqrt(souplesse)
	etat.y += force * delta
	etat.x += etat.y * delta
	_ressorts[nom] = etat
	return etat.x


func _impulsion(nom: String, vitesse: float) -> void:
	var etat: Vector2 = _ressorts.get(nom, Vector2.ZERO)
	etat.y += vitesse
	_ressorts[nom] = etat
