extends Node3D

const TURBO := preload("res://modes/course/plaque_turbo.tscn")
const GRAINE := 674901
const PERIODE := 3.8
const FRAPPE := 1.15
const NOTES := 6
@onready var piste: Path3D = get_parent()
@onready var scene: Node3D = $Scene
@onready var batteur: Node3D = $Scene/Alpinus
@onready var caisson: Node3D = $Scene/Caisson
@onready var cible: Node3D = $Scene/Cible
@onready var course := get_tree().get_first_node_in_group("gestion_course")
var projecteurs: Array[SpotLight3D] = []
var porteur: Node3D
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
var alea := RandomNumberGenerator.new()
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
	if absf(p.x-185) < 12 and p.z >= -468 and p.z <= -308:
		var tablier := tabliers[0 if p.z < -428 else (1 if p.z < -348 else 2)]
		var plan := Plane(tablier.basis.y,tablier.position)
		pose.origin = plan.intersects_ray(p+Vector3.UP*5,Vector3.DOWN) + Vector3.UP*.25
	return pose

func _ready() -> void:
	alea.seed = GRAINE
	for i in NOTES:
		frequences.append(alea.randf_range(1.05, 1.64))
	for i in 32:
		var d := piste.curve.get_closest_offset(Vector3(-143,3,-190)) + alea.randf_range(0,200)
		chutes.append(piste.repere(d).translated_local(Vector3(alea.randf_range(-6,6),0,0)))
	for maillage: MeshInstance3D in [scene.get_node("Sol"), scene.get_node("Rails")]:
		var sol := StaticBody3D.new()
		sol.name = maillage.name
		add_child(sol)
		var forme := maillage.mesh.create_trimesh_shape()
		forme.backface_collision = true
		_collision(sol, forme, Vector3.ZERO)
		if maillage.name == &"Sol":
			# Un prisme par triangle. Dans les dévers, une dalle convexe
			# commune aux deux triangles couperait le haut de la chaussée.
			var faces := maillage.mesh.get_faces()
			for i in range(0, faces.size(), 12):
				for j in [i,i+3]:
					var dalle := ConvexPolygonShape3D.new()
					var points := faces.slice(j,j+3)
					var centre := (points[0]+points[1]+points[2])/3
					for k in 3:
						points[k] = centre + (points[k]-centre)*1.012
						points.append(points[k]+Vector3.DOWN*1.14)
					dalle.points = points
					_collision(sol, dalle, Vector3.DOWN*.045)
		else:
			# Prolonger la barrière au-dessus du néon lors des sauts.
			_collision(sol, forme, Vector3.UP*2.35)
	for i in 3:
		var modele: MeshInstance3D = scene.get_node("Bascule" if i == 1 else "Rampe")
		var tablier := AnimatableBody3D.new()
		tablier.sync_to_physics = false
		add_child(tablier)
		tablier.add_child(modele.duplicate())
		modele.hide()
		tablier.get_child(0).show()
		var longueur := 80.0 if i == 1 else 40.0
		for s in [-1,0,1]:
			var boite := BoxShape3D.new()
			boite.size = Vector3(22.1,1.2,longueur+0.44) if s == 0 else Vector3(0.65,5,longueur+0.44)
			_collision(tablier,boite,Vector3(s*11.325,-0.6 if s == 0 else 1.35,longueur/2))
		tabliers.append(tablier)
	positions_notes.resize(NOTES)
	notes = _lot($Scene/Note, NOTES)
	batteur.position = Vector3(0,0,-512)
	batteur.rotation.y = PI
	batteur.scale = Vector3.ONE * 54
	porteur = batteur.duplicate()
	add_child(porteur)
	porteur.position = Vector3(239,33,-388)
	porteur.rotation.y = PI/2
	porteur.scale = Vector3(100,62,63)
	for main in ["Gauche","Droite"]:
		batteur.get_node(main).scale.z = 3.0
		porteur.get_node(main).scale.z = 1.92
	for i in 4:
		var onde: Node3D = $Scene/Onde if i == 0 else $Scene/Onde.duplicate()
		if i: add_child(onde)
		ondes.append(onde)
	for fraction in [0.012,0.30,0.565,0.75,0.964]:
		var turbo := TURBO.instantiate()
		add_child(turbo)
		turbo.transform = piste.repere(piste.curve.get_baked_length()*fraction).translated_local(Vector3(0,.04,0))
	_decor()
	_animer()
	piste.reperes_generes.connect(_portes)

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

