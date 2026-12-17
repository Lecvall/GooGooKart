extends Node3D

const Fusion := preload("res://arenes/fusion.gd")
const Mur := preload("res://modes/course/alpinus/pieces/mur.gd")
const GRAINE := 674901
const PERIODE := 3.8
const FRAPPE := 1.15
const NOTES := 6
@onready var piste: Path3D = get_parent()
@onready var scene: Node3D = $Animations
@onready var batteur: Node3D = $Animations/Batteur
@onready var caisson: Node3D = $Animations/Caisson
@onready var cible: Node3D = $Animations/Impacts/Cible
@onready var course := get_tree().get_first_node_in_group("gestion_course")
var projecteurs: Array[SpotLight3D] = []
@onready var porteur: Node3D = $Animations/Porteur
var notes: MultiMesh
var positions_notes := PackedVector3Array()
var ondes: Array[Node3D] = []
var tabliers: Array[AnimatableBody3D] = []
var public: Array[Node3D] = []
var confettis: Array[Node3D] = []
var lasers: Array[Node3D] = []
var temps := 0.0
var correction := 0.0
var phase := ""
var touches := {}
var repos := {}
var chutes: Array[Transform3D] = []
var frequences: Array[float] = []

# La courbe suit la gauche. Les deux passages ont la même altitude et la
# même longueur. Hors de l'îlot, conserver la position réelle du pilote.
func projeter(pos: Vector3) -> Vector3:
	if pos.z < -422 and pos.z > -602 and absf(pos.x) < 48:
		pos.x = -absf(pos.x)
	return pos

# Le replacement reprend la branche choisie et la hauteur instantanée du pont.
func retour(pose: Transform3D, droite: bool) -> Transform3D:
	var p := pose.origin
	if droite and p.z < -422 and p.z > -602 and absf(p.x) < 48:
		pose.origin.x = -p.x
		pose.basis = Basis.looking_at((-pose.basis.z).bounce(Vector3.RIGHT))
	for tablier in tabliers:
		var plan := Plane(tablier.global_basis.y.normalized(), tablier.global_position)
		var point = plan.intersects_ray(p + Vector3.UP*5, Vector3.DOWN)
		if point == null:
			continue
		var local := tablier.to_local(point)
		if absf(local.x) < 12 and local.z >= 0 and local.z <= tablier.get_child(1).position.z * 2:
			pose.origin = point + Vector3.UP*.25
			break
	return pose

func _ready() -> void:
	var alea := RandomNumberGenerator.new()
	alea.seed = GRAINE
	for i in NOTES:
		frequences.append(alea.randf_range(1.05, 1.64))
	for repere in $Animations/Impacts.get_children():
		chutes.append(scene.global_transform.affine_inverse() * repere.global_transform)
	for tablier in $Pont.get_children():
		tabliers.append(tablier)
		repos[tablier] = tablier.transform
	for effet in scene.get_children():
		repos[effet] = effet.transform
		if effet is SpotLight3D:
			projecteurs.append(effet)
		elif effet.name.begins_with("Laser"):
			lasers.append(effet)
		elif effet.name.begins_with("Confettis"):
			confettis.append(effet)
	public.assign($Animations/Public.get_children())
	positions_notes.resize(NOTES)
	notes = _lot($Animations/Note, NOTES)
	for i in 4:
		var onde: Node3D = $Animations/Onde if i == 0 else $Animations/Onde.duplicate()
		if i: scene.add_child(onde)
		ondes.append(onde)
	_collisions()
	Fusion.fusionner(self, [$"Pièces"])
	_animer()
	piste.reperes_generes.connect(_portes)

