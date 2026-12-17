extends Node3D
## Horloge de la garnison, panneaux et mouvements du décor.
const PORTRAIT := preload("res://ui/vitrine/pilotes/vinaigre.webp")
const POLICE := preload("res://ui/hud/LiberationSans-Bold.ttf")
@onready var massif := get_node("../Massif")
@onready var course := get_tree().get_first_node_in_group("gestion_course")
@onready var piste: Path3D = get_parent()
const Danger := preload("res://modes/course/empire/danger.gd")
var dangers: Array[Danger] = []
var axes: Array[Vector3] = []
var carrieres: Array[Danger] = []
var touches := {}
var temps := 0.0
var phase := ""
var correction := 0.0
var feux: Array[MeshInstance3D] = []

func _ready() -> void:
	_panneaux()
	massif.get_node("BrasGarde").reparent(massif.get_node("Garde"))
	# À mi-chemin entre les turbos, décaler les annonces des postes voisins.
	var corniche := [69,139,209,281,353,425,497,569]
	for i in corniche.size():
		var rocher := _ajouter(Danger.Type.ROCHER,[corniche[i]],fmod(.45+i*1.79,3.65))
		rocher.periode = 3.65
	var mines := [864,1002,1138]
	for i in mines.size():
		var distance: int = mines[i]
		var pose: Transform3D = piste.repere(distance)
		axes.append((pose.basis.x + pose.basis.z*.83).slide(Vector3.UP).normalized())
		carrieres.append(_ajouter(Danger.Type.ROCHER,[distance],fmod(3.97+i*1.83,4.65)))
	_ajouter(Danger.Type.GRENADE, [1812,1860,1911,1962,2010], .7, massif.get_node("Garde"))
	_ajouter(Danger.Type.OBUS, [2980,3025,3070,3120,3172,3210], 1.35, massif.get_node("Tourelle"))
	_animer()

func _ajouter(nature: Danger.Type, sites: Array, retard: float, lanceur: Node3D = null) -> Danger:
	var danger := Danger.new()
	danger.name = "Danger%d" % dangers.size()
	add_child(danger)
	danger.configurer(piste,nature,sites,retard,lanceur)
	dangers.append(danger)
	return danger

func _texte(texte: String, p: Vector3, normale: Vector3, largeur: float, couleur := Color("fff0c8")) -> void:
	var panneau := Label3D.new()
	panneau.font = POLICE
	panneau.font_size = 100
	panneau.text = texte
	panneau.outline_size = 6
	panneau.outline_modulate = Color("192540")
	panneau.modulate = couleur
	panneau.pixel_size = largeur / POLICE.get_string_size(texte,HORIZONTAL_ALIGNMENT_LEFT,-1,100).x
	panneau.transform = Transform3D(Basis.looking_at(-normale),p)
	add_child(panneau)

func _portrait(p: Vector3, normale: Vector3, taille: float) -> void:
	var cadre := Sprite3D.new()
	cadre.texture = PORTRAIT
	cadre.pixel_size = taille / PORTRAIT.get_width()
	cadre.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	cadre.transform = Transform3D(Basis.looking_at(-normale),p)
	add_child(cadre)

