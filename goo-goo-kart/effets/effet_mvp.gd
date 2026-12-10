extends Node3D
## Assemblage des formes provisoires. Chaque scène peut remplacer cet assemblage.

@export var type: String
@export var couleur := Color.WHITE
@export var rayon := 1.0
@export var duree := 0.6

const BLEU := Color("#63cafc")
const ROSE := Color("#ff7799")
const VERT := Color("#a5ec46")
const SAUCE := Color("#e66c23")
const SOMBRE := Color("#28223d")
const OR := Color("#ffd451")
const LAIT := Color("#fff4d3")
const BOUCLIER := preload("res://effets/bouclier.gdshader")
const GLITCH := preload("res://effets/mine.gdshader")
const ICONES := {"googoo":"◉", "hmigo":"✦", "remy":"♨", "margeniol":"⌖", "carbo":"➤",
	"vinaigre":"◆", "dj_alpinus":"♫"}
const MENTHE := Color("#6effdd")
const VIOLET := Color("#c486ff")
static var maillages := {}

var age := 0.0
var pieces: Array[Node3D] = []
var texte: Label3D
var resultat := ""
var traines: MultiMeshInstance3D
var gouttes: MultiMeshInstance3D
var points := PackedVector3Array()
var prochain_point := 0.0
var age_visible := 0.0
var cible_transfert := Vector3.ZERO
var origine_transfert := Vector3.ZERO
var hauteur_onde := 0.0
var fondu := -1.0

