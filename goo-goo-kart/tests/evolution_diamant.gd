extends SceneTree
## Toutes les évaluations utilisent le vrai kart, les portes et le mode Speedrun.
const Diamant := preload("res://bots/diamant.gd")
const Trace := preload("res://bots/trace.gd")
const PROFILS := [
	Vector4(2.6, 5.2, 2, 1), Vector4(1.7, 4.3, 0.85, 1), Vector4(2.6, 6.2, 2, 2),
	Vector4(1.6, 4, 2, 1), Vector4(2.3, 5.5, 2, 2), Vector4(0.7, 2, 2, 1)
]
var amorce: Trace
var rng := RandomNumberGenerator.new()
var cc := 1000
var arrivee_propre := "--arrivee-propre" in OS.get_cmdline_user_args()
var sobre := "--sobre" in OS.get_cmdline_user_args()
var humain := "--humain" in OS.get_cmdline_user_args()
var compagnons := "--compagnons" in OS.get_cmdline_user_args()
var circuit: String
var dossier: String
var partie: Node
var course: Node
var kart: Kart
var remplacements := 0
var population: Array = []
# Meilleurs préfixes à chaque groupe de portes, y compris les tours suivants.
var archives := {}
var pas: int
var nombre: int
var iteration := 0
var seconde := "--file" in OS.get_cmdline_user_args()
var relance := "--relance" in OS.get_cmdline_user_args()

func _initialize() -> void:
	lancer.call_deferred()

func lancer() -> void:
	var args := OS.get_cmdline_user_args()
	if "--fantomes-physiques" in args:
		args.remove_at(args.find("--fantomes-physiques"))
	var ia := args.find("--amorce")
	if ia >= 0:
		amorce = load(args[ia+1])
		args.remove_at(ia+1)
		args.remove_at(ia)
	var icc := args.find("--cc")
	if icc >= 0:
		cc = int(args[icc + 1])
		args.remove_at(icc + 1)
		args.remove_at(icc)
	if arrivee_propre:
		args.remove_at(args.find("--arrivee-propre"))
	if sobre:
		args.remove_at(args.find("--sobre"))
	if humain:
		args.remove_at(args.find("--humain"))
	if compagnons:
		args.remove_at(args.find("--compagnons"))
	if seconde:
		args.remove_at(args.find("--file"))
	if relance:
		args.remove_at(args.find("--relance"))
	if (cc not in [300,500,1000] or args.size() < 3 or args[0] not in ["alpinus", "hmigo", "blocus_2", "voie_lardon", "googoo"]
			or not args[1].is_absolute_path() or not args[2].is_valid_int() or int(args[2]) < 1
			or (args.size() > 3 and not args[3].is_valid_int())):
		push_error("Arguments : piste dossier_absolu nombre_evaluations [graine] [--cc 300|500|1000] [--file] [--relance] [--compagnons]")
		quit(2)
		return
	circuit = args[0]
	dossier = args[1].path_join(circuit + "_" + str(cc) + Trace.suffixe(seconde, relance) + ("_quatuor" if compagnons else "") + ("_humain" if humain else "") + ("_sobre" if sobre else "") + ("_arrivee" if arrivee_propre else ""))
	if DirAccess.make_dir_recursive_absolute(dossier) != OK:
		push_error("Dossier inaccessible " + dossier)
		quit(2)
		return
	rng.seed = int(args[3]) if args.size() > 3 else 441
	seed(441)
	partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.joueurs_min = 1
	root.add_child(partie)
	partie.charger_course("res://modes/course/%s/%s.tscn" % [circuit, circuit], cc, true)
	course = partie.course
	course.balade_s = 0
	await physics_frame
	if seconde:
		partie.remplir_bots(1)
	partie.bot_or = true
	partie.remplir_bots(2 if seconde else 1)
	await physics_frame
	nombre = course.piste.portes.size() * course.tours
	pas = 2 if circuit == "googoo" else 5
	var chemin := dossier.path_join("population.dat")
	if FileAccess.file_exists(chemin):
		var sauvegarde := FileAccess.open(chemin, FileAccess.READ)
		var suivi = sauvegarde.get_var() if sauvegarde else null
		if (not suivi is Array or suivi.size() != 4 or not suivi[2] is Array or suivi[2].is_empty()
				or suivi[2][0][1].size() != 2 * nombre or not suivi[3] is Dictionary):
			push_error("Sauvegarde incompatible " + chemin)
			quit(2)
			return
		iteration = suivi[0]
		rng.state = suivi[1]
		population = suivi[2]
		archives = suivi[3]
	while iteration < int(args[2]):
		var trace := Trace.new()
		trace.secteurs = enfant()
		trace.profil = trace.secteurs[0]
		var score: int = await mesurer(trace)
		var record: bool = score < 5000 and (population.is_empty() or score < population[0][0])
		if record:
			var erreur := ResourceSaver.save(trace, dossier.path_join("candidat.res"), ResourceSaver.FLAG_COMPRESS)
			if erreur != OK or DirAccess.rename_absolute(dossier.path_join("candidat.res"), dossier.path_join("champion.res")) != OK:
				push_error("Écriture du champion impossible")
				quit(1)
				return
		var temps := "%.3f s" % (score / 60.0) if score < 5000 else "incomplet"
		print("%s %d %s secteurs=%d aura=%d %s" % [circuit, iteration, temps, trace.portes.size(), kart.aura.points, "*" if record else ""])
		population.append([score, trace.secteurs])
		population.sort_custom(func(a, b): return a[0] < b[0])
		if population.size() > 8:
			population.pop_back()
		iteration += 1
		var fichier := FileAccess.open(chemin + ".tmp", FileAccess.WRITE)
		if not fichier:
			push_error("Écriture de la population impossible")
			quit(1)
			return
		fichier.store_var([iteration, rng.state, population, archives])
		fichier.close()
		if DirAccess.rename_absolute(chemin + ".tmp", chemin) != OK:
			quit(1)
			return
	quit(0 if population[0][0] < 5000 else 1)