func _decor() -> void:
	for objet: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		for i in objet.mesh.get_surface_count():
			objet.mesh.surface_get_material(i).vertex_color_use_as_albedo = true
			objet.mesh.surface_get_material(i).vertex_color_is_srgb = false
	# Les premiers rangs suivent le bord réel de la chaussée, espacés
	# selon leur propre longueur pour ne pas s'empiler à la corde.
	var groupes := {}
	var debut := piste.curve.get_closest_offset(Vector3(266,6,-160))
	var fin := piste.curve.get_closest_offset(Vector3(147,6,-28))
	for s in [-1,1]:
		for rang in 4:
			var dernier := Vector3.INF
			var d := debut
			while d < fin:
				var repere: Transform3D = piste.repere(d)
				var p := repere * Vector3(s*(9.82+rang*2.85),0,0)
				var espacement := 2.85 if rang == 0 else 3.08
				if p.distance_to(dernier) >= espacement and piste.curve.get_closest_point(p).distance_to(p)>9.4:
					dernier = p
					p.y = 5.86+rang*.72
					var taille := alea.randf_range(1.13,1.43)
					var base := Basis.looking_at(repere.basis.x*s)
					base = base.rotated(Vector3.UP,alea.randf_range(-.29,.29))
					var pose := Transform3D(base.scaled(Vector3.ONE*taille),p)
					var cle := Vector2i(int((d-debut)/100),posmod(alea.randi_range(0,2)*2+int(d/34)+rang,6))
					if not groupes.has(cle): groupes[cle] = []
					groupes[cle].append(pose)
				d += .55
	for cle: Vector2i in groupes:
		var positions: Array = groupes[cle]
		var lot := _lot(scene.get_node("Public"+str(cle.y)),positions.size())
		for j in positions.size():
			lot.set_instance_transform(j,positions[j])
		var tribune: MultiMeshInstance3D = get_child(-1)
		tribune.visibility_range_end = 370
		public.append(tribune)
	for i in 3:
		var pluie: MeshInstance3D = scene.get_node("Pluie"+str(i))
		pluie.position = Vector3(200,8+6*i,-90)
		pluie.visibility_range_end = 180
		confettis.append(pluie)
	for i in 4:
		var laser: Node3D = $Scene/Laser if i == 0 else $Scene/Laser.duplicate()
		if i: add_child(laser)
		laser.position = Vector3(110 if i%2==0 else 296,21,-145+75*int(i/2))
		lasers.append(laser)
	for nom in ["Fleches","Guides","Spots","Onde","Note","Cible","Public0","Public1","Public2","Public3","Public4","Public5","Laser","Pluie0","Pluie1","Pluie2","Disco"]:
		var modele: MeshInstance3D = scene.get_node(nom)
		var mat: StandardMaterial3D = modele.mesh.surface_get_material(0).duplicate()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		modele.mesh.surface_set_material(0,mat)
	$Scene/Disco.position = Vector3(0,63,-338)
	$Scene/Disco.scale = Vector3.ONE*14
	for p in [Vector3(-143,65,-148),Vector3(185,104,-388),Vector3(185,42,-97)]:
		var boule := $Scene/Disco.duplicate()
		add_child(boule)
		boule.position = p
	for i in 2:
		var spot := SpotLight3D.new()
		add_child(spot)
		projecteurs.append(spot)
		spot.position = Vector3(16 if i else -16,38,-334)
		spot.rotation.x = -PI/2
		spot.spot_range = 56
		spot.spot_angle = 33
		spot.light_color = Color.HOT_PINK if i else Color.CYAN
		spot.light_energy = 4

func _process(_delta: float) -> void:
	for i in public.size():
		public[i].position.y = .64*absf(sin(temps*4+i*1.35))
		public[i].position.x = .18*sin(temps*2.0+i)
	for i in lasers.size():
		lasers[i].rotation.y = (1 if i%2==0 else -1)*PI/2 + .31*sin(temps*1.65+i)
	for i in confettis.size():
		confettis[i].position.y = 2+fposmod(i*6-temps*3,18)
		confettis[i].position.x = 200+sin(temps*1.4+i)*3
	$Scene/Disco.rotation.y = temps*.35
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
		var z := -66 + 16*sin(angle+.39*sin(angle*.63))
		positions_notes[i] = Vector3(-54+i*19,15,z)
		notes.set_instance_transform(i,Transform3D(Basis(Vector3.UP,PI/2),positions_notes[i]))
	var cycle := fmod(temps,4.0)
	var pose := chutes[int(temps/4)%chutes.size()]
	cible.transform = pose
	cible.visible = cycle < 2.45
	var hauteur := 19*(1-smoothstep(1.38,2.1,cycle)+smoothstep(2.78,3.54,cycle))
	var centre := Vector3(-143,44,-148)
	var vol := smoothstep(0,1.15,cycle)-smoothstep(3.35,4,cycle)
	caisson.transform = Transform3D(pose.basis,centre.lerp(pose.origin+Vector3.UP*hauteur,vol))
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
		var z := -422.0 + (temps-n*PERIODE-FRAPPE)*17
		ondes[i].visible = n >= 0 and z >= -422 and z <= -300
		ondes[i].position = Vector3(-11 if n%2==0 else 11,12,z)
	var h := 2.65*sin(temps*1.35)
	for i in 3:
		var tablier := tabliers[i]
		var pente := h/40 if i != 1 else -h/40
		tablier.position = Vector3(185,56+[0.0,h,-h][i],[-468,-428,-348][i])
		tablier.rotation.x = -atan(pente)
		tablier.get_child(0).scale.z = sqrt(1+pente*pente)
		for j in range(1,4):
			var volume: CollisionShape3D = tablier.get_child(j)
			var longueur := 80.0 if i == 1 else 40.0
			volume.position.z = longueur*.5*sqrt(1+pente*pente)
	porteur.get_node("Gauche").rotation.x = .034-h*.014
	porteur.get_node("Droite").rotation.x = .034+h*.014

func _tester(id: int, p: Vector3) -> void:
	if temps < touches.get(id,0.0): return
	var perte := 0
	for i in NOTES:
		var note := positions_notes[i]
		if absf(p.x-note.x)<1.55 and absf(p.z-note.z)<2.2 and absf(p.y-note.y)<4:
			perte = 19
	var local := caisson.transform.affine_inverse()*p
	if absf(local.x)<5 and absf(local.z)<4.4 and local.y > -1.5 and local.y < 10:
		perte = 35
	for onde in ondes:
		if onde.visible and absf(p.x-onde.position.x)<11.05 and absf(p.z-onde.position.z)<1.55 and absf(p.y-12)<2.4:
			perte = 24
	if perte:
		touches[id] = temps + 1.1
		course.partie.get_node("Combat").paralyser_course(id,id,perte)
