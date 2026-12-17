extends Node
## Après KartCamera, anticiper les fortes variations de pente du col.
## La poursuite conserve ses collisions et son cap, y compris en vue arrière.
func _ready() -> void:
	process_priority = 1

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d() as KartCamera
	if not camera or not is_instance_valid(camera.cible):
		return
	var ancrage := camera.cible.get_global_transform_interpolated().origin + Vector3.UP * 0.7
	# Anticiper la plongée au col. Depuis le ras de la chaussée, le sommet
	# masquait toute la descente. La correction disparaît avant l'épingle.
	var col: Vector3 = get_parent().to_local(ancrage)
	if absf(col.x + 218) < 30 and col.z > -301 and col.z < -160:
		var approche := smoothstep(-301, -269, col.z) * (1.0 - smoothstep(-226,-160,col.z))
		var cadrage := 1.0 - smoothstep(13,30,absf(col.x+218))
		camera.global_position.y += 4.0 * approche * cadrage
	if absf(col.x + 158) < 20 and col.z > -327 and col.z < -159:
		var poids := smoothstep(-327,-294,col.z) * (1.0-smoothstep(-192,-159,col.z))
		_suivre_pente(camera, ancrage, col, poids * (1.0-smoothstep(12,20,absf(col.x+158))))
	if absf(col.x-5) < 11 and col.y < 104 and col.z > -191 and col.z < -32:
		# Viser la pente dès la chute et garder le même axe à la réception.
		var poids := (1.0-smoothstep(73,104,col.y)) * (1.0-smoothstep(-60,-32,col.z))
		_suivre_pente(camera, ancrage, col, poids, true)
	var cible := camera.to_local(ancrage)
	if cible.z >= -0.5:
		return
	# Conserver le kart dans la moitié centrale, même à la réception du puits.
	var angle := atan2(cible.y, -cible.z)
	var limite := deg_to_rad(camera.fov) * 0.15
	camera.rotate_object_local(Vector3.RIGHT, angle - clampf(angle, -limite, limite))

# Aligner le recul sur la chaussée en conservant le cap et la vue arrière.
func _suivre_pente(camera: KartCamera, ancrage: Vector3, col: Vector3, poids: float, puits := false) -> void:
	var piste := get_parent() as Path3D
	var d := piste.curve.get_closest_offset(col)
	if puits:
		# Le tronçon en l'air de la courbe sert au suivi de course uniquement.
		d = maxf(d, piste.curve.get_closest_offset(Vector3(5,68,-161)) + 6.0)
	var tangente := (piste.curve.sample_baked(d+6)-piste.curve.sample_baked(d-6)).normalized()
	var arriere := camera.global_basis.z.slide(Vector3.UP).normalized()
	arriere.y = arriere.dot(tangente) * tangente.y / maxf(0.25,1.0-tangente.y*tangente.y)
	var recul := arriere.normalized() * 7.6
	var haut := Vector3.UP.slide(arriere.normalized()).normalized()
	var visee := ancrage + haut * 1.1
	var position := camera.global_position.lerp(ancrage + recul + haut * 3.1, poids)
	camera.global_position = camera._eviter_decor(ancrage, position)
	var axe := visee - camera.global_position
	if axe.slide(Vector3.UP).length() > 0.2:
		camera.global_basis = camera.global_basis.slerp(Basis.looking_at(axe), poids)