func _ready() -> void:
	match type:
		"knacki":
			forme("capsule", ROSE, Vector3.ZERO, Vector3(.38, 1.42, .38))
			for signe in [-1, 1]:
				forme("bague", Color("#aa3055"), Vector3(0, signe * .48, 0), Vector3(.3, .035, .3))
			fumee(Vector3(0,-.55,0), Vector3.DOWN, Color("#dad1e9"), 13)
		"boost":
			fumee(Vector3(0,.35,1), Vector3(.14,.28,1), Color("#94c532"), 22)
			gouttes = nuage("bague", VERT, 9)
			traines = nuage("boite", Color("#e2ff94"), 6)
		"bouclier":
			forme("bouclier", BLEU, Vector3(0,.82,0), Vector3(2.85, 2.45, 3.45))
			forme("bague", BLEU, Vector3(0,.14,0), Vector3(2.45,.07,2.85))
		"mine":
			pieces.append(forme("glitch", ROSE, Vector3(0,.46,0), Vector3.ONE * .71))
			forme("bague", Color("#75fff4"), Vector3(0,.05,0), Vector3(1,.05,1))
		"flaque":
			pieces.append(forme("disque", Color("#78a725"), Vector3(0,.034,0), Vector3(4.7,.045,4.0)))
			forme("disque", Color("#b7dc29"), Vector3(.19,.058,-.12), Vector3(3.35,.032,2.85))
			for i in 4:
				var p := Vector3(cos(i * TAU / 4) * 1.82,.041,sin(i * TAU / 4) * 1.42)
				forme("disque", Color("#78a725"), p, Vector3(1.25,.04,1.58))
			gouttes = nuage("bulle", VERT, 10)
		"commandes_folles":
			gouttes = nuage("bulle", VERT, 13)
			traines = nuage("bulle", Color("#e3ef43"), 10)
		"bras":
			for signe in [-1, 1]:
				var bras := Node3D.new()
				add_child(bras)
				pieces.append(bras)
				forme("capsule", BLEU, Vector3.ZERO, Vector3(.53,1,.55), bras).rotation.z = PI / 2
				forme("capsule", Color("#ffcd98"), Vector3.ZERO, Vector3(.43,1,.45), bras).rotation.z = PI / 2
				forme("bulle", Color("#ffdfae"), Vector3.ZERO, Vector3(.61,.59,.56), bras)
				forme("bulle", Color("#ffdfae"), Vector3.ZERO, Vector3(.29,.38,.31), bras)
			etiquette("HMIGOOOO", BLEU, 2.4)
		"paralyse":
			forme("bague", OR, Vector3(0,.14,0), Vector3(2.25,.08,2.55))
			for i in 3:
				var etoile := Label3D.new()
				etoile.text = "★"
				etoile.modulate = OR
				etoile.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				etoile.font_size = 56
				etoile.pixel_size = .012
				add_child(etoile)
				pieces.append(etoile)
		"missile", "ordres_remy":
			var remy := Node3D.new()
			add_child(remy)
			pieces.append(remy)
			rongeur(remy)
			if type == "missile":
				fumee(Vector3(0,.55,.55), Vector3.BACK, Color("#f6c093"), 12)
		"drone":
			forme("boite", Color("#526548"), Vector3.ZERO, Vector3(.88,.4,.7))
			forme("bulle", Color("#ff4337"), Vector3(0,.23,0), Vector3.ONE * .29)
			forme("boite", SOMBRE, Vector3.ZERO, Vector3(1.9,.12,.17))
			for signe in [-1, 1]:
				forme("bague", Color("#aebba0"), Vector3(signe * .91,.17,0), Vector3(.8,.09,.8))
				pieces.append(forme("boite", SOMBRE, Vector3(signe * .91,.16,0), Vector3(.7,.055,.12)))
			traines = nuage("boite", Color("#ff7350"), 3)
			traines.hide()
		"carbo":
			forme("bulle", SAUCE, Vector3(0,.32,.11), Vector3(1.02,.52,1.48))
			forme("bulle", Color("#ffb169"), Vector3(0,.48,-.64), Vector3(.79,.71,.83))
			forme("bulle", SOMBRE, Vector3(0,.57,-.9), Vector3(.62,.27,.39))
			for signe in [-1, 1]:
				forme("capsule", SAUCE, Vector3(signe * .47,.27,-.63), Vector3(.28,.92,.28)).rotation.x = PI / 2
				forme("capsule", Color("#774020"), Vector3(signe * .29,.25,.83), Vector3(.32,.85,.35)).rotation.x = PI / 2
			fumee(Vector3(0,.18,.55), Vector3(.12,.22,1), SAUCE, 13)
			traines = nuage("disque", SAUCE, 20)
			traines.top_level = true
			traines.global_transform = Transform3D.IDENTITY
			traines.multimesh.visible_instance_count = 0
		"explosion", "elimination", "eclatement", "transfert", "reapparition":
			var teinte: Color = {"explosion":SAUCE, "elimination":ROSE, "eclatement":BLEU,
				"transfert":Color("#ff6456"), "reapparition":BLEU}[type]
			pieces.append(forme("bague", teinte, Vector3.ZERO, Vector3.ONE))
			pieces.append(forme("bulle", teinte, Vector3.ZERO, Vector3.ONE))
			if type == "explosion":
				pieces.append(forme("bulle", LAIT, Vector3.ZERO, Vector3.ONE))
			gouttes = nuage("boite" if type != "explosion" else "bulle", teinte, 14)
		"degats": etiquette("−100", Color("#ff5f64"), 1.45)
		"aleatoire": etiquette("◉", Color("#dcb8ff"), 2.12)
		"sbire":
			var tortue := Node3D.new()
			add_child(tortue)
			pieces.append(tortue)
			forme("bulle", Color("#173e38"), Vector3(0,-.12,0), Vector3(.82,.55,1.12), tortue)
			forme("bulle", Color("#409642"), Vector3(0,.1,.16), Vector3(.95,.62,.94), tortue)
			forme("disque", Color("#8bd45a"), Vector3(0,.36,.19), Vector3(.43,.11,.44), tortue)
			forme("bulle", Color("#9fc65c"), Vector3(0,.16,-.49), Vector3(.49,.43,.48), tortue)
			for signe in [-1, 1]:
				forme("bulle", Color("#234857"), Vector3(signe * .38,-.16,-.21), Vector3(.27,.29,.71), tortue)
				for bande in [-.045, .045]:
					forme("boite", LAIT, Vector3(signe * .38 + bande,-.02,-.22), Vector3(.032,.015,.42), tortue)
				forme("bulle", SOMBRE, Vector3(signe * .11,.2,-.69), Vector3.ONE * .081, tortue)
			forme("disque", SOMBRE, Vector3(0,.37,-.5), Vector3(.66,.068,.59), tortue)
			forme("disque", Color("#374054"), Vector3(0,.47,-.5), Vector3(.42,.22,.38), tortue)
			forme("disque", Color("#daab59"), Vector3(0,.4,-.5), Vector3(.44,.07,.4), tortue)
		"onde", "brouille":
			pieces.append(forme("anneau_son", MENTHE, Vector3.ZERO, Vector3.ONE))
			pieces.append(forme("anneau_son", VIOLET, Vector3.ZERO, Vector3.ONE))
			for i in (6 if type == "onde" else 3):
				var note := Label3D.new()
				note.text = "♪" if i % 2 == 0 else "♫"
				note.modulate = MENTHE if i % 2 == 0 else VIOLET
				note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				note.font_size = 48
				note.outline_size = 11
				note.pixel_size = .014
				add_child(note)
				pieces.append(note)

