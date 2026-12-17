## Caméra de poursuite : suit le cap du kart avec un léger retard, s'écarte en dérapage,
## élargit le champ de vision avec la vitesse et au turbo, tremble aux chocs.
class_name KartCamera
extends Camera3D

const TRAITS_VITESSE := preload("res://core/traits_vitesse.gd")
const REGLAGES := preload("res://core/commandes.gd")

@export var cible: Kart:
	set(valeur):
		if cible == valeur:
			return
		if is_node_ready() and is_instance_valid(cible):
			cible.choc.disconnect(_sur_choc)
			cible.atterrissage.disconnect(_sur_atterrissage)
			cible.replace.disconnect(_recaler)
		cible = valeur
		if is_node_ready():
			if cible:
				_brancher()
			else:
				_rig = null
				_effacer_vitesse()
## Couches du décor qui repoussent la caméra.
@export_flags_3d_physics var masque_collision := 1

var partie: Node
var _repere_suivi := Basis.IDENTITY
var _decalage := 0.0
var _intensite_vitesse := 0.0
var _fov_vitesse := 0.0
var _recul_vitesse := 0.0
var _traits: TRAITS_VITESSE
var _secousse := 0.0
var _secousse_effet := 0.0
var _position_precedente := Vector3.ZERO
var _retard_hauteur := 0.0
var _recalage := true
var _rig: KartRig
@onready var _commandes := get_node("/root/Commandes") as REGLAGES


func _ready() -> void:
	top_level = true
	# La cible fournit déjà sa pose interpolée pour cette image.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_commandes.effets_vitesse_changes.connect(_reglage_vitesse_change)
	if cible:
		_brancher()


func suivre(kart: Kart) -> void:
	cible = kart

func secouer(force: float) -> void:
	_secousse_effet = minf(.28, _secousse_effet + force)


func _brancher() -> void:
	_rig = cible.get_node_or_null("KartRig") as KartRig
	cible.choc.connect(_sur_choc)
	cible.atterrissage.connect(_sur_atterrissage)
	cible.replace.connect(_recaler)
	_recaler()


func _sur_choc(force: float, _normale: Vector3) -> void:
	_secousse += force * cible.stats.camera_secousse_choc


func _sur_atterrissage(force: float) -> void:
	_secousse += maxf(force - cible.stats.saut, 0.0) * cible.stats.camera_secousse_atterrissage


func _recaler() -> void:
	_recalage = true
	_secousse = 0.0
	_secousse_effet = 0.0
	_effacer_vitesse()


func _effacer_vitesse() -> void:
	_intensite_vitesse = 0.0
	_fov_vitesse = 0.0
	_recul_vitesse = 0.0
	if _traits:
		_traits.hide()
	if is_instance_valid(cible):
		fov = cible.stats.camera_fov_base


func _reglage_vitesse_change() -> void:
	if _commandes.effets_vitesse == REGLAGES.EffetsVitesse.DESACTIVES:
		_effacer_vitesse()


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_PAUSED:
		_effacer_vitesse()


func _actualiser_vitesse(delta: float, poursuite: bool) -> void:
	var niveau := _commandes.effets_vitesse
	if niveau == REGLAGES.EffetsVitesse.DESACTIVES:
		return
	if not poursuite or cible.course_bloquee or cible.vitesse_avant <= 0.5 \
			or _ecran_superpose():
		_effacer_vitesse()
		return
	var vitesse := cible.ratio_vitesse()
	var stats := cible.stats
	var turbo := cible.turbo_actif()
	# La vitesse absolue distingue les cylindrées à ratio égal, tandis que le
	# seuil relatif garde le début de l’accélération visuellement calme.
	var allure := smoothstep(0.58, 1.06, vitesse)
	var mouvement_camera := smoothstep(0.4, 0.9, vitesse)
	var intensite := allure * lerpf(0.18, 0.69, smoothstep(24.0, 50.0, cible.vitesse_avant))
	var boost := smoothstep(0.48, 0.94, vitesse) if turbo else 0.0
	intensite = maxf(intensite, boost)
	var force := 0.5 if niveau == REGLAGES.EffetsVitesse.LEGERS else 1.0
	var lissage := 1.0 - exp(-6.0 * delta)
	_intensite_vitesse = lerpf(_intensite_vitesse, intensite * force, lissage)
	var fov_turbo := stats.camera_fov_turbo if turbo else 0.0
	_fov_vitesse = lerpf(_fov_vitesse,
		force * (stats.camera_fov_vitesse * minf(vitesse, 1.0) * smoothstep(0.35, 0.7, vitesse)
			+ fov_turbo * smoothstep(0.4, 0.7, vitesse)), lissage)
	_recul_vitesse = lerpf(_recul_vitesse, force * stats.camera_recul_vitesse * mouvement_camera * minf(vitesse, 1.35), lissage)
	if not _traits and _intensite_vitesse > 0.005 and DisplayServer.get_name() != "headless":
		_traits = TRAITS_VITESSE.new()
		add_child(_traits)
	if _traits:
		var qualite_basse := _commandes.qualite >= 2 or get_viewport().scaling_3d_scale < 1.0
		_traits.actualiser(_intensite_vitesse, delta, qualite_basse)