func _panneaux() -> void:
	for s in [-1,1]:
		var cote: Vector3 = Vector3.RIGHT*s
		_texte("EMPIRE BALZAMIK",Vector3(68+1.54*s,12.85+13,0),cote,21.5)
		for z in [-13.45,13.45]:
			_portrait(Vector3(68+2.36*s,24.06,z),cote,4.14)
	_texte("GRAND RELIEF, BON TRACÉ, GRAND BALZAMIK",Vector3(69.54,23.71,0),Vector3.RIGHT,21.5)
	_texte("GRAND RELIEF, BON TRACÉ, GRAND BALZAMIK",Vector3(66.46,23.71,0),Vector3.LEFT,21.5)
	_texte("BUNKER",Vector3(-135.31,255.05,-335),Vector3.LEFT,12.8)
	_texte("SORTIE",Vector3(5,17,-38.1),Vector3.BACK,12.0)
	for x in [-92,-72,-52,-32]:
		_portrait(Vector3(x,246,-344.98),Vector3.BACK,8.5)
	for p in [Vector3(-100,244.14,-302),Vector3(-100,231.8,-273),Vector3(-100,220.9,-246)]:
		_portrait(p,Vector3.RIGHT,8.5)
	for x in [-90,-30]:
		_portrait(Vector3(x,221,-212.3),Vector3.FORWARD,10)
	for d in [18,54,90]:
		_texte("01   /   SAS",Vector3(-10+d-.48,242.8-19*d/100.0,-335),Vector3.LEFT,10)
		_texte("03   /   RELÈVE",Vector3(50,170.8-47*d/100.0,-148-d+.48),Vector3.BACK,10)
	for d in [18,54,90,126]:
		_texte("02   /   ARSENAL",Vector3(110,223.8-53*d/167.0,-315+d-.48),Vector3.FORWARD,10)
	_texte("ZONE SPORT",Vector3(16.42,120,-220),Vector3.LEFT,21)
	_texte("!   CHUTE   !",Vector3(5,123,-193.55),Vector3.FORWARD,14)
	for x in [-5.14,15.14]:
		for z in [-199,-193]:
			var feu := MeshInstance3D.new()
			var globe := SphereMesh.new()
			globe.radial_segments = 10
			globe.rings = 5
			globe.radius = 0.93
			globe.height = 1.85
			feu.mesh = globe
			feu.position = Vector3(x,120.8,z)
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color("ff9c6a")
			feu.material_override = mat
			add_child(feu)
			feux.append(feu)

func _physics_process(delta: float) -> void:
	if course:
		if phase != course.partie.phase:
			phase = course.partie.phase
			touches.clear()
			temps = 0.0
			correction = 0.0
		if phase not in ["en_cours","balade"]:
			return
	temps += delta + clampf(correction, -delta*.08, delta*.08)
	correction = move_toward(correction,0,delta*.08)
	_animer()
	if not course or not multiplayer.is_server():
		return
	if phase == "en_cours":
		for id: int in course.pilotes:
			if course.actif(id) and temps >= touches.get(id,0.0):
				var kart: Kart = course.partie.get_node("Karts/"+str(id))
				for danger in dangers:
					if danger.touche(to_local(kart.global_position)):
						touches[id] = temps + 1.1
						course.partie.get_node("Combat").paralyser_course(id,id,danger.perte())
						break
	if Engine.get_physics_frames()%12 == 0:
		for id: int in course.partie.places:
			if id > 1:
				caler.rpc_id(id,temps,phase)

@rpc("authority","unreliable_ordered")
func caler(horloge: float, etat: String) -> void:
	if etat != phase:
		return
	correction = horloge-temps
	if absf(correction) > .5:
		temps = horloge
		correction = 0.0

func _animer() -> void:
	for danger in dangers:
		danger.animer(temps)
	for i in feux.size():
		feux[i].visible = sin(temps*6 + (i%2)*PI) > 0
	massif.get_node("Roue").rotation.x = temps * 1.8
	massif.get_node("Coureur").position.y = 110.72 + .26 * absf(sin(temps*7))
	massif.get_node("Haltères").position.y = 112.9 + .55*sin(temps*3.4)
	massif.get_node("PiedDroit").rotation.x = .7*sin(temps*7)
	massif.get_node("PiedGauche").rotation.x = -.7*sin(temps*7)
	massif.get_node("Pompes236").rotation.x = .12*sin(temps*4)
	massif.get_node("Pompes228").rotation.x = .12*sin(temps*4+.8)
	for i in 3:
		var rocher := carrieres[i]
		var age := fmod(temps+rocher.decalage,rocher.periode)
		var coup := smoothstep(.96,1.22,age)-smoothstep(1.22,1.91,age)
		massif.get_node("Pioche"+str(i+1)).basis = Basis(axes[i],.24-.86*coup)
