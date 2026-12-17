extends Node
## Banc de rendu avec le kart et la caméra du jeu. La pose suit la courbe
## à vitesse constante pour cadrer chaque secteur pendant la même durée par mètre.
## Le premier tour réchauffe les shaders. Le second fournit les mesures.

const CIBLES := {"depart": 0.002, "mur": 0.148, "lagune": 0.416, "regie": 0.779, "portique": 0.998}
const CARTES := ["aleatoire", "blocus_2"]
const VITESSE := 55.0
var mesures := [[], [], []]
var photos := {}
var dossier := ""
var piste: Path3D
var kart: Kart
var metres := 0.0
var longueur := 0.0
var froid := []
var accrocs := []
var durees_captures := {}

func _ready() -> void:
	set_physics_process(false)
	lancer.call_deferred()

func lancer() -> void:
	var args := OS.get_cmdline_user_args()
	if "--solo" not in args or "--piste" not in args or DisplayServer.get_name() == "headless":
		echec("Un affichage et les arguments du banc sont nécessaires.")
		return
	var index := args.find("--qa-captures")
	if index >= 0 and index + 1 < args.size():
		dossier = args[index + 1]
		DirAccess.make_dir_recursive_absolute(dossier)
	var option_tours := args.find("--qa-tours")
	var tours := 2 if option_tours < 0 else maxi(2, int(args[option_tours + 1]))
	AudioServer.set_bus_mute(0, true)
	seed(441)
	var menu: Node = load("res://ui/menu.tscn").instantiate()
	add_child(menu)
	var garde := Timer.new()
	garde.one_shot = true
	add_child(garde)
	garde.timeout.connect(func(): echec("Le kart n'a pas couvert le tracé."))
	garde.start(150.0)
	while not is_instance_valid(menu.partie) or is_instance_valid(menu.chargement):
		await get_tree().process_frame
	var partie: Node = menu.partie
	var course: Node = partie.course
	if not course or course.chemin.get_file().get_basename() not in CARTES:
		echec("Choisir Le Grand Tirage ou Le Blocus 2.")
		return
	piste = course.piste
	if "--qa-diagnostic" in args:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 165
	var decor := piste.get_node_or_null("Decor")
	if "--qa-sans-decor" in args and decor:
		decor.free()
	longueur = piste.curve.get_baked_length()
	kart = partie.get_node("Karts/1")
	# Le jeu tourne en Course, mais le relevé ne démarre aucune manche chronométrée.
	partie.set_physics_process(false)
	kart.set_physics_process(false)
	partie.hud.hide()
	_placer_kart()
	kart.reset_physics_interpolation()
	set_physics_process(true)
	var precedent := 0
	var gpu := RenderingServer.get_video_adapter_name()
	if OS.has_feature("web"):
		var gl = JavaScriptBridge.eval("""(() => {
			const gl = document.querySelector("canvas").getContext("webgl2");
			const ext = gl?.getExtension("WEBGL_debug_renderer_info");
			return ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : gl?.getParameter(gl.RENDERER);
		})()""")
		gpu = str(gl)
	var identifiant: String = course.chemin.get_file().get_basename()
	print("GRAND TIRAGE BANC DEPART ", identifiant, " · ", gpu)
	while metres < tours * longueur:
		# Lire les compteurs hors du signal de rendu : l'appel peut synchroniser le renderer.
		await get_tree().process_frame
		var courant := Time.get_ticks_usec()
		var prct := fposmod(metres, longueur) / longueur
		var tour := 1 + floori(metres / longueur)
		var intervalle := (courant - precedent) / 1000.0 if precedent > 0 else 0.0
		precedent = courant
		if intervalle >= 33.0:
			var pic := {"epoch_ms": int(Time.get_unix_time_from_system() * 1000.0),
				"ms": intervalle, "tour": tour, "metre": snappedf(prct * longueur, 0.1),
				"focus": get_window().has_focus(), "mode_fenetre": int(get_window().mode)}
			accrocs.append(pic)
			if intervalle >= 100.0:
				print("BANC ACCROC ", JSON.stringify(pic))
		if metres < longueur:
			if intervalle > 0.0:
				froid.append(intervalle)
			if not dossier.is_empty() or OS.has_feature("web"):
				capturer(prct)
			continue
		var zone := 0 if prct < 0.32 else 1 if prct < 0.65 else 2
		if metres < tours * longueur:
			mesures[zone].append([
				intervalle,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			])
	set_physics_process(false)
	var total: Array = mesures[0] + mesures[1] + mesures[2]
	if mesures.any(func(zone): return zone.size() < 30):
		echec("Les trois secteurs doivent avoir au moins trente images chacun.")
		return
	var taille := get_viewport().get_visible_rect().size
	var rapport := {"piste": identifiant, "gpu": gpu, "moteur": Engine.get_version_info().string,
		"web": OS.has_feature("web"), "taille": [taille.x, taille.y],
		"fenetre": [get_window().size.x, get_window().size.y],
		"ecran_hz": DisplayServer.screen_get_refresh_rate(), "vsync": int(DisplayServer.window_get_vsync_mode()),
		"images_max": Engine.max_fps, "cylindree": course.cylindree, "vitesse_m_s": VITESSE,
		"tours": tours, "sans_decor": "--qa-sans-decor" in args, "accrocs": accrocs,
		"premier_tour_pic_ms": froid.max(), "captures_ms": durees_captures,
		"longueur_m": longueur, "ressources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"noeuds": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"textures_octets": int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),
		"total": statistiques(total), "zones": mesures.map(statistiques)}
	print("GRAND TIRAGE BANC ", JSON.stringify(rapport))
	garde.stop()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.ggkMesure = " + JSON.stringify(rapport))
		partie._suspendre(true)
	else:
		menu.queue_free()
		await get_tree().process_frame
		get_tree().quit()

