## Sonde activée exclusivement par --banc-jeu SECONDES.
## --banc-sans-effets supprime les salves forcées (mine et bouclier toutes les 4 s).
## --banc-variante NOM active un scénario ou retire un poste pour en chiffrer le coût.
## sans_ombres, sans_pilotes, sans_decor, sans_hud, sans_etiquettes, sans_particules,
## chronos (temps par famille de nœuds, en réordonnant les rappels : diagnostic seulement),
## tableaux (solo Bataille, au moins 6 s) ouvre deux fois les scores puis le podium.
## sans_sons, derapage_tous (les huit karts affichent étincelles, poussière, flammes et éclats de palier).
## --banc-derapage fait déraper le kart humain dans chaque virage (étincelles, paliers, turbo).
extends Node

var duree := 60
var debut := 0
var precedent := 0
var tick := 0
var _ticks_image := 0
var frames := PackedFloat64Array()
var intervalles := PackedFloat64Array()
var appels := PackedFloat64Array()
var primitives := PackedFloat64Array()
var processus := PackedFloat64Array()
var physique := PackedFloat64Array()
var moteur := PackedFloat64Array()
var rendu_cpu := PackedFloat64Array()
var rendu_gpu := PackedFloat64Array()
var objets := PackedFloat64Array()
## Indice de la première image du régime établi (après les compilations du départ).
var debut_etabli := -1
## Images de plus de 40 ms, avec les effets vivants à cet instant (compilations au premier usage).
var accrocs := []
var types_vus := {}
var nouveaux_precedents := []
var prochain_effet := 0
var salves := 0
var effets := true
var derapage := false
var ticks_derapage := 0
var effets_derapage: Array[KartEffets] = []
var prochain_eclat := 0
var variante := ""
@onready var partie := get_parent()

## Le front d'appui doit être lu dans le même tick que la conduite.
class ConduiteDerapage extends KartInput:
	var kart: Kart
	var debut: int

	func lire(_delta: float) -> void:
		var cycle := fmod((Time.get_ticks_usec() - debut) / 1000000.0, 5.0)
		gaz = 1.0
		direction = 1.0 if cycle < 2.0 else 0.0
		derapage_appui = false
		if cycle >= 2.0:
			derapage = false
		elif not derapage and cycle > 0.1 and kart.au_sol and not kart.bloque:
			if kart.vitesse_avant >= kart.stats.derapage_vitesse_min:
				derapage_appui = true
				derapage = true


func _ready() -> void:
	partie.get_node("Combat").hasard.seed = 511
	var args := OS.get_cmdline_user_args()
	duree = maxi(1, args[args.find("--banc-jeu") + 1].to_int())
	effets = not "--banc-sans-effets" in args
	derapage = "--banc-derapage" in args
	var indice := args.find("--banc-variante")
	if indice >= 0 and indice + 1 < args.size():
		variante = args[indice + 1]
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	add_child(Borne.new(self, true))
	add_child(Borne.new(self, false))


## Chronomètre les rappels de script : la borne de priorité minimale ouvre chaque passe
## (_process ou _physics_process), celle de priorité maximale la ferme. L'écart entre
## la fin d'une passe physique et l'ouverture suivante couvre l'étape du moteur physique.
class Borne extends Node:
	var sonde
	var ouvre := true
	func _init(banc, ouverture: bool) -> void:
		sonde = banc
		ouvre = ouverture
		process_priority = -100000 if ouverture else 100000
		process_physics_priority = process_priority
	func _physics_process(_delta: float) -> void:
		sonde.borne(ouvre, true)
	func _process(_delta: float) -> void:
		sonde.borne(ouvre, false)

var _ouverture := 0
var _fin_physique := 0
var _scripts_physique := 0
var _moteur_physique := 0
var _scripts_process := 0

func borne(ouverture: bool, en_physique: bool) -> void:
	var instant := Time.get_ticks_usec()
	if ouverture:
		if _fin_physique:
			_moteur_physique += instant - _fin_physique
			_fin_physique = 0
		_ouverture = instant
	elif en_physique:
		_scripts_physique += instant - _ouverture
		_fin_physique = instant
	else:
		_scripts_process = instant - _ouverture

