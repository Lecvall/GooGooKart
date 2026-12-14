extends Node3D

@export var palette: StandardMaterial3D
@export var glace: ShaderMaterial

const Fusion := preload("res://arenes/fusion.gd")
const VITESSE_RUPTURE := 10.0
## Comme Kart._traiter_chocs, ignorer un simple frottement tangent.
const IMPACT_MIN := 1.5
## Les positions distantes arrivent à 20 Hz au minimum (karts/synchronisation.gd).
## À 30 Hz jusqu'à 32 m/s, deux pas couvrent au plus 1,07 m.
const DELAI_SYNCHRO := 0.05
const DISTANCE_SYNCHRO := 1.1
## Demi-axes de l'ellipse que les bots gardent entre eux et l'eau, centrée sur le trou.
const MARGE_TROU := Vector2(20.0, 15.5)

var blocs_brises := 0
var surveillance_eau := 0.0


func _ready() -> void:
	# Les GLB importent palette.tres et glace.tres. Le décor fixe est dessiné d'un
	# bloc ; les blocs de glace restent à part pour pouvoir disparaître.
	Fusion.fusionner(self, [$Paysage, $Pieces], false)
	for surface: MeshInstance3D in $Blocs.find_children("*", "MeshInstance3D", true, false):
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	$Eau.body_entered.connect(_tomber_a_l_eau)
	for i in $Blocs.get_child_count():
		var declencheur := $Blocs.get_child(i).get_node("Declencheur") as Area3D
		declencheur.monitoring = multiplayer.is_server()
	if DisplayServer.get_name() != "headless":
		_prechauffer()


func _tomber_a_l_eau(corps: Node3D) -> void:
	if not corps is Kart:
		# À pied, seule la vraie position du personnage peut déclencher la noyade.
		var arbre := get_parent().get_node_or_null("Venerarbre")
		if multiplayer.is_server() and arbre and corps in arbre.personnages.values():
			var id: int = arbre.personnages.find_key(corps)
			var volume := $Eau/Surface as CollisionShape3D
			var forme := volume.shape as BoxShape3D
			if AABB(-forme.size / 2, forme.size).grow(1.0).has_point(volume.to_local(corps.global_position)):
				get_node("../Combat").blesser(id, id, 100, "noyé", Vector3.ZERO, true)
		return
	if corps.get_meta("venerarbre_actif", false):
		return
	if not corps is Kart or not corps.visible or (not multiplayer.is_server() and not corps.is_multiplayer_authority()):
		return
	# La liste de l'Area3D peut encore contenir le kart pendant le pas de sa
	# téléportation. Écarter ces contacts anciens avec sa position actuelle.
	var surface := $Eau/Surface as CollisionShape3D
	var boite := surface.shape as BoxShape3D
	if not AABB(-boite.size / 2, boite.size).grow(1.0).has_point(surface.to_local(corps.global_position)):
		return
	if get_parent().has_node("Combat"):
		get_node("../Combat").tuer_par_decor(corps, "noyé")
	else:
		# Le dernier point posé peut être au fond du bassin. Choisir un départ
		# sur la rive plutôt que de réutiliser ce point et rester dans l'Area3D.
		var points := get_tree().get_nodes_in_group("points_reapparition")
		points.sort_custom(func(a: Node3D, b: Node3D):
			return a.global_position.distance_squared_to(corps.global_position) < b.global_position.distance_squared_to(corps.global_position))
		if not points.is_empty():
			corps.reapparaitre.call_deferred(points[0].global_transform)

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	for i in $Blocs.get_child_count():
		if blocs_brises & (1 << i):
			continue
		var bloc := $Blocs.get_child(i) as Node3D
		var declencheur := bloc.get_node("Declencheur") as Area3D
		for corps in declencheur.get_overlapping_bodies():
			if corps is Kart and corps.visible and _heurte_bloc(corps, bloc, delta):
				_briser_bloc(i)
				break
	surveillance_eau -= delta
	if surveillance_eau <= 0.0:
		surveillance_eau = 0.2
		# body_entered n'est pas réémis si une correction ou une réapparition
		# laisse le corps dans l'eau. Le serveur surveille aussi les clients.
		for corps in $Eau.get_overlapping_bodies():
			_tomber_a_l_eau(corps)


