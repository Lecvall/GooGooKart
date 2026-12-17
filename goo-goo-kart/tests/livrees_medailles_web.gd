## Scène dédiée à l'export Web local isolé, jamais utilisée par le jeu normal.
## window.ggkVue("comparatif"/"argent"/"bronze"/"diamant"/"superposition"/"distance"/"axe_camera")
extends Node

const MEDAILLES := preload("res://partie/fantomes.gd").MEDAILLES
const GROS_PLANS := ["argent", "bronze", "diamant"]
var partie: Node3D
var joueur: Kart
var fantomes: Array[Kart] = []
var camera: Camera3D
var camera_joueur: KartCamera
var pose: Transform3D
var titres: CanvasLayer
var titre: Label
var sous_titre: Label
var _callback: JavaScriptObject
var _occupation := false


func _ready() -> void:
	preparer.call_deferred()


func label(texte: String, origine: Vector2, taille: int) -> Label:
	var l := Label.new()
	l.text = texte
	l.position = origine
	l.add_theme_font_override("font", preload("res://ui/hud/LiberationSans-Bold.ttf"))
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.04, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 3)
	titres.add_child(l)
	return l


func preparer() -> void:
	get_window().content_scale_size = Vector2i(1920, 1080)
	partie = load("res://partie/partie.tscn").instantiate()
	add_child(partie)
	partie.set_physics_process(false)
	if partie.has_node("Qualite"):
		partie.get_node("Qualite").process_mode = Node.PROCESS_MODE_DISABLED
	partie.charger_course("res://modes/course/googoo/googoo.tscn", 150, false, false)
	partie.course.set_process(false)
	partie.get_node("Karts").child_entered_tree.disconnect(partie._apparition)
	pose = partie.course.piste.repere(10.0).translated_local(Vector3.UP * 0.03)
	joueur = partie._creer_kart([1, "Joueur GooGoo", 0, pose, 0, true, false, ""])
	partie.get_node("Karts").add_child(joueur)
	joueur.set_physics_process(false)
	joueur.get_node("Synchronisation").set_physics_process(false)
	for i in MEDAILLES.size():
		var m: String = MEDAILLES[i]
		var k := partie._creer_kart([-101 - i, "Bot " + m, 0, pose, 6, true, m == "or", m]) as Kart
		partie.get_node("Karts").add_child(k)
		k.set_physics_process(false)
		k.get_node("Synchronisation").set_physics_process(false)
		fantomes.append(k)
	for enfant in joueur.get_children():
		if enfant is KartCamera:
			camera_joueur = enfant
	camera = Camera3D.new()
	add_child(camera)
	titres = CanvasLayer.new()
	add_child(titres)
	label("GOOGOOKART  /  VALIDATION CHROMIUM WEBGL 2", Vector2(64, 42), 22)
	titre = label("", Vector2(60, 75), 48)
	sous_titre = label("", Vector2(64, 140), 23)
	label("Export Web Godot réel  •  Circuit et éclairage du jeu  •  Serveur HTTP local isolé", Vector2(64, 1018), 20)
	if OS.has_feature("web"):
		_callback = JavaScriptBridge.create_callback(_commande_js)
		JavaScriptBridge.get_interface("window").ggkVue = _callback
	await montrer("comparatif")


func _commande_js(arguments: Array) -> void:
	if not arguments.is_empty() and not _occupation:
		montrer.call_deferred(str(arguments[0]))


func publier(donnees: Dictionary) -> void:
	print("WEB_LIVREES ", JSON.stringify(donnees))
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.ggkResultat = " + JSON.stringify(donnees), true)
		if donnees.get("pret", false):
			JavaScriptBridge.eval("if (window.ggkPret) window.ggkPret()", true)