func _physics_process(_delta: float) -> void:
	if debut == 0:
		return
	var instant := Time.get_ticks_usec()
	_ticks_image += 1
	if tick:
		intervalles.append((instant - tick) / 1000.0)
	tick = instant
	if partie.solo:
		if derapage:
			var kart := partie.get_node_or_null("Karts/1") as Kart
			if kart and kart.derape and kart.au_sol:
				ticks_derapage += 1
		elif not partie.course:
			var cycle := (instant - debut) / 1000000.0
			Input.action_press("p1_accelerer")
			if fmod(cycle, 5) < 2:
				Input.action_press("p1_droite")
			else:
				Input.action_release("p1_droite")
		if effets and instant >= prochain_effet:
			prochain_effet = instant + 4000000
			salves += 1
			for arme in ["Mine glitch", "Bouclier"]:
				partie.get_node("Pouvoirs").objet(1, arme)

func resume(v: PackedFloat64Array) -> Dictionary:
	if v.is_empty():
		return {"n":0, "moy":0.0, "p50":0.0, "p95":0.0, "p99":0.0, "max":0.0, "sup33":0, "sup50":0}
	v.sort()
	return {"n":v.size(), "moy":moyenne(v),
		"p50":v[ceili(.50*v.size())-1], "p95":v[ceili(.95*v.size())-1],
		"p99":v[ceili(.99*v.size())-1], "max":v[-1], "sup33":depasse(v,33),
		"sup50":depasse(v,50)}

func depasse(v: PackedFloat64Array, seuil: float) -> int:
	var n := 0
	for x in v:
		if x > seuil:
			n += 1
	return n

func moyenne(v: PackedFloat64Array) -> float:
	var total := 0.0
	for x in v:
		total += x
	return total / v.size()

func _process(_delta: float) -> void:
	var instant := Time.get_ticks_usec()
	if debut == 0:
		var attendus := 8 if partie.solo else 7
		if partie.get_node("Karts").get_child_count() < attendus or partie.phase != "en_cours":
			return
		debut = instant
		precedent = instant
		# Les bornes tournent déjà pendant le chargement.
		_scripts_physique = 0
		_moteur_physique = 0
		print("BANC_JEU_DEBUT")
		if derapage and partie.solo:
			var kart := partie.get_node_or_null("Karts/1") as Kart
			if kart:
				var conduite := ConduiteDerapage.new()
				conduite.kart = kart
				conduite.debut = debut
				kart.add_child(conduite)
				kart.commandes = conduite
		elif partie.course and partie.solo:
			# Suivre le tracé avec la caméra locale et les mêmes entrées que les sept bots.
			var kart := partie.get_node("Karts/1") as Kart
			kart.commandes = preload("res://bots/conduite.gd").new()
			kart.add_child(kart.commandes)
		_appliquer_variante()
		return
	frames.append((instant - precedent) / 1000.0)
	precedent = instant
	var nouveaux := []
	for e: Dictionary in partie.get_node("Pouvoirs").effets.values():
		if not types_vus.has(e.type):
			types_vus[e.type] = true
			nouveaux.append(e.type)
	if frames[-1] > 40.0 and accrocs.size() < 40:
		accrocs.append({"s":snappedf((instant - debut) / 1000000.0, 0.01), "ms":frames[-1],
			"ticks":_ticks_image, "scripts_physique_ms":_scripts_physique / 1000.0,
			"scripts_process_ms":_scripts_process / 1000.0, "moteur_physique_ms":_moteur_physique / 1000.0,
			"nouveaux_effets":nouveaux_precedents + nouveaux, "roquettes":partie.get_node("Combat").roquettes.size()})
	_ticks_image = 0
	nouveaux_precedents = nouveaux
	if variante == "derapage_tous":
		_deraper_partout(instant)
	if debut_etabli < 0 and instant - debut >= 5000000:
		debut_etabli = frames.size()
	appels.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	objets.append(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	# La passe _process de cette image n'est pas encore close : on relève la précédente.
	processus.append(_scripts_process / 1000.0)
	physique.append(_scripts_physique / 1000.0)
	moteur.append(_moteur_physique / 1000.0)
	_scripts_physique = 0
	_moteur_physique = 0
	var vue := get_viewport().get_viewport_rid()
	rendu_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vue)
		+ RenderingServer.get_frame_setup_time_cpu())
	rendu_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vue))
	if instant - debut >= duree * 1000000:
		var pilotes := []
		var trajectoires := 0
		for kart in partie.get_node("Karts").get_children():
			if kart.trajectoire:
				trajectoires += 1
			if kart.skin:
				pilotes.append(kart.skin.nom)
		print("BANC_JEU ", JSON.stringify({"arene":partie.course.chemin.get_file().get_basename() if partie.course else partie.arene_id,
			"debut_ms":debut / 1000.0, "premiere_ms":frames[0], "salves":salves,
			"effets":effets, "derapage":derapage, "variante":variante,
			"ticks_derapage":ticks_derapage, "karts_derapage_force":effets_derapage.size(),
			"qualite":partie.get_node("Qualite").niveau if partie.has_node("Qualite") else -1, "pilotes":pilotes,
			"trajectoires":trajectoires, "taille":get_viewport().get_visible_rect().size,
			"echelle_3d":get_viewport().scaling_3d_scale,
			"accrocs":accrocs, "chronos":_bilan_chronos(),
			"etabli_ms":resume(frames.slice(debut_etabli) if debut_etabli >= 0 and debut_etabli < frames.size() else frames),
			"frames_ms":resume(frames), "ticks_ms":resume(intervalles),
			"scripts_process_ms":resume(processus), "scripts_physique_ms":resume(physique),
			"moteur_physique_ms":resume(moteur),
			"rendu_cpu_ms":resume(rendu_cpu), "rendu_gpu_ms":resume(rendu_gpu),
			"appels":resume(appels), "primitives":resume(primitives), "objets":resume(objets)}))
		# Playwright ferme la page après son dernier relevé rAF.
		if OS.has_feature("web"):
			set_process(false)
			set_physics_process(false)
		else:
			get_tree().quit()