func enfant() -> PackedVector4Array:
	var genes := PackedVector4Array()
	if arrivee_propre and iteration < 18:
		genes = amorce.secteurs.duplicate()
		for i in range(nombre-2,nombre):
			genes[2*i] = Vector4(0.3*float(iteration/6),1.0+float(iteration/6),0.0,1.0)
			genes[2*i+1] = Vector4(0.65+0.13*float(iteration%6),1.5,0.0,1.5)
		return genes
	if sobre and iteration < 15:
		for i in nombre:
			genes.append(Vector4(0.65,2.2,0.0,1.0))
			genes.append(Vector4([0.65,0.8,1.0,1.15,1.3][iteration%5], 1.0+0.3*float(iteration/5), 0.0,1.0))
		return genes
	if humain and iteration < 15:
		var ancien: Trace = load(Diamant.guide_chemin(circuit, seconde))
		genes = ancien.secteurs.duplicate()
		for i in nombre:
			genes[2*i+1].w = 10.0
			genes[2*i+1].x = [0.7,0.85,1.0,1.15,1.3][iteration%5]
			genes[2*i].w = 1.0 + float(iteration/5)
		return genes
	if iteration >= 18 and iteration < 48:
		var ancien: Trace = amorce if amorce else load(Diamant.guide_chemin(circuit, seconde))
		genes = ancien.secteurs.duplicate()
		for i in nombre:
			genes[2*i+1].w = 3.0 if iteration < 33 else 4.0
			genes[2*i+1].x = [0.7, 0.85, 1.0, 1.15, 1.3][(iteration-18)%5]
			genes[2*i].w = 1.0 + float(((iteration-18)%15)/5)
		return genes
	if circuit == "googoo" and iteration >= 4 and iteration < 18:
		var ancien: Trace = amorce if amorce else load(Diamant.guide_chemin(circuit, seconde))
		genes = ancien.secteurs.duplicate()
		for i in nombre:
			if i % piste_portes() in [6, 7]:
				genes[2*i] = Vector4(1.7, 3.2, 0.1 if iteration < 11 else 2.0, 1)
				genes[2*i+1] = Vector4(0.65 + float((iteration - 4) % 7) * 0.12, 1.0, 0.0, 0.0)
		return genes
	if iteration < 4:
		var ancien: Trace = amorce if amorce else load(Diamant.guide_chemin(circuit, seconde, relance)) if ResourceLoader.exists(Diamant.guide_chemin(circuit, seconde, relance)) else load(Diamant.guide_chemin(circuit, seconde))
		if ancien and ancien.secteurs.size() == nombre * 2:
			genes = ancien.secteurs.duplicate()
			if iteration > 0:
				for i in nombre:
					genes[2*i].w = 3.0 if iteration == 1 else 2.0
					if iteration == 3:
						genes[2*i+1].x *= 0.85
			return genes
	if iteration < 18:
		var profil: Vector4 = PROFILS[iteration % PROFILS.size()]
		var reglage := Vector4(1, 1, 0, 1.5 if iteration < PROFILS.size() else (1 if iteration < PROFILS.size()*2 else 0))
		for i in nombre:
			genes.append(profil)
			genes.append(reglage)
		return genes
	# Une course incomplète doit explorer sa dernière difficulté atteinte.
	# Les mutations tardives sont sans effet tant que ce passage bloque.
	if not population.is_empty() and population[0][0] >= 5000 and rng.randf() < 0.80:
		genes = population[0][1].duplicate()
		var frontiere: int = nombre - (population[0][0] - 5000)
		var debut := clampi(frontiere-rng.randi_range(1,4), 0, nombre-1)
		var profil: Vector4 = PROFILS[rng.randi_range(0,PROFILS.size()-1)]
		var reglage := Vector4(rng.randf_range(0.65,1.4),rng.randf_range(0.7,1.8),rng.randf_range(-4,4),rng.randf_range(0,2))
		for i in range(debut,mini(nombre,frontiere+4)):
			genes[2*i] = profil
			genes[2*i+1] = reglage
		return genes
	# Mutations locales des meilleurs secteurs, avec exploration occasionnelle.
	var parent := mini(rng.randi_range(0, population.size()-1), rng.randi_range(0, population.size()-1))
	genes = population[parent][1].duplicate()
	if rng.randf() < 0.12 and not archives.is_empty():
		var cle: int = archives.keys()[rng.randi_range(0, archives.size()-1)]
		var prefixe: PackedVector4Array = archives[cle][1]
		for i in prefixe.size():
			genes[i] = prefixe[i]
	for mutation in rng.randi_range(1, 2):
		var debut := rng.randi_range(0, nombre-1)
		var taille := rng.randi_range(1, maxi(2, nombre / 15))
		if rng.randf() < 0.08:
			debut = 0
			taille = nombre
		var choix := rng.randi_range(0,7)
		var ecart := rng.randfn(0, [0.35,0.65,0.25,1.0,0.10,0.15,0.6,0.4][choix])
		for i in range(debut, mini(nombre, debut+taille)):
			var v: float = genes[2*i+choix/4][choix%4] + ecart
			genes[2*i+choix/4][choix%4] = clampf(v, [0.0,0.0,0.1,1.0,0.5,0.35,-7.0,0.0][choix], [5.0,12.0,3.8,3.0,1.6,2.2,7.0,12.0 if humain else 5.0][choix])
	return genes