func _ecran_superpose() -> bool:
	if not partie:
		return false
	if partie.phase not in ["balade", "en_cours"]:
		return true
	var hud: CanvasLayer = partie.hud
	return hud != null and (hud.salon_attente.is_visible_in_tree() or hud.resultats_refonte.is_visible_in_tree())


func _process(delta: float) -> void:
	if not is_instance_valid(cible):
		if _traits and _traits.visible:
			_effacer_vitesse()
		return
	var t := cible.get_global_transform_interpolated()
	var ancrage := t.origin
	if is_instance_valid(_rig):
		# La suspension et la caméra lisent la même pose de rendu.
		ancrage = _rig.get_global_transform_interpolated().origin

	var stats := cible.stats
	var suivi := 1.0 - exp(-stats.camera_suivi_cap * delta)
	var repere := _repere_de(t)
	if _recalage:
		_repere_suivi = repere
		_position_precedente = ancrage
		_retard_hauteur = 0.0
		_decalage = 0.0
		_recalage = false
	_repere_suivi = _repere_suivi.slerp(repere, suivi).orthonormalized()
	_decalage = lerpf(_decalage, -cible.sens_derapage * stats.camera_decalage_derapage, suivi)

	# On absorbe le relief, sans prendre de retard latéral sur le kart en virage.
	var haut := _repere_suivi.y
	_retard_hauteur += (_position_precedente - ancrage).dot(haut)
	_retard_hauteur *= exp(-stats.camera_suivi_hauteur * delta)
	_position_precedente = ancrage
	var pivot := ancrage + haut * _retard_hauteur
	var avant := -_repere_suivi.z
	var droite := _repere_suivi.x
	var pilote := cible.commandes as PlayerKartInput
	var conduite := pilote != null and is_current()
	var vue_arriere := conduite and pilote.vue_arriere()
	_actualiser_vitesse(delta, conduite and not pilote.suspendu and not vue_arriere)
	var recul := stats.camera_distance + _recul_vitesse
	var avance_regard := stats.camera_regard_avance
	if vue_arriere:
		avant = -avant
		droite = -droite
		avance_regard = 0.0
	var voulue := pivot - avant * recul + haut * stats.camera_hauteur + droite * _decalage
	var regard := pivot + haut * stats.camera_regard_hauteur + avant * avance_regard
	# La poursuite est lissée. Le rayon part du côté où se trouve réellement le pilote.
	global_position = _eviter_decor(t.origin + repere.y * stats.camera_regard_hauteur, voulue)
	var visee := (regard - global_position).normalized()
	if not visee.is_zero_approx():
		# La garde peut rapprocher la caméra jusqu'à une visée presque verticale.
		# Conserver son côté dans ce cas évite une bascule autour de la visée.
		var droite_vue := visee.cross(haut)
		if droite_vue.dot(droite) < 0.01:
			droite_vue = droite.slide(visee)
		if not droite_vue.is_zero_approx():
			global_basis = Basis.looking_at(visee, droite_vue.cross(visee).normalized())

	fov = stats.camera_fov_base + _fov_vitesse

	_secousse = maxf(_secousse - delta * 0.6, 0.0)
	_secousse_effet = maxf(_secousse_effet - delta * .85, 0.0)
	v_offset = clampf(minf(_secousse, .3) + sin(Time.get_ticks_msec() * .047) * _secousse_effet, -.3, .3)


## Rapproche la caméra si un décor (tremplin, mur) se trouve entre elle et le kart.
func _eviter_decor(depuis: Vector3, vers: Vector3) -> Vector3:
	var requete := PhysicsRayQueryParameters3D.create(depuis, vers, masque_collision, [cible.get_rid()])
	var touche := get_world_3d().direct_space_state.intersect_ray(requete)
	if touche.is_empty():
		return vers
	return touche.position + (touche.normal as Vector3) * 0.3


func _repere_de(t: Transform3D) -> Basis:
	if cible.piste_gravite:
		return t.basis.orthonormalized()
	var avant := -t.basis.z
	return Basis(Vector3.UP, atan2(-avant.x, -avant.z))