## Variantes réservées au diagnostic.
func _appliquer_variante() -> void:
	match variante:
		"tableaux":
			if partie.solo and not partie.course:
				_tableaux()
		"sans_ombres":
			for lumiere in partie.find_children("*", "Light3D", true, false):
				lumiere.shadow_enabled = false
		"sans_pilotes":
			for rig in partie.find_children("KartRig", "", true, false):
				if rig.modele:
					rig.modele.visible = false
		"sans_decor":
			for maillage in partie.get_node("Arene").find_children("*", "GeometryInstance3D", true, false):
				maillage.visible = false
		"sans_hud":
			if partie.hud:
				partie.hud.visible = false
				partie.hud.process_mode = Node.PROCESS_MODE_DISABLED
		"sans_etiquettes":
			for etiquette in partie.find_children("Pseudo", "", true, false):
				etiquette.visible = false
				etiquette.process_mode = Node.PROCESS_MODE_DISABLED
		"sans_sons":
			for lecteur in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
				lecteur.stop()
				lecteur.process_mode = Node.PROCESS_MODE_DISABLED
			for bruitages in partie.find_children("*", "", false, false):
				if bruitages.get_script() and str(bruitages.get_script().resource_path).ends_with("bruitages.gd"):
					bruitages.process_mode = Node.PROCESS_MODE_DISABLED
		"sans_rig":
			for rig in partie.find_children("KartRig", "", true, false):
				rig.set_physics_process(false)
		"sans_combat_visuel":
			partie.get_node("Combat").set_physics_process(false)
		"chronos":
			_installer_chronos()
		"sans_particules":
			for type in ["GPUParticles3D", "CPUParticles3D"]:
				for particules in partie.find_children("*", type, true, false):
					_masquer_particules(particules)
			get_tree().node_added.connect(_masquer_particules)
		"derapage_tous":
			for kart in partie.get_node("Karts").get_children():
				var effets_kart := kart.get_node_or_null("KartEffets") as KartEffets
				if effets_kart:
					effets_derapage.append(effets_kart)
		"":
			pass
		_:
			push_error("Variante de banc inconnue : " + variante)


func _masquer_particules(noeud: Node) -> void:
	if noeud is GPUParticles3D or noeud is CPUParticles3D:
		noeud.hide()