func rongeur(parent: Node3D) -> void:
	forme("bulle", Color("#bd8157"), Vector3(0,-.05,.14), Vector3(.64,.53,.85), parent)
	forme("bulle", Color("#eab47a"), Vector3(0,.09,-.21), Vector3(.66,.53,.64), parent)
	forme("bulle", ROSE, Vector3(0,-.01,-.52), Vector3(.21,.14,.17), parent)
	forme("capsule", ROSE, Vector3(0,-.07,.62), Vector3(.115,.62,.115), parent).rotation.x = PI / 2
	for signe in [-1, 1]:
		forme("bulle", ROSE, Vector3(signe * .29,.28,-.14), Vector3(.26,.26,.18), parent)
		forme("bulle", SOMBRE, Vector3(signe * .17,.14,-.47), Vector3.ONE * .106, parent)
	forme("disque", LAIT, Vector3(0,.4,-.17), Vector3(.4,.26,.39), parent)
	for i in 3:
		forme("bulle", LAIT, Vector3((i - 1) * .15,.56,-.17), Vector3(.27,.29,.32), parent)

func demarrer(parametres: Dictionary) -> void:
	duree = parametres.get("duree", duree)
	rayon = parametres.get("rayon", rayon)
	resultat = parametres.get("texte", "")
	cible_transfert = parametres.get("destination", position)
	origine_transfert = position
	hauteur_onde = parametres.get("hauteur_onde", .04)
	if type == "flaque":
		scale = Vector3(rayon / 2.5, 1, rayon / 2.5)
	if texte and not resultat.is_empty() and type != "aleatoire":
		texte.text = resultat

func configurer(parametres: Dictionary) -> void:
	couleur = parametres.get("couleur", couleur)

func fin() -> void:
	if type == "carbo" and not points.is_empty():
		fondu = .42
		for enfant: Node in get_children():
			if enfant != traines:
				enfant.queue_free()
		return
	queue_free()

func _process(delta: float) -> void:
	age += delta
	if fondu >= 0:
		fondu -= delta
		if fondu <= 0:
			queue_free()
		else:
			sauce(fondu / .42)
		return
	animer({})

func actualiser(parametres: Dictionary) -> void:
	animer(parametres)