func mesurer(trace: Trace) -> int:
	# Scène neuve : mêmes phases des obstacles et mêmes contacts pour chaque candidat.
	partie.free()
	await process_frame
	seed(441)
	partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.joueurs_min = 1
	root.add_child(partie)
	partie.charger_course("res://modes/course/%s/%s.tscn" % [circuit, circuit], cc, true)
	course = partie.course
	course.balade_s = 0
	await physics_frame
	partie.bot_or = true
	partie.remplir_bots(0)
	kart = partie.get_node("Karts/" + str(partie.id_bot_or))
	partie.places[partie.id_bot_or] = 1 if seconde else 0
	kart.commandes.free()
	kart.commandes = preload("res://bots/diamant.gd").new()
	kart.set_meta("bot_medaille", "diamant")
	kart.add_child(kart.commandes)
	if compagnons:
		var id_diamant: int = partie.id_bot_or
		partie._inscrire_kart(-2, "Or témoin", 0, true, "or")
		partie._inscrire_kart(-3, "Argent témoin", 0, false, "argent")
		partie._inscrire_kart(-4, "Bronze témoin", 0, false, "bronze")
		partie.id_bot_or = id_diamant
	await physics_frame
	if relance:
		partie._commencer(true)
		partie.fin_ms = 0
		for i in 30:
			await physics_frame
		if not kart.is_on_floor():
			return 5000 + nombre
	kart.replace.connect(func(): remplacements += 1)
	partie._commencer(true)
	var pilote = kart.commandes
	pilote.enregistrer = true
	pilote.trace = trace
	for i in 8:
		await physics_frame
	partie.fin_ms = 0
	remplacements = 0
	var e: Dictionary = course.pilotes[partie.id_bot_or]
	var precedent := 0
	var limite := 5000
	if population.size() == 8 and population[-1][0] < limite:
		limite = population[-1][0] + 1
	for tick in limite:
		await physics_frame
		if remplacements or tick - precedent > 300:
			break
		if trace.portes.size() and trace.portes[-1] == tick:
			precedent = tick
			var porte := trace.portes.size() - 1
			if porte > 0 and porte % pas == 0:
				# Valoriser la vitesse et les figures en sortie de secteur. Seul
				# le temps complet réel peut remplacer le champion.
				var cout := tick - 0.32 * kart.vitesse_avant - 0.75 * kart.aura.points - 5 * kart.turbo_restant
				if not archives.has(porte) or cout < archives[porte][0]:
					archives[porte] = [cout, trace.secteurs.slice(0, 2 * porte)]
		if e.temps:
			if e.passages.size() == course.tours and trace.portes.size() == nombre and tick == trace.points.size():
				if arrivee_propre:
					pilote.enregistrer = false
					for attente in 90:
						await physics_frame
					if remplacements:
						return 5000
				return tick
			break
	print("INCOMPLET ", {"tick":trace.points.size(), "porte":e.porte, "tour":e.tour, "position":kart.global_position, "vitesse":kart.vitesse_avant, "replacements":remplacements, "abscisse":course.abscisse_kart(kart)})
	return 5000 + nombre - trace.portes.size()

func piste_portes() -> int:
	return course.piste.portes.size()