## Pire cas visuel du dérapage : chaque kart émet comme s'il dérapait au palier maximal.
func _deraper_partout(instant: int) -> void:
	var eclat := instant >= prochain_eclat
	if eclat:
		prochain_eclat = instant + 1200000
	for effets_kart in effets_derapage:
		for liste in [effets_kart._etincelles, effets_kart._poussieres, effets_kart._flammes]:
			for p: GPUParticles3D in liste:
				if not p.emitting:
					p.emitting = true
		for p in effets_kart._etincelles:
			if p.amount_ratio != 1.0:
				p.amount_ratio = 1.0
		if eclat:
			for liste in [effets_kart._eclats, effets_kart._bouffees]:
				for p: GPUParticles3D in liste:
					p.restart()


# --- Chronos : chaque famille reçoit sa priorité, une borne la referme. ---
const FAMILLES := ["karts", "rigs", "sons", "combat", "pouvoirs", "cubes", "arene", "hud",
	"bruitages", "etiquettes", "effets_karts", "camera", "popups"]
var _chronos := {}
var _derniere_borne := 0
var _images_chronos := 0

class BorneFamille extends Node:
	var sonde
	var famille := ""
	func _init(banc, nom: String, priorite: int) -> void:
		sonde = banc
		famille = nom
		process_priority = priorite
		process_physics_priority = priorite
	func _physics_process(_delta: float) -> void:
		sonde.franchir(famille, true)
	func _process(_delta: float) -> void:
		sonde.franchir(famille, false)

func franchir(famille: String, en_physique: bool) -> void:
	var instant := Time.get_ticks_usec()
	var cle := ("phys_" if en_physique else "proc_") + famille
	if famille != "debut":
		_chronos[cle] = _chronos.get(cle, 0) + instant - _derniere_borne
	_derniere_borne = instant

func _famille(noeud: Node) -> String:
	if noeud is Kart:
		return "karts"
	if noeud is KartRig or (noeud.get_script() and str(noeud.get_script().resource_path).ends_with("kart_vinaigre.gd")):
		return "rigs"
	if noeud is AudioStreamPlayer3D:
		return "sons"
	if noeud is KartEffets:
		return "effets_karts"
	if noeud is Camera3D:
		return "camera"
	if noeud.name == "Pseudo":
		return "etiquettes"
	var script: Script = noeud.get_script()
	var chemin := str(script.resource_path) if script else ""
	for fin in ["combat.gd", "pouvoirs.gd", "cubes.gd", "hud.gd", "bruitages.gd", "ecran_mvp.gd"]:
		if chemin.ends_with(fin):
			return {"combat.gd":"combat", "pouvoirs.gd":"pouvoirs", "cubes.gd":"cubes",
				"hud.gd":"hud", "bruitages.gd":"bruitages", "ecran_mvp.gd":"popups"}[fin]
	if noeud.get_parent() == partie and noeud.name == "Arene":
		return "arene"
	return ""

func _installer_chronos() -> void:
	# Borne d'ouverture juste avant la première famille : tout le reste (priorité 0) la précède.
	add_child(BorneFamille.new(self, "debut", 5))
	for i in FAMILLES.size():
		add_child(BorneFamille.new(self, FAMILLES[i], 10 * (i + 1) + 5))
	_classer.call_deferred()
	get_tree().node_added.connect(func(n: Node): _classer_noeud.call_deferred(n))

func _classer() -> void:
	for noeud in get_tree().root.find_children("*", "", true, false):
		_classer_noeud(noeud)

func _classer_noeud(noeud: Node) -> void:
	if not is_instance_valid(noeud):
		return
	var famille := _famille(noeud)
	if famille.is_empty():
		return
	var priorite := 10 * (FAMILLES.find(famille) + 1)
	noeud.process_priority = priorite
	noeud.process_physics_priority = priorite

func _bilan_chronos() -> Dictionary:
	var bilan := {}
	for cle: String in _chronos:
		bilan[cle] = snappedf(_chronos[cle] / 1000.0 / maxi(frames.size(), 1), 0.001)
	return bilan


func _tableaux() -> void:
	for i in 2:
		await get_tree().create_timer(1.0).timeout
		print("BANC scores_", i)
		Input.action_press("p1_tableau_scores")
		await get_tree().create_timer(.5).timeout
		Input.action_release("p1_tableau_scores")
	await get_tree().create_timer(1.0).timeout
	# Garantir un vainqueur unique pour afficher son modèle sur le podium.
	partie.get_node("Combat").etats[1].eliminations = 100
	print("BANC podium")
	partie._changer_phase("scores", 10)
