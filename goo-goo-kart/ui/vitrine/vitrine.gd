## GooGoo roule sur place derrière les menus : c’est la route qui défile sous ses roues.
extends SubViewportContainer

## Émis quand tout a été dessiné une fois : les animations ne seront plus figées par les shaders.
signal prete

const PILOTES := preload("res://karts/pilotes.gd")
const OMBRE := preload("res://ui/vitrine/ombre.tscn")
const VOMI := Color("4cc93a")
## Durée d’un changement de cadrage et distance à laquelle le kart est hors champ.
const DUREE := 0.7
const HORS_CHAMP := 13.0

var reglages := load("res://ui/vitrine/vitrine_menu.tres")
var vue := SubViewport.new()
var camera := Camera3D.new()
var decor: Node3D
var kart: Node3D
var corps: Node3D
var tete: Node3D
var flammes: Array[GPUParticles3D] = []
## 1 sur l’accueil (gros plan à droite), 0 ailleurs (plan large à gauche).
var cadrage := 1.0
## 1 en pleine accélération, 0 en vitesse de croisière.
var elan := 0.0
var distance := 0.0
var temps := 0.0
var animation: Tween
var chaude := false

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vue.own_world_3d = true
	vue.handle_input_locally = false
	# Sur navigateur, l’anticrénelage coûte plus de la moitié du rendu de la vitrine.
	# Une qualité basse choisie dans les options s’en passe aussi.
	if not OS.has_feature("web") and Commandes.qualite < 2:
		vue.msaa_3d = Viewport.MSAA_2X
	add_child(vue)
	Commandes.filtre_change.connect(_filtrer)
	_filtrer()
	# Tout bouge à chaque image : lissée entre deux pas de physique, la route repartirait
	# en arrière au moment de boucler. Le réglage ne se transmet qu’une fois la vue en place.
	vue.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	decor = reglages.decor.instantiate()
	vue.add_child(decor)

	_poser_googoo()
	var jour := Environment.new()
	jour.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	jour.ambient_light_color = Color.WHITE
	jour.ambient_light_energy = 0.7
	camera.environment = jour
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-55, -30, 0)
	vue.add_child(soleil)
	vue.add_child(camera)
	camera.position = reglages.camera
	camera.look_at(reglages.cible)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	# Sans perspective, reculer ne change pas l’image mais évite de couper la route au premier plan.
	camera.position += camera.basis.z * 20.0
	resized.connect(_cadrer)
	_cadrer()
	_prechauffer()

## Le premier dessin compile les shaders et fige l’image jusqu’à une seconde sur navigateur.
## On le fait sous le voile du menu, flammes comprises, avant toute animation.
func _prechauffer() -> void:
	kart.show()
	elan = 1.0
	for image in 4:
		await RenderingServer.frame_post_draw
	kart.hide()
	elan = 0.0
	chaude = true
	prete.emit()

## La mascotte tient la vedette de tous les menus, quel que soit le pilote choisi.
func _poser_googoo() -> void:
	var apparence := PILOTES.skin(0)
	apparence.modele = reglages.modele
	apparence.couleurs["Paint"] = reglages.peinture
	kart = apparence.instancier()
	kart.add_child(OMBRE.instantiate())
	kart.hide()
	vue.add_child(kart)
	corps = kart.get_node("Body")
	tete = kart.get_node("Body/Driver/Head")
	for cote in ["L", "R"]:
		var flamme := FabriqueEffets.flamme()
		corps.get_node("Exhaust" + cote).add_child(flamme)
		flammes.append(flamme)
		var bouffees := _billes(Color("f3ead2"), 0.13, 7, 0.9)
		var envol := bouffees.process_material as ParticleProcessMaterial
		envol.direction = Vector3(0, 0.5, 1)
		envol.initial_velocity_min = 1.2
		envol.initial_velocity_max = 2.2
		envol.gravity = Vector3(0, 0.5, 0)
		bouffees.position.y = 0.1
		kart.get_node("SparkR" + cote).add_child(bouffees)
	tete.add_child(_gouttes())

## Le vent arrache des gouttes au jet de vomi.
func _gouttes() -> GPUParticles3D:
	var gouttes := _billes(VOMI, 0.045, 8, 0.8)
	gouttes.position = Vector3(-0.22, 0.05, -0.42)
	var envol := gouttes.process_material as ParticleProcessMaterial
	envol.direction = Vector3(-0.7, 0.6, 1)
	envol.initial_velocity_min = 1.0
	envol.initial_velocity_max = 2.0
	envol.gravity = Vector3(0, -3.5, 2.5)
	return gouttes