# Souder les sections contiguës en un seul ruban par type. Les transformations
# sont incorporées aux sommets, même pour une échelle non uniforme.
func _collisions() -> void:
	var rubans := {"Sol": PackedVector3Array(), "Rails": PackedVector3Array(), "Piliers": PackedVector3Array()}
	var inverse := global_transform.affine_inverse()
	var sol := StaticBody3D.new()
	sol.name = "Sol"
	add_child(sol)
	for piece in find_children("*", "MeshInstance3D", true, false):
		if not piece.has_method("faces_collision"):
			continue
		var faces: PackedVector3Array = piece.faces_collision()
		if faces.is_empty():
			continue
		var pose: Transform3D = inverse * piece.global_transform
		var type := "Rails" if piece is Mur else ("Piliers" if piece.modele.begins_with("Pilier") else "Sol")
		rubans[type].append_array(pose * faces)
		if type == "Sol":
			_epaisseur(sol, faces, pose)
	for nom in rubans:
		if rubans[nom].is_empty():
			continue
		var corps := sol
		if nom != "Sol":
			corps = StaticBody3D.new()
			corps.name = nom
			add_child(corps)
		var forme := ConcavePolygonShape3D.new()
		forme.backface_collision = true
		forme.set_faces(rubans[nom])
		_collision(corps, forme, Vector3.ZERO)

# Un prisme par triangle. Dans les dévers une dalle convexe commune
# aux deux triangles couperait le haut de la chaussée.
func _epaisseur(sol: StaticBody3D, faces: PackedVector3Array, pose: Transform3D) -> void:
	for i in range(0, faces.size(), 12):
		for j in [i,i+3]:
			var dalle := ConvexPolygonShape3D.new()
			var points := faces.slice(j,j+3)
			var centre := (points[0]+points[1]+points[2])/3
			for k in 3:
				points[k] = centre + (points[k]-centre)*1.012
				points.append(points[k]+Vector3.DOWN*1.14)
			dalle.points = pose * points
			_collision(sol, dalle, pose.basis * (Vector3.DOWN*.045))

func _portes() -> void:
	# La peinture est intégrée au sol, les marqueurs restent utilisables.
	for porte in piste.portes:
		porte.get_child(0).hide()

func _collision(corps: PhysicsBody3D, forme: Shape3D, pos: Vector3) -> void:
	var volume := CollisionShape3D.new()
	volume.shape = forme
	volume.position = pos
	corps.add_child(volume)

func _lot(modele: MeshInstance3D, nombre: int) -> MultiMesh:
	var lot := MultiMeshInstance3D.new()
	add_child(lot)
	modele.hide()
	lot.multimesh = MultiMesh.new()
	lot.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	lot.multimesh.mesh = modele.mesh
	lot.multimesh.instance_count = nombre
	return lot.multimesh

func _process(_delta: float) -> void:
	for i in public.size():
		public[i].position.y = .64*absf(sin(temps*4+i*1.35))
		public[i].position.x = .18*sin(temps*2.0+i)
	for i in lasers.size():
		var base: Transform3D = repos[lasers[i]]
		lasers[i].basis = base.basis.rotated(Vector3.UP, .31*sin(temps*1.65+i))
	for i in confettis.size():
		var p: Vector3 = repos[confettis[i]].origin
		confettis[i].position = Vector3(p.x+sin(temps*1.4+i)*3, p.y-6-i*6+fposmod(i*6-temps*3,18), p.z)
	var disco := $Animations/Disco
	disco.basis = repos[disco].basis.rotated(Vector3.UP, temps*.35)
	for spot: SpotLight3D in projecteurs:
		spot.light_energy = 4.0 + .6*sin(temps*3)

func _physics_process(delta: float) -> void:
	if course:
		var nouvelle: String = course.partie.phase
		if nouvelle != phase:
			phase = nouvelle
			if phase == "depart":
				temps = 0
				correction = 0
				touches.clear()
		if phase not in ["en_cours","balade"]: return
	temps += delta + clampf(correction, -delta*.08, delta*.08)
	correction = move_toward(correction,0,delta*.08)
	_animer()
	if course and multiplayer.is_server():
		if Engine.get_physics_frames()%12 == 0:
			for id: int in course.partie.places:
				if id > 1: caler.rpc_id(id,temps,phase)
		if phase == "en_cours":
			for id: int in course.pilotes:
				if course.actif(id):
					_tester(id,course.partie.get_node("Karts/"+str(id)).global_position)

