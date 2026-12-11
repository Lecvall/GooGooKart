extends RefCounted

const COULEURS := {"boost":Color.GREEN_YELLOW, "carbo":Color.CORAL, "flaque":Color.YELLOW_GREEN,
	"missile":Color.PINK, "bras":Color("5fae2f"), "rayure":Color("f3e58a"), "gant":Color.WHITE, "bouclier":Color.SKY_BLUE, "drone":Color.DARK_ORANGE,
	"mine":Color.MAGENTA, "paralyse":Color.GOLD, "sbire":Color.FOREST_GREEN, "bande_sbire":Color.WHITE,
	"onde":Color.CYAN, "brouille":Color.TURQUOISE}
const TAILLES := {"boost":Vector3(.8,.6,.8), "carbo":Vector3(.95,.48,2.4), "flaque":Vector3(5,.12,5),
	"missile":Vector3(.6,.65,.85), "bouclier":Vector3(2.7,2.3,3.2), "drone":Vector3(1,.4,.7),
	"mine":Vector3(.65,.65,.65), "paralyse":Vector3(1.3,.25,.9),
	"sbire":Vector3(1.3,.75,1.05), "bande_sbire":Vector3(.09,.07,.83),
	"onde":Vector3.ONE, "brouille":Vector3(.38,.6,.38)}
const DUREE_FLASH := .28
const PIXELS := preload("res://partie/pixelisation.gdshader")
var maillages := {}

func preparer() -> void:
	for type: String in COULEURS:
		var mesh: PrimitiveMesh
		match type:
			"flaque": mesh = CylinderMesh.new()
			"boost","carbo","missile","bouclier","sbire","gant": mesh = SphereMesh.new()
			"paralyse","brouille": mesh = TorusMesh.new()
			"onde":
				var anneau := TorusMesh.new()
				anneau.inner_radius = .485
				anneau.outer_radius = .5
				anneau.rings = 48
				anneau.ring_segments = 8
				mesh = anneau
			_: mesh = BoxMesh.new()
		if mesh is CylinderMesh:
			mesh.height = 1
		var mat := StandardMaterial3D.new()
		mat.albedo_color = COULEURS[type]
		if type == "bouclier":
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color.a = .32
		if type in ["onde","brouille"]:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.material = mat
		maillages[type] = mesh

func creer(type: String) -> Node3D:
	if not maillages.has(type):
		return null
	var racine := Node3D.new()
	var nombre := 2 if type == "bras" else (3 if type == "boost" else 1)
	for i in nombre:
		var m := MeshInstance3D.new()
		m.mesh = maillages[type]
		m.scale = TAILLES.get(type, Vector3.ONE)
		racine.add_child(m)
	if type == "sbire":
		for cote in [-1, 1]:
			var bande := MeshInstance3D.new()
			bande.mesh = maillages.bande_sbire
			bande.scale = TAILLES.bande_sbire
			bande.position = Vector3(cote * .15, .29, 0)
			racine.add_child(bande)
	if type == "brouille":
		var seconde := MeshInstance3D.new()
		seconde.mesh = maillages.brouille
		seconde.position.y = .2
		seconde.scale = TAILLES.brouille * 1.6
		racine.add_child(seconde)
	if type == "drone":
		for i in 3:
			var rayon := MeshInstance3D.new()
			rayon.mesh = maillages["mine"]
			rayon.scale = Vector3(.06,.9,.06)
			rayon.position = Vector3((i - 1) * .2,-.65,0)
			rayon.hide()
			racine.add_child(rayon)
	if type == "bras":
		var texte := Label3D.new()
		texte.text = "HMIGOOOO"
		texte.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		texte.position.y = 2.2
		texte.scale = Vector3(1.5,1,1)
		racine.add_child(texte)
		# Manches rayées et gants de Hmigo, enfants 3 à 6.
		for piece: String in ["rayure", "rayure", "gant", "gant"]:
			var m := MeshInstance3D.new()
			m.mesh = maillages[piece]
			m.scale = Vector3(.5,.4,.45) if piece == "rayure" else Vector3(.8,.75,.8)
			racine.add_child(m)
	return racine