## Des billes en aplat qui rapetissent jusqu’à disparaître.
func _billes(couleur: Color, rayon: float, nombre: int, duree: float) -> GPUParticles3D:
	var billes := GPUParticles3D.new()
	billes.amount = nombre
	billes.lifetime = duree
	var envol := ParticleProcessMaterial.new()
	envol.spread = 18.0
	envol.scale_min = 0.5
	var fin := Curve.new()
	fin.add_point(Vector2(0, 1))
	fin.add_point(Vector2(1, 0))
	envol.scale_curve = CurveTexture.new()
	envol.scale_curve.curve = fin
	billes.process_material = envol
	var bille := SphereMesh.new()
	bille.radius = rayon
	bille.height = rayon * 2
	bille.radial_segments = 12
	bille.rings = 6
	var teinte := StandardMaterial3D.new()
	teinte.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	teinte.albedo_color = couleur
	bille.material = teinte
	billes.draw_pass_1 = bille
	return billes

## Change de plan sur un coup d’accélérateur. Sans `present`, GooGoo file hors champ ; à son
## retour, il rattrape la caméra par l’arrière.
func montrer(accueil: bool, present: bool) -> void:
	if not chaude:
		await prete
	var debut := animation == null
	if animation:
		animation.kill()
	animation = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	if debut:
		_cadrer(float(accueil))
	else:
		animation.tween_method(_cadrer, cadrage, float(accueil), DUREE).set_ease(Tween.EASE_IN_OUT)
	# La vitesse monte et retombe en douceur : un saut se verrait comme un à-coup.
	animation.tween_property(self, "elan", 1.0, 0.25).set_trans(Tween.TRANS_SINE)
	animation.tween_property(self, "elan", 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_delay(0.25)
	if present:
		if not kart.visible:
			kart.position.z = HORS_CHAMP
			kart.show()
		animation.tween_property(kart, "position:z", 0.0, DUREE * 1.4).set_ease(Tween.EASE_OUT)
	elif kart.visible:
		animation.tween_property(kart, "position:z", -HORS_CHAMP, DUREE).set_ease(Tween.EASE_IN)
		animation.chain().tween_callback(kart.hide)

func _cadrer(valeur := cadrage) -> void:
	cadrage = valeur
	var rapport := maxf(size.x, 1) / maxf(size.y, 1)
	camera.size = lerpf(4.5, 3.2, cadrage) * maxf(1, (16.0/9.0) / rapport)
	var largeur := camera.size * size.x / maxf(size.y, 1)
	camera.h_offset = minf(largeur, camera.size * 16.0 / 9.0) * lerpf(0.33, -0.23, cadrage)

func _process(delta: float) -> void:
	# Après une image en retard, mieux vaut reprendre le cours que sauter en avant.
	delta = minf(delta, 1.0 / 40.0)
	temps += delta
	var avance: float = reglages.vitesse * (1.0 + 2.0 * elan) * delta
	distance = fmod(distance + avance, reglages.motif)
	decor.position.z = distance
	for flamme in flammes:
		flamme.emitting = elan > 0.6

	# Le kart flâne dans sa voie, la caisse vibre et se cabre à l’accélération.
	var virage := cos(temps * 0.9)
	kart.position.x = 0.12 * sin(temps * 0.9)
	kart.rotation.y = -0.05 * virage
	corps.position.y = 0.008 * sin(temps * 31.0) + 0.016 * absf(sin(temps * 6.0))
	corps.rotation = Vector3(0.14 * elan + 0.01 * sin(temps * 12.0), 0, 0.025 * sin(temps * 2.6))
	tete.rotation = Vector3(0.04 * sin(temps * 6.0), -0.25 + 0.3 * sin(temps * 0.7), 0.06 * sin(temps * 4.1))
	for nom in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		var roue := kart.get_node(nom) as Node3D
		(roue.get_node("Mesh") as Node3D).rotation.x -= avance / roue.position.y
		if nom.begins_with("WheelF"):
			roue.rotation.y = -0.22 * virage


## Le filtre drôle des options se voit déjà sur l’aperçu du menu, pas sur les boutons.
func _filtrer() -> void:
	if Commandes.filtre == 0:
		material = null
		return
	if material == null:
		material = ShaderMaterial.new()
		material.shader = preload("res://core/filtre_vitrine.gdshader")
	material.set_shader_parameter("mode", Commandes.filtre)