func montrer(vue: String) -> void:
	_occupation = true
	publier({"vue": vue, "pret": false})
	var erreurs: Array[String] = []
	joueur.global_transform = pose
	joueur.reset_physics_interpolation()
	joueur.visible = vue in ["superposition", "distance", "axe_camera"]
	var vue_joueur := joueur.visible
	camera_joueur.set_process(vue_joueur)
	if vue_joueur:
		camera_joueur.current = true
		camera_joueur._recaler()
	else:
		camera.current = true
		camera.fov = 42.0
		camera.global_position = pose * Vector3(2.0, 3.4, -9.4)
		camera.look_at(pose * Vector3(0, 0.55, 0))
	for i in MEDAILLES.size():
		var k := fantomes[i]
		k.visible = vue not in GROS_PLANS or MEDAILLES[i] == vue
		k.get_node("Pseudo").visible = true
		k.global_transform = pose.translated_local(Vector3((i - 1.5) * 2.05, 0, 0))
		if vue == "superposition":
			k.global_transform = pose
		elif vue == "distance":
			k.global_transform = pose.translated_local(Vector3((i - 1.5) * 2.1, 0, -7.0))
		elif vue == "axe_camera":
			k.global_transform = pose.translated_local(Vector3((i - 1.5) * 0.12, 0, 2.4))
		elif vue in GROS_PLANS:
			k.global_transform = pose
			k.get_node("Pseudo").visible = false
		k.reset_physics_interpolation()
		var etiquette := k.get_node("Pseudo/Nom") as Label3D
		if etiquette.text != "Bot " + MEDAILLES[i] + " · Fantôme":
			erreurs.append("Nom incomplet : " + etiquette.text)
		var couleur: Color = partie.Fantomes.COULEURS[MEDAILLES[i]]
		couleur.a = etiquette.modulate.a
		if not etiquette.modulate.is_equal_approx(couleur):
			erreurs.append("Couleur du nom incorrecte : " + MEDAILLES[i])
		if not is_equal_approx(k.get_node("Pseudo").position.y, 1.65 + i * 0.34):
			erreurs.append("Décalage du nom incorrect : " + MEDAILLES[i])
	if vue in GROS_PLANS:
		camera.fov = 36.0
		camera.global_position = pose * Vector3(2.5, 1.8, -3.2)
		camera.look_at(pose * Vector3(0, 0.55, -0.02))
	titre.text = {"comparatif": "Or, Argent, Bronze et Diamant · Export Web", "argent": "Bot argent · Cryo-rallye", "bronze": "Bot bronze · Fonderie", "diamant": "Bot diamant · Cristal", "superposition": "Départ commun · Le joueur reste visible", "distance": "Quatre fantômes ensemble · Vue du joueur", "axe_camera": "Fantômes dans l’axe caméra · Vue dégagée"}.get(vue, vue)
	sous_titre.text = "Transparence réelle 0,22  •  Noms complets et couleurs de Partie" if not vue_joueur else "Même caméra de poursuite  •  Atténuation locale réversible  •  Joueur opaque"
	# Laisse le shader compiler et l'interpolation/atténuation atteindre leur cible.
	await get_tree().create_timer(1.0).timeout
	for i in 5:
		await get_tree().process_frame
	var alphas := []
	var noms := []
	var alphas_noms := []
	var echelles_noms := []
	for i in MEDAILLES.size():
		var k := fantomes[i]
		var mat: Material = k.get_node("KartRig").modele.get_node("Body/Carrosserie").get_active_material(0)
		var alpha: float = mat.albedo_color.a if mat is BaseMaterial3D else mat.get_shader_parameter("opacite_fantome")
		if MEDAILLES[i] == "diamant" and (not mat is ShaderMaterial or mat.shader != preload("res://karts/livrees/diamant.gdshader")):
			erreurs.append("Livrée cristal absente")
		alphas.append(alpha)
		noms.append(k.get_node("Pseudo/Nom").text)
		var etiquette := k.get_node("Pseudo") as Node3D
		alphas_noms.append(etiquette.get_node("Nom").modulate.a)
		echelles_noms.append(etiquette.scale.x)
		if vue == "axe_camera" and (etiquette.scale.x > 0.7 or etiquette.get_node("Nom").modulate.a > 0.4):
			erreurs.append("Étiquette trop encombrante près de la caméra : " + MEDAILLES[i])
		if vue in ["superposition", "axe_camera"]:
			if alpha > 0.05:
				erreurs.append("Fantôme non atténué : " + MEDAILLES[i])
		elif alpha < 0.77:
			erreurs.append("Opacité non rétablie : " + MEDAILLES[i])
	publier({"pret": true, "vue": vue, "alphas": alphas, "noms": noms, "alphas_noms": alphas_noms, "echelles_noms": echelles_noms, "erreurs": erreurs, "joueur_opaque": joueur.get_node("KartRig").modele.get_node("Body/Carrosserie").get_active_material(0).albedo_color.a == 1.0, "moteur": RenderingServer.get_video_adapter_name(), "web": OS.has_feature("web")})
	_occupation = false
