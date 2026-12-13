## Caméra de poursuite : suit le cap du kart avec un léger retard, s'écarte en dérapage,
## élargit le champ de vision avec la vitesse et au turbo, tremble aux chocs.
class_name KartCamera
extends Camera3D

@export var cible: Kart
## Couches du décor qui repoussent la caméra.
@export_flags_3d_physics var masque_collision := 1

var _cap := 0.0
var _decalage := 0.0
var _fov_turbo := 0.0
var _secousse := 0.0
var _secousse_effet := 0.0
var _hauteur_suivie := 0.0


func _ready() -> void:
	top_level = true
	# La cible fournit déjà sa pose interpolée pour cette image.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if cible:
		_brancher()


func suivre(kart: Kart) -> void:
	cible = kart
	_brancher()

func secouer(force: float) -> void:
	_secousse_effet = minf(.28, _secousse_effet + force)


func _brancher() -> void:
	var t := cible.get_global_transform_interpolated()
	_cap = _cap_de(t)
	_hauteur_suivie = t.origin.y
	cible.choc.connect(func(force: float, _n: Vector3): _secousse += force * cible.stats.camera_secousse_choc)
	cible.atterrissage.connect(func(force: float):
		_secousse += maxf(force - cible.stats.saut, 0.0) * cible.stats.camera_secousse_atterrissage)
	cible.replace.connect(func():
		var tr := cible.get_global_transform_interpolated()
		_cap = _cap_de(tr)
		_hauteur_suivie = tr.origin.y
		_decalage = 0.0
		_secousse = 0.0
		_secousse_effet = 0.0)


func _process(delta: float) -> void:
	if cible == null:
		return
	var t := cible.get_global_transform_interpolated()
	var vitesse := clampf(absf(cible.ratio_vitesse()), 0.0, 1.5)

	var stats := cible.stats
	var suivi := 1.0 - exp(-stats.camera_suivi_cap * delta)
	_cap = lerp_angle(_cap, _cap_de(t), suivi)
	_decalage = lerpf(_decalage, -cible.sens_derapage * stats.camera_decalage_derapage, suivi)
	_hauteur_suivie = lerpf(_hauteur_suivie, t.origin.y, 1.0 - exp(-stats.camera_suivi_hauteur * delta))

	# On absorbe le relief, sans prendre de retard latéral sur le kart en virage.
	var pivot := Vector3(t.origin.x, _hauteur_suivie, t.origin.z)
	var avant := Vector3.FORWARD.rotated(Vector3.UP, _cap)
	var droite := Vector3.RIGHT.rotated(Vector3.UP, _cap)
	var recul := stats.camera_distance + stats.camera_recul_vitesse * vitesse
	var avance_regard := stats.camera_regard_avance
	var pilote := cible.commandes as PlayerKartInput
	if is_current() and pilote and pilote.vue_arriere():
		avant = -avant
		droite = -droite
		avance_regard = 0.0
	var voulue := pivot - avant * recul + Vector3.UP * stats.camera_hauteur + droite * _decalage
	var regard := pivot + Vector3.UP * stats.camera_regard_hauteur + avant * avance_regard
	global_position = _eviter_decor(t.origin + Vector3.UP * stats.camera_regard_hauteur, voulue)
	look_at(regard, Vector3.UP)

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


static func _cap_de(t: Transform3D) -> float:
	var avant := -t.basis.z
	return atan2(-avant.x, -avant.z)
