extends Node3D

const DISQUE := Vector3(0, 0, -6)
const RAYON := 6.0
const LEVE := 0.39
const NAVIGATION := preload("res://arenes/palais/navigation.gd")
const KNACKI := preload("res://assets/arenes/palais/jure.glb")
const VITRAIL := preload("res://assets/arenes/palais/vitrail.webp")
const TOC := preload("res://assets/arenes/palais/toc.wav")
const COUP := preload("res://assets/arenes/palais/coup.wav")

var precedent := -1.0
var dernier_elan := 0
var dernier_impact := 0
var dernier_toc := -1
var alerte := false
@onready var navigation := NAVIGATION.new($Volumes)
var rendu := DisplayServer.get_name() != "headless"
@onready var partie := get_parent()
@onready var voyant: StandardMaterial3D = $Anneau.mesh.material

func _ready() -> void:
	set_physics_process(partie.has_node("Combat"))
	if rendu:
		_installer_galeries()
		_prechauffer()

func _installer_galeries() -> void:
	var saucisse := KNACKI.instantiate()
	var modele: MeshInstance3D = saucisse.find_children("*","MeshInstance3D",true,false)[0]
	var jures: Array[Transform3D] = []
	for rang in 2:
		for i in 6:
			var p := Vector3(51.5+rang*3.8, 7.15+rang*2.7, -7+i*3.85+.9*rang)
			jures.append(Transform3D(Basis(Vector3.UP, -PI/2).scaled(Vector3.ONE*1.65),p))
	_lot(modele.mesh, jures, "Jures")
	saucisse.free()
	var verre := StandardMaterial3D.new()
	verre.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	verre.albedo_texture = VITRAIL
	var panneau := QuadMesh.new()
	panneau.size = Vector2(8.65,13.1)
	panneau.material = verre
	var fenetres: Array[Transform3D] = []
	for x in [-47,-33,33,47]:
		fenetres.append(Transform3D(Basis.IDENTITY, Vector3(x,13.4,-57.25)))
	for s in [-1,1]:
		for z in [-33.5,-14.5,4.5,23.5]:
			fenetres.append(Transform3D(Basis(Vector3.UP, -s*PI/2), Vector3(s*58.23,13,z)))
	_lot(panneau, fenetres, "Vitraux")

func _lot(mesh: Mesh, poses: Array[Transform3D], nom: String) -> void:
	var lot := MultiMesh.new()
	lot.transform_format = MultiMesh.TRANSFORM_3D
	lot.mesh = mesh
	lot.instance_count = poses.size()
	for i in poses.size():
		lot.set_instance_transform(i, poses[i])
	var noeud := MultiMeshInstance3D.new()
	noeud.multimesh = lot
	noeud.name = nom
	noeud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	$Galeries.add_child(noeud)

func _prechauffer() -> void:
	var vue := SubViewport.new()
	vue.size = Vector2i(16,16)
	vue.world_3d = get_world_3d()
	add_child(vue)
	var camera := Camera3D.new()
	vue.add_child(camera)
	camera.position = Vector3(0,30,50)
	camera.look_at(DISQUE)
	vue.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	vue.queue_free()

static func degats(distance: float) -> int:
	return roundi(100 * clampf((RAYON-distance)/(RAYON-3.5), 0, 1))

func _physics_process(_delta: float) -> void:
	if partie.phase != "en_cours":
		precedent = -1.0
		dernier_elan = 0
		dernier_impact = 0
		dernier_toc = -1
		alerte = false
		if rendu:
			$Pivot/Marteau.rotation.z = LEVE
			$Anneau.visible = false
		return
	var restant := maxf(0, (partie.fin_ms-Time.get_ticks_msec())*.001)
	_avancer(restant)

func _avancer(restant: float) -> void:
	# La phase diffusée par le serveur porte la même échéance sur chaque pair.
	# Un rattrapage de l'horloge ne doit jamais redoubler un coup.
	var prochain := floori(restant/20)*20
	var attente := restant-prochain
	var franchi := ceili(restant/20)*20
	alerte = prochain > 0 and attente > 0 and attente <= 3
	var impact := franchi > 0 and precedent > franchi and restant <= franchi and (
		dernier_impact == 0 or franchi < dernier_impact)
	# Le pic RMS de la voix arrive à 335 ms, juste avant le COUP du tribunal.
	if alerte and attente <= .35 and (dernier_elan == 0 or prochain < dernier_elan):
		dernier_elan = prochain
		var voix := partie.get_node_or_null("Voix")
		if voix:
			voix.marteau($Pivot/Marteau, $Pivot.to_local(to_global(DISQUE + Vector3.UP * 2)))
	if impact:
		dernier_impact = franchi
		if partie.serveur:
			_frapper()
	if rendu:
		var numero := ceili(restant)
		if alerte and (dernier_toc < 0 or numero < dernier_toc):
			dernier_toc = numero
			$Bruit.stream = TOC
			$Bruit.play()
		if impact:
			$Bruit.stream = COUP
			$Bruit.play()
		$Anneau.visible = alerte or (dernier_impact > 0 and dernier_impact-restant < .24)
		var eclat := .5+.5*cos(attente*TAU)
		var pulsation := 1.0+.045*eclat
		if $Anneau.visible:
			voyant.albedo_color = Color("#e01823").lerp(Color("#ffe156"),pow(eclat,3))
		$Anneau.scale = Vector3(pulsation,.48,pulsation)
		var angle := LEVE
		if alerte and attente < .35:
			angle = LEVE*(1.0-pow(1.0-attente/.35,2))
		elif franchi > 0 and (franchi == dernier_impact or franchi < partie.duree):
			angle = LEVE*smoothstep(.15,2.0,franchi-restant)
		$Pivot/Marteau.rotation.z = angle
		$Balance.rotation.z = .085*sin(restant*1.75)
	precedent = restant

func _frapper() -> void:
	var combat := partie.get_node("Combat")
	combat.effet.rpc(DISQUE+Vector3.UP*.4)
	for kart: Kart in partie.get_node("Karts").get_children():
		var id := int(str(kart.name))
		var ecart: Vector3 = (combat.pouvoirs.position_cible(id)-DISQUE).slide(Vector3.UP)
		var perte := degats(ecart.length())
		if perte > 0 and combat.pouvoirs.vulnerable(id, combat.pouvoirs.Menace.DECOR):
			combat.blesser(id,id,perte,"condamné",ecart.normalized()*6+Vector3.UP*4,true)

func contourner(depart: Vector3, arrivee: Vector3) -> Vector3:
	var etape := navigation.guider(depart,arrivee)
	if not alerte:
		return etape
	var a := Vector2(depart.x,depart.z-DISQUE.z)
	var b := Vector2(etape.x,etape.z-DISQUE.z)
	if a.length() < 7.5:
		var sortie := (a.normalized() if a.length() > .1 else Vector2.RIGHT)*10
		return DISQUE+Vector3(sortie.x,0,sortie.y)
	if a.distance_squared_to(b) > .01 and Geometry2D.get_closest_point_to_segment(Vector2.ZERO,a,b).length() < 7.5:
		var sens := -1.0 if a.angle_to(b) < 0 else 1.0
		var prochain := a.normalized().rotated(sens*.67)*10
		return DISQUE+Vector3(prochain.x,0,prochain.y)
	return etape