func _physics_process(delta: float) -> void:
	metres += VITESSE * delta
	_placer_kart()

func _placer_kart() -> void:
	var repere: Transform3D = piste.repere(fposmod(metres, longueur))
	kart.global_transform = (piste.global_transform * repere).translated_local(Vector3.UP * 0.16)
	kart.vitesse_avant = VITESSE
	kart.velocity = -kart.global_basis.z * VITESSE

func capturer(fraction: float) -> void:
	for nom: String in CIBLES:
		if fraction < CIBLES[nom] or photos.has(nom):
			continue
		photos[nom] = true
		if OS.has_feature("web"):
			JavaScriptBridge.eval("window.ggkZone = " + JSON.stringify(nom))
		if dossier.is_empty():
			continue
		var debut := Time.get_ticks_usec()
		get_viewport().get_texture().get_image().save_png(dossier.path_join(nom + ".png"))
		durees_captures[nom] = (Time.get_ticks_usec() - debut) / 1000.0

func statistiques(lignes: Array) -> Dictionary:
	var durees := lignes.map(func(ligne): return ligne[0])
	var appels := lignes.map(func(ligne): return int(ligne[1]))
	var primitives := lignes.map(func(ligne): return int(ligne[2]))
	durees.sort()
	appels.sort()
	primitives.sort()
	var dernier := lignes.size() - 1
	var pics: Array = durees.slice(maxi(0, lignes.size() - 5))
	pics.reverse()
	return {"images": lignes.size(), "mediane_ms": snappedf(mediane(durees), 0.001),
		"p95_ms": snappedf(durees[ceili(lignes.size() * 0.95) - 1], 0.001),
		"pics_ms": pics, "images_33ms": durees.filter(func(ms): return ms >= 33.0).size(),
		"appels_mediane": mediane(appels), "appels_max": appels[dernier],
		"primitives_mediane": mediane(primitives), "primitives_max": primitives[dernier]}

func mediane(valeurs: Array) -> float:
	var milieu := valeurs.size() / 2.0
	return float(valeurs[floori(milieu)]) if valeurs.size() % 2 else (
		float(valeurs[int(milieu) - 1]) + float(valeurs[int(milieu)])) * 0.5

func echec(message: String) -> void:
	printerr(message)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.ggkMesure = " + JSON.stringify({"erreur": message}))
	get_tree().quit(2)
