## Sonde activée exclusivement par --banc-jeu SECONDES.
extends Node

var duree := 60
var debut := 0
var precedent := 0
var tick := 0
var frames := PackedFloat64Array()
var intervalles := PackedFloat64Array()
var appels := PackedFloat64Array()
var primitives := PackedFloat64Array()
var prochain_effet := 0
var salves := 0
@onready var partie := get_parent()

func _ready() -> void:
	partie.get_node("Combat").hasard.seed = 511
	var args := OS.get_cmdline_user_args()
	duree = maxi(1, args[args.find("--banc-jeu") + 1].to_int())

func _physics_process(_delta: float) -> void:
	if debut == 0:
		return
	var instant := Time.get_ticks_usec()
	if tick:
		intervalles.append((instant - tick) / 1000.0)
	tick = instant
	if partie.solo:
		var cycle := (instant - debut) / 1000000.0
		Input.action_press("p1_accelerer")
		if fmod(cycle, 5) < 2:
			Input.action_press("p1_droite")
		else:
			Input.action_release("p1_droite")
		if instant >= prochain_effet:
			prochain_effet = instant + 4000000
			salves += 1
			for arme in ["Mine glitch", "Bouclier"]:
				partie.get_node("Pouvoirs").objet(1, arme)

func resume(v: PackedFloat64Array) -> Dictionary:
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
		return
	frames.append((instant - precedent) / 1000.0)
	precedent = instant
	appels.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	if instant - debut >= duree * 1000000:
		print("BANC_JEU ", JSON.stringify({"arene":partie.arene_id, "salves":salves,
			"frames_ms":resume(frames), "ticks_ms":resume(intervalles),
			"appels":resume(appels), "primitives":resume(primitives)}))
		# Playwright ferme la page après son dernier relevé rAF.
		if OS.has_feature("web"):
			set_process(false)
			set_physics_process(false)
		else:
			get_tree().quit()