func animer(parametres: Dictionary) -> void:
	var t := clampf(age / maxf(.01, duree), 0, 1)
	match type:
		"sbire":
			pieces[0].position.y = .065 * sin(age * 20.0)
			pieces[0].rotation.z = .13 * sin(age * 20.0)
		"onde":
			if not parametres.has("rayon_onde"):
				return
			var portee := maxf(.01, float(parametres.rayon_onde))
			pieces[0].scale = Vector3(portee * 2, .52, portee * 2)
			pieces[1].scale = Vector3(portee * 1.68, .32, portee * 1.68)
			for i in 6:
				var angle := i * TAU / 6 + .2 + age
				pieces[i + 2].position = Vector3(sin(angle) * portee * .91,
					.44 + .24 * sin(age * 8 + i), cos(angle) * portee * .91)
		"brouille":
			for i in 2:
				var largeur := .88 + i * .30 + sin(age * 11 + i) * .14
				pieces[i].scale = Vector3(largeur, .058, largeur)
				pieces[i].position.y = i * .19
			for i in 3:
				var angle := age * 4.0 + i * TAU / 3
				pieces[i + 2].position = Vector3(cos(angle) * .57,
					.32 + sin(angle * 2) * .14, sin(angle) * .57)
		"boost":
			for i in 9:
				var cycle := fposmod(age * .95 + i / 9.0, 1)
				var angle := i * 2.4 + age
				instance(gouttes, i, Vector3(cos(angle), .26 + cycle * 1.52, sin(angle) * 1.3), Vector3.ONE * (.13 + cycle * .18))
			for i in 6:
				var cycle := fposmod(age * 3 + i / 6.0, 1)
				instance(traines, i, Vector3((-1 if i % 2 else 1) * (1.13 + cycle * .32), .47 + (i % 3) * .17, .9 + cycle * 2.7), Vector3(.036,.035,.28 + cycle))
		"mine":
			if not visible:
				age_visible = age
			var approche := clampf((age - age_visible) / .23, 0, 1)
			pieces[0].rotation = Vector3(sin(age * 3) * .19, age * 2.1, cos(age * 4) * .2)
			pieces[0].scale = Vector3(.71 + (1 - approche) * cos(age * 76) * .34, .71 * maxf(.1, approche), .71)
		"flaque":
			pieces[0].rotation.y = sin(age * 2) * .06
			for i in 10:
				var cycle := fposmod(age * .8 + i / 10.0, 1)
				var angle := i * 2.4
				instance(gouttes, i, Vector3(cos(angle) * 1.85, .09 + cycle * .43, sin(angle) * 1.5), Vector3.ONE * sin(cycle * PI) * .29)
		"commandes_folles":
			for i in 13:
				var angle := i * .63 + age * 4.4
				instance(gouttes, i, Vector3(cos(angle), 1.13 + i * .082, sin(angle)) * Vector3(.79,1,.79), Vector3.ONE * .16)
			for i in 10:
				var angle := i * TAU / 10
				var distance := minf(1, age * 2.5) * 1.8
				instance(traines, i, Vector3(cos(angle) * distance, maxf(0,age * (3 - age * 7)), sin(angle) * distance), Vector3.ONE * maxf(0, .28 - age * .43))
		"bras":
			if not parametres.has("longueur"):
				return
			var longueur := maxf(.8, float(parametres.longueur))
			for i in 2:
				var signe := -1 if i == 0 else 1
				var bras := pieces[i]
				bras.position.y = .86
				for j in 2:
					var segment := bras.get_child(j) as Node3D
					segment.position = Vector3(signe * longueur * (.25 + j * .43),.06 * j,0)
					segment.scale.y = longueur * .53
				bras.get_child(2).position = Vector3(signe * (longueur - .24),.06,0)
				bras.get_child(3).position = Vector3(signe * (longueur - .26),.17,-.2)
			texte.scale = Vector3(1.0 + .48 * sin(minf(age, .9) * 8), 1.0 + .22 * sin(age * 12), 1)
		"paralyse":
			for i in 3:
				var angle := age * 5 + i * TAU / 3
				pieces[i].position = Vector3(cos(angle) * .96, 1.65 + sin(angle * 2) * .19, sin(angle) * .8)
		"ordres_remy":
			pieces[0].position = Vector3(.54, 1.35 + sin(age * 12) * .10, .51)
		"drone":
			pieces[0].rotation.y = age * 33
			pieces[1].rotation.y = -age * 33
		"carbo":
			if parametres.is_empty():
				return
			if age >= prochain_point:
				prochain_point = age + .063
				points.insert(0, global_position + Vector3.UP * .032)
				if points.size() > 20:
					points.resize(20)
				traines.multimesh.visible_instance_count = points.size()
			sauce(1)
		"explosion", "elimination", "eclatement", "transfert", "reapparition":
			var onde := maxf(.06, rayon * 2.0 * ease(minf(1, t * 1.7), .38))
			pieces[0].position.y = hauteur_onde
			pieces[0].scale = Vector3(onde,.045 * (1 - t),onde)
			pieces[0].visible = t < .93
			var boule := maxf(.02, rayon * (.12 + 2.4 * t) * (1.0 - t))
			pieces[1].scale = Vector3.ONE * boule
			pieces[1].visible = t < .72
			if type == "explosion":
				pieces[2].visible = t < .2
				pieces[2].scale = Vector3.ONE * (boule + .49 * (1.0 - t * 5.0))
			for i in 14:
				var angle := i * TAU / 14
				var portee := rayon * t * (.45 + (i % 3) * .18)
				var hauteur := .1 + sin(t * PI) * (.8 + i % 4 * .22)
				instance(gouttes, i, Vector3(cos(angle) * portee, hauteur, sin(angle) * portee), Vector3.ONE * (.28 - t * .25), angle + age * 7)
			if type == "transfert":
				position = origine_transfert.lerp(cible_transfert, t)
		"degats":
			texte.position.y = 1.45 + t * 1.18
			texte.modulate.a = 1.0 - t * t
		"aleatoire":
			var cles := ICONES.keys()
			var choix: String = cles[int(age * 17) % cles.size()] if age < .48 else resultat
			texte.text = ICONES.get(choix, "◉")
			texte.scale = Vector3.ONE * (1 + sin(minf(1,age / .18) * PI) * .32)
			texte.modulate.a = 1.0 - smoothstep(.7,1,t)