func flash_salve(drone: Node3D) -> void:
	for i in range(1,4):
		var rayon := drone.get_child(i) as Node3D
		var flash := rayon.create_tween()
		flash.tween_interval(i * DUREE_FLASH / 5)
		flash.tween_callback(rayon.show)
		flash.tween_interval(DUREE_FLASH / 3)
		flash.tween_callback(rayon.hide)

func placer(e: Dictionary, cible: Kart, local: Kart, longueur: float, distance_mine: float, rayon_onde := 0.0) -> void:
	var v: Node3D = e.visuel
	v.position = e.position
	if cible:
		v.rotation.y = cible.rotation.y
	match e.type:
		"sbire":
			v.position = e.position_affichee
			v.rotation.y = atan2(-e.direction.x, -e.direction.z)
		"onde":
			v.position.y += .14
			v.scale = Vector3(maxf(.01, 2 * rayon_onde), 1.0, maxf(.01, 2 * rayon_onde))
		"brouille":
			v.position.y += 2.4 + .1 * sin(e.age * 8)
			v.scale = Vector3.ONE * (1.0 + .22 * sin(e.age * 13))
		"mine":
			v.position.y += .35
			v.visible = local != null and (local == cible or local.position.distance_to(v.position) <= distance_mine)
			v.scale = Vector3.ONE * (.9 + .2 * sin(e.age * 14))
		"bras":
			for i in 2:
				var bras: Node3D = v.get_child(i)
				bras.scale = Vector3(maxf(.01,longueur),.35,.4)
				var cote := -1 if i == 0 else 1
				bras.position = Vector3(longueur / 2 * cote,.85,0)
				v.get_child(3 + i).position = Vector3(longueur * .6 * cote,.85,0)
				v.get_child(5 + i).position = Vector3(maxf(0, longueur - .4) * cote,.85,0)
		"boost":
			for i in 3:
				var t := fmod(float(e.age) * 2 + i / 3.0, 1)
				v.get_child(i).position = Vector3(sin(i * 5 + t) * .35, .3 + t, 1 + t * 1.8)
		"bouclier","missile": v.position.y += .8
		"paralyse","drone":
			v.position.y += 1.9 + .14 * sin(e.age * 6)
			v.rotate_y(e.age * 4)
		"carbo": v.position.y += .28
		"flaque": v.position.y += .05

func creer_indicateur_brouille() -> CanvasLayer:
	var ecran := CanvasLayer.new()
	ecran.layer = 20
	var affiche := Label.new()
	affiche.text = ")))  BROUILLÉ !"
	affiche.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	affiche.anchor_left = 0.0
	affiche.anchor_right = 1.0
	affiche.anchor_top = .15
	affiche.anchor_bottom = .15
	affiche.add_theme_font_override("font", preload("res://ui/polices/LiberationSans-BoldItalic.ttf"))
	affiche.add_theme_font_size_override("font_size", 32)
	affiche.add_theme_color_override("font_color", Color.TURQUOISE)
	affiche.add_theme_color_override("font_outline_color", Color.BLACK)
	affiche.add_theme_constant_override("outline_size", 8)
	affiche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ecran.add_child(affiche)
	ecran.hide()
	return ecran


func prechauffer(parent: Node) -> void:
	var vue := SubViewport.new()
	vue.size = Vector2i(64,64)
	vue.own_world_3d = true
	parent.add_child(vue)
	var camera := Camera3D.new()
	vue.add_child(camera)
	camera.position.z = 8
	for type: String in maillages:
		var forme := creer(type)
		vue.add_child(forme)
	var ecran := ColorRect.new()
	ecran.size = Vector2(64,64)
	var mat := ShaderMaterial.new()
	mat.shader = PIXELS
	ecran.material = mat
	vue.add_child(ecran)
	var indicateur := creer_indicateur_brouille()
	vue.add_child(indicateur)
	indicateur.show()
	vue.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	vue.queue_free()
