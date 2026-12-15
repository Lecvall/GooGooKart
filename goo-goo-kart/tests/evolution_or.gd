extends SceneTree
## Toutes les évaluations utilisent le vrai kart, les portes et le mode Speedrun.
const Trace := preload("res://bots/trace.gd")
const PROFILS := [
	Vector4(2.6, 5.2, 2, 1), Vector4(1.7, 4.3, 0.85, 1), Vector4(2.6, 6.2, 2, 2),
	Vector4(1.6, 4, 2, 1), Vector4(2.3, 5.5, 2, 2), Vector4(0.7, 2, 2, 1)
]
var rng := RandomNumberGenerator.new()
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
	if seconde:
		args.remove_at(args.find("--file"))
	if relance:
		args.remove_at(args.find("--relance"))
	if ((relance and not seconde) or args.size() < 3 or args[0] not in ["alpinus", "hmigo", "blocus_2", "voie_lardon", "googoo"]
			or not args[1].is_absolute_path() or not args[2].is_valid_int() or int(args[2]) < 1
			or (args.size() > 3 and not args[3].is_valid_int())):
		push_error("Arguments : piste dossier_absolu nombre_evaluations [graine] [--file [--relance]]")
		quit(2)
		return
	circuit = args[0]
	dossier = args[1].path_join(circuit + Trace.suffixe(seconde, relance))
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
	partie.charger_course("res://modes/course/%s/%s.tscn" % [circuit, circuit], 1000, true)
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
	if iteration < PROFILS.size() * 3:
		var profil: Vector4 = PROFILS[iteration % PROFILS.size()]
		var reglage := Vector4(1, 1, 0, 1.5 if iteration < PROFILS.size() else (1 if iteration < PROFILS.size()*2 else 0))
		for i in nombre:
			genes.append(profil)
			genes.append(reglage)
		return genes
	# Tournoi biaisé vers les meilleurs, croisement d'un intervalle puis mutations.
	genes = population[mini(rng.randi_range(0, 7), rng.randi_range(0, 7))][1].duplicate()
	if not archives.is_empty() and rng.randf() < 0.70:
		var cle: int = archives.keys()[rng.randi_range(0, archives.size() - 1)]
		var prefixe: PackedVector4Array = archives[cle][1]
		for i in prefixe.size():
			genes[i] = prefixe[i]
		var profil: Vector4 = PROFILS[rng.randi_range(0, PROFILS.size()-1)]
		var reglage := Vector4(rng.randf_range(0.78, 1.33), rng.randf_range(0.65, 1.55), rng.randf_range(-2.7, 2.7), rng.randf_range(0, 2))
		for i in range(cle, mini(nombre, cle + pas)):
			genes[2*i] = profil
			genes[2*i+1] = reglage
		return genes
	if rng.randf() < 0.35:
		var autre: PackedVector4Array = population[rng.randi_range(0, 7)][1]
		var debut := rng.randi_range(0, nombre - 1)
		for i in range(debut, rng.randi_range(debut + 1, nombre)):
			genes[2*i] = autre[2*i]
			genes[2*i+1] = autre[2*i+1]
	for mutation in rng.randi_range(1, 4):
		var debut := rng.randi_range(0, nombre - 1)
		var taille := rng.randi_range(1, maxi(2, nombre / 6))
		if rng.randf() < 0.1:
			debut = 0
			taille = nombre
		var choix := rng.randi_range(0, 7)
		var valeur := [rng.randf_range(0.2, 4.2), rng.randf_range(1.5, 8), rng.randf_range(0.5, 2.8), float(rng.randi_range(1, 3)),
			rng.randf_range(0.70, 1.45), rng.randf_range(0.5, 1.8), rng.randf_range(-3, 3), rng.randf_range(0, 2)][choix] as float
		for i in range(debut, mini(nombre, debut + taille)):
			genes[2*i + choix/4][choix%4] = valeur
	return genes

func mesurer(trace: Trace) -> int:
	# Recréer le kart à chaque essai. CharacterBody3D conserve le contact
	# au sol du dernier pas même après une relance sur la grille.
	partie.remplir_bots(1 if seconde else 0)
	partie.remplir_bots(2 if seconde else 1)
	kart = partie.get_node("Karts/" + str(partie.id_bot_or))
	if relance:
		partie._commencer(true)
		partie.fin_ms = 0
		for i in 30:
			await physics_frame
			if kart.is_on_floor():
				break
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
		if remplacements or kart.paralyse or tick - precedent > 210:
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
				return tick
			break
	return 5000 + nombre - trace.portes.size()