func sauce(opacite: float) -> void:
	for i in points.size():
		var largeur := .88 * (1.0 - i / 21.0) * opacite
		instance(traines, i, points[i], Vector3(largeur,.035,largeur * 1.28))

func salve() -> void:
	traines.show()
	for i in 3:
		instance(traines, i, Vector3((i - 1) * .2,-.81,0), Vector3(.05,1.3,.05))
	var flash := create_tween()
	flash.tween_interval(.13)
	flash.tween_callback(traines.hide)

func etiquette(contenu: String, teinte: Color, hauteur: float) -> void:
	texte = Label3D.new()
	texte.text = contenu
	texte.font_size = 56
	texte.outline_size = 14
	texte.pixel_size = .013
	texte.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	texte.modulate = teinte
	texte.position.y = hauteur
	add_child(texte)

static func maillage(genre: String, teinte: Color) -> PrimitiveMesh:
	var cle := genre + teinte.to_html()
	if maillages.has(cle):
		return maillages[cle]
	var mesh: PrimitiveMesh
	match genre:
		"capsule":
			var capsule := CapsuleMesh.new()
			capsule.radial_segments = 12
			capsule.rings = 4
			capsule.height = 1
			mesh = capsule
		"bague", "anneau_son":
			var anneau := TorusMesh.new()
			anneau.inner_radius = .47 if genre == "anneau_son" else .40
			anneau.outer_radius = .50
			anneau.rings = 40 if genre == "anneau_son" else 24
			anneau.ring_segments = 6
			mesh = anneau
		"disque":
			var disque := CylinderMesh.new()
			disque.height = 1
			disque.radial_segments = 24
			mesh = disque
		"bulle", "bouclier":
			var sph := SphereMesh.new()
			sph.radial_segments = 20 if genre == "bouclier" else 12
			sph.rings = 12 if genre == "bouclier" else 6
			mesh = sph
		_: mesh = BoxMesh.new()
	if genre in ["bouclier","glitch"]:
		var shader := ShaderMaterial.new()
		shader.shader = BOUCLIER if genre == "bouclier" else GLITCH
		shader.set_shader_parameter("teinte", teinte)
		mesh.material = shader
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = teinte
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if genre in ["bague","anneau_son","disque"] else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		mesh.material = mat
	maillages[cle] = mesh
	return mesh

func forme(genre: String, teinte: Color, lieu: Vector3, taille: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = maillage(genre, teinte if couleur == Color.WHITE else couleur)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(m)
	m.position = lieu
	m.scale = taille
	return m

func nuage(genre: String, teinte: Color, nombre: int) -> MultiMeshInstance3D:
	var lot := MultiMesh.new()
	lot.transform_format = MultiMesh.TRANSFORM_3D
	lot.mesh = maillage(genre, teinte if couleur == Color.WHITE else couleur)
	lot.instance_count = nombre
	var m := MultiMeshInstance3D.new()
	m.multimesh = lot
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m

func instance(lot: MultiMeshInstance3D, numero: int, lieu: Vector3, taille: Vector3, angle := 0.0) -> void:
	lot.multimesh.set_instance_transform(numero, Transform3D(Basis(Vector3.UP, angle).scaled(taille), lieu))

func fumee(lieu: Vector3, direction: Vector3, teinte: Color, nombre: int) -> void:
	var p := CPUParticles3D.new()
	p.mesh = maillage("bulle", teinte if couleur == Color.WHITE else couleur)
	p.position = lieu
	p.amount = nombre
	p.lifetime = .56
	p.preprocess = .18
	p.gravity = Vector3.UP * .95
	p.direction = direction
	p.spread = 36
	p.initial_velocity_min = .7
	p.initial_velocity_max = 2.4
	p.scale_amount_min = .19
	p.scale_amount_max = 1.05 if type == "boost" else .37
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.scale_amount_curve = Curve.new()
	p.scale_amount_curve.add_point(Vector2(0, .35))
	p.scale_amount_curve.add_point(Vector2(.55, 1))
	p.scale_amount_curve.add_point(Vector2(1, 0))
	add_child(p)
	p.emitting = true
