## Caméra de poursuite : suit le cap du kart avec un léger retard, s'écarte en dérapage,
## élargit le champ de vision avec la vitesse et au turbo, tremble aux chocs.
class_name KartCamera
extends Camera3D

@export var cible: Kart:
	set(valeur):
		if cible == valeur:
			return
		if is_node_ready() and is_instance_valid(cible):
			cible.choc.disconnect(_sur_choc)
			cible.atterrissage.disconnect(_sur_atterrissage)
			cible.replace.disconnect(_recaler)
		cible = valeur
		if is_node_ready() and cible:
			_brancher()
## Couches du décor qui repoussent la caméra.
@export_flags_3d_physics var masque_collision := 1

var _repere_suivi := Basis.IDENTITY
var _decalage := 0.0
var _fov_turbo := 0.0
var _secousse := 0.0
var _secousse_effet := 0.0
var _position_precedente := Vector3.ZERO
var _retard_hauteur := 0.0
var _recalage := true
var _rig: KartRig


func _ready() -> void:
	top_level = true
	# La cible fournit déjà sa pose interpolée pour cette image.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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


func _process(delta: float) -> void:
	if cible == null:
		return
	var t := cible.get_global_transform_interpolated()
	var ancrage := t.origin
	if cible.piste_gravite and is_instance_valid(_rig):
		# La suspension et la caméra lisent la même pose de rendu.
		ancrage = _rig.get_global_transform_interpolated().origin
	var vitesse := clampf(absf(cible.ratio_vitesse()), 0.0, 1.5)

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
	var recul := stats.camera_distance + stats.camera_recul_vitesse * vitesse
	var avance_regard := stats.camera_regard_avance
	var pilote := cible.commandes as PlayerKartInput
	if is_current() and pilote and pilote.vue_arriere():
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

	_fov_turbo = lerpf(_fov_turbo, stats.camera_fov_turbo if cible.turbo_actif() else 0.0, 1.0 - exp(-6.0 * delta))
	fov = stats.camera_fov_base + stats.camera_fov_vitesse * minf(vitesse, 1.0) + _fov_turbo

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