## Point à viser pour aller de « depart » à « arrivee » sans passer par le trou (bots).
func contourner(depart: Vector3, arrivee: Vector3) -> Vector3:
	var a := Vector2(depart.x, depart.z) / MARGE_TROU
	var b := Vector2(arrivee.x, arrivee.z) / MARGE_TROU
	if Geometry2D.get_closest_point_to_segment(Vector2.ZERO, a, b).length() >= 1.0:
		return arrivee
	# On longe l'ellipse du côté le plus court, en s'écartant si on est trop près.
	var sens := -1.0 if a.angle_to(b) < 0.0 else 1.0
	var etape := a.normalized().rotated(sens * minf(0.6, absf(a.angle_to(b)))) * maxf(1.1, minf(a.length(), b.length()))
	return Vector3(etape.x * MARGE_TROU.x, arrivee.y, etape.y * MARGE_TROU.y)


func _heurte_bloc(kart: Kart, bloc: Node3D, delta: float) -> bool:
	# Le capteur ne sert qu'à sélectionner les candidats. Balayer la capsule
	# vers la face réelle avec la vitesse précédant le rebond de move_and_slide.
	var vitesse := kart.vitesse_approche.slide(Vector3.UP)
	if not vitesse.is_finite() or vitesse.length() < VITESSE_RUPTURE:
		return false
	var trajet := vitesse * delta
	if not kart.is_multiplayer_authority():
		# L'état suivant peut déjà décrire la sortie du choc.
		trajet = (vitesse * DELAI_SYNCHRO).limit_length(DISTANCE_SYNCHRO)
	var choc := KinematicCollision3D.new()
	return (kart.test_move(kart.global_transform, trajet, choc)
		and bloc.is_ancestor_of(choc.get_collider())
		and -vitesse.dot(choc.get_normal()) >= IMPACT_MIN)


func _briser_bloc(indice: int) -> void:
	var masque := blocs_brises | (1 << indice)
	if masque == blocs_brises:
		return
	_diffuser_blocs(masque)


func reinitialiser_decor() -> void:
	if blocs_brises:
		_diffuser_blocs(0)


func _diffuser_blocs(masque: int) -> void:
	appliquer_blocs_brises(masque)
	var partie := get_parent()
	if not partie.has_node("Karts"):
		return
	for id in multiplayer.get_peers():
		if partie.get_node("Karts").has_node(str(id)):
			appliquer_blocs_brises.rpc_id(id, masque)


func synchroniser_decor(id: int) -> void:
	if blocs_brises:
		appliquer_blocs_brises.rpc_id(id, blocs_brises)


@rpc("authority", "reliable")
func appliquer_blocs_brises(masque: int) -> void:
	var changements := masque ^ blocs_brises
	blocs_brises = masque
	for i in $Blocs.get_child_count():
		if changements & (1 << i):
			var brise := (masque & (1 << i)) != 0
			var bloc := $Blocs.get_child(i) as Node3D
			for corps: StaticBody3D in bloc.find_children("*", "StaticBody3D", true, false):
				corps.collision_layer = 0 if brise else 1
			bloc.get_node("Declencheur").monitoring = not brise and multiplayer.is_server()
			bloc.visible = not brise


func _prechauffer() -> void:
	var vue := SubViewport.new()
	vue.size = Vector2i(16, 16)
	vue.own_world_3d = true
	add_child(vue)
	var camera := Camera3D.new()
	vue.add_child(camera)
	camera.position.z = 3
	for materiau: Material in [glace, palette]:
		var forme := MeshInstance3D.new()
		forme.mesh = BoxMesh.new()
		forme.material_override = materiau
		vue.add_child(forme)
		forme.position.x = -0.55 if materiau == glace else 0.55
	vue.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	vue.queue_free()