@rpc("authority","unreliable_ordered")
func caler(horloge: float, etat: String) -> void:
	if etat != phase: return
	correction = horloge-temps
	if absf(correction) > .5:
		temps = horloge
		correction = 0

func _animer() -> void:
	for i in NOTES:
		var angle := temps*frequences[i]+i*2.35
		var note: Transform3D = repos[$Animations/Note]
		note.origin += Vector3(i*19,0,16*sin(angle+.39*sin(angle*.63)))
		positions_notes[i] = note.origin
		notes.set_instance_transform(i,scene.transform * note)
	var cycle := fmod(temps,4.0)
	var pose := chutes[int(temps/4)%chutes.size()]
	cible.global_transform = scene.global_transform * pose
	cible.visible = cycle < 2.45
	var hauteur := 19*(1-smoothstep(1.38,2.1,cycle)+smoothstep(2.78,3.54,cycle))
	var depart: Transform3D = repos[caisson]
	var vol := smoothstep(0,1.15,cycle)-smoothstep(3.35,4,cycle)
	caisson.transform = Transform3D(pose.basis * depart.basis,depart.origin.lerp(pose.origin+Vector3.UP*hauteur,vol))
	var coup := floori(temps/PERIODE)
	var age := fmod(temps,PERIODE)
	for i in 2:
		var bras: Node3D = batteur.get_node("Gauche" if i else "Droite")
		bras.rotation.x = .096
		if coup%2 == i:
			var impact := smoothstep(.88,FRAPPE,age)
			bras.rotation.x += .148*(smoothstep(0,.82,age)-impact)
			bras.rotation.x -= .054*(impact-smoothstep(FRAPPE,1.52,age))
	for i in ondes.size():
		var n := coup-i
		var avance := (temps-n*PERIODE-FRAPPE)*17
		ondes[i].visible = n >= 0 and avance >= 0 and avance <= 122
		ondes[i].transform = repos[$Animations/Onde].translated_local(Vector3(22*(n%2),0,avance))
	var h := 2.65*sin(temps*1.35)
	for i in tabliers.size():
		var tablier := tabliers[i]
		var pente := h/40 if i != 1 else -h/40
		var pose_pont: Transform3D = repos[tablier]
		pose_pont.origin.y += [0.0,h,-h][i%3]
		tablier.transform = pose_pont.rotated_local(Vector3.RIGHT, -atan(pente))
		tablier.get_child(0).scale.z = sqrt(1+pente*pente)
		for j in range(1,4):
			var volume: CollisionShape3D = tablier.get_child(j)
			volume.position.z = (volume.shape.size.z - .44)*.5*sqrt(1+pente*pente)
	porteur.get_node("Gauche").rotation.x = .034-h*.014
	porteur.get_node("Droite").rotation.x = .034+h*.014

func _tester(id: int, p: Vector3) -> void:
	if temps < touches.get(id,0.0): return
	p = scene.to_local(p)
	var perte := 0
	for i in NOTES:
		var note := positions_notes[i]
		if absf(p.x-note.x)<1.55 and absf(p.z-note.z)<2.2 and absf(p.y-note.y)<4:
			perte = 19
	var local := caisson.transform.affine_inverse()*p
	if absf(local.x)<5 and absf(local.z)<4.4 and local.y > -1.5 and local.y < 10:
		perte = 35
	for onde in ondes:
		var ecart: Vector3 = onde.transform.affine_inverse()*p
		if onde.visible and absf(ecart.x)<11.05 and absf(ecart.z)<1.55 and absf(ecart.y)<2.4:
			perte = 24
	if perte:
		touches[id] = temps + 1.1
		course.partie.get_node("Combat").paralyser_course(id,id,perte)
