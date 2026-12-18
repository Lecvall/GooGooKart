extends "res://tests/capturer_trajectoires.gd"
## Variantes incorporelles sur la même grille, puis réessai du gagnant seul
## avec les trois autres médailles. Aucun état de kart n'est réinjecté.
const Trace := preload("res://bots/trace.gd")
const Pont := preload("res://tests/controle_pont.gd")

## Les variantes d'un même préfixe repartent toutes de la grille. Les commandes
## qui gagnent sont enregistrées par noter(), sans restaurer un état de kart.
class Pilote extends "res://bots/diamant.gd":
	var corrections := {}

	func conduire(delta: float, sur_trace := false) -> void:
		var ordre: Array = corrections.get(trace.points.size(), [])
		if ordre.is_empty():
			super.conduire(delta)
			return
		# Courtes fenêtres de braquage, de maintien ou de relâchement.
		reglage.z += ordre[2]
		reglage.x *= ordre[3]
		if ordre[4] > 0:
			profil.w = ordre[4]
			profil.z = 2
			reglage.y = 8
		super.conduire(delta)
		if ordre[5] >= 0:
			derapage = ordre[5] > 0
		if ordre[6] != 0:
			direction = ordre[6]
		# Comparer aussi les fenêtres prises à fond au freinage du pilote.
		frein = 0
		gaz = 1

func lancer() -> void:
	await preparer()
	var dossier := OS.get_cmdline_user_args()[-1]
	var plans: Array = JSON.parse_string(FileAccess.get_file_as_string(dossier.path_join("plans.json")))
	var original: int = partie.ids_bots_medailles.diamant
	var total: int = course.tours * course.piste.portes.size()
	var commandes := "--commandes" in OS.get_cmdline_user_args()
	var horizon := int(OS.get_cmdline_user_args()[-2]) if commandes else total
	var affiner := "--affiner" in OS.get_cmdline_user_args()
	var reference := "--reference" in OS.get_cmdline_user_args()
	var carbo: int = partie.PILOTES.FICHES.find(partie.PILOTES.fiche_par_id(&"carbo"))
	var concurrents := []
	var bilans := []
	for i in plans.size():
		var id := original
		if i:
			id = partie.prochain_bot
			partie.prochain_bot -= 1
			# L'inscription en phase de départ passe par la grille native.
			if not partie._inscrire_kart(id, "Essai %d" % i, carbo, false, "diamant"):
				quit(2)
				return
			partie.ids_bots_medailles["essai_%d" % i] = id
			partie.ids_bots_medailles.diamant = original
		var kart: Kart = partie.get_node("Karts/" + str(id))
		verifier(kart.fantome and not kart.trajectoire_active() and partie.places[id] == 0, "grille invalide")
		var pilote: Node = kart.commandes
		if commandes:
			pilote = Pilote.new()
			kart.add_child(pilote)
			kart.commandes = pilote
			for chemin in ["KartRig", "KartEffets", "Pseudo"]:
				kart.get_node(chemin).process_mode = Node.PROCESS_MODE_DISABLED
		var t := Trace.new()
		# Une trace affinée commande par commande conserve son point de départ sectoriel.
		t.secteurs = pilote.trace.get_meta("secteurs_recherche", pilote.trace.secteurs).duplicate()
		verifier(t.secteurs.size() == 2 * total, "réglages incomplets")
		for plage: Array in plans[i]:
			if commandes:
				for pas in range(int(plage[0]), int(plage[1])):
					pilote.corrections[pas] = plage
				continue
			for j in range(int(plage[0]), int(plage[1])):
				for k in range(2, plage.size(), 2):
					var axe := int(plage[k])
					var index := 2 * j + (axe >> 2)
					var valeur: Variant = plage[k + 1]
					if valeur is Dictionary:
						valeur = clampf(t.secteurs[index][axe % 4] + valeur.ecart, valeur.min, valeur.max)
					t.secteurs[index][axe % 4] = valeur
		t.profil = t.secteurs[0]
		pilote.trace = t
		pilote.enregistrer = true
		var bilan := {"portes": 0, "pas": 0, "faute": "", "dernier": 0}
		if commandes:
			bilan.partiels = []
		if affiner:
			bilan.pertes = []
			bilan.pertes.resize(total)
			bilan.pertes.fill(1)
		# Course.chuter() replace le kart. Ne pas intercepter le signal tombe,
		# dont la présence modifierait le comportement de retour natif.
		kart.replace.connect(func():
			if reference or not bilan.pas:
				bilan.faute = "replacement")
		concurrents.append([kart, course.pilotes[id], bilan, kart.global_position])
		bilans.append(bilan)
	partie.fin_ms = 0
	var arrivees := {}
	while course.pas < 18000:
		await physics_frame
		if partie.phase == "depart":
			continue
		var pas: int = course.pas - 1
		if reference:
			for m: String in MEDAILLES:
				var e: Dictionary = course.pilotes[partie.ids_bots_medailles[m]]
				if e.temps and not arrivees.has(m):
					arrivees[m] = pas
		var reste := false
		for concurrent: Array in concurrents:
			var kart: Kart = concurrent[0]
			var e: Dictionary = concurrent[1]
			var b: Dictionary = concurrent[2]
			if b.pas or b.faute:
				continue
			var c := kart.commandes
			# Pondérer le prochain tirage, sans changer le classement au chrono.
			if affiner and b.portes < total and pas > 45:
				b.pertes[b.portes] += int(kart.turbo_restant <= 0.0) + 4 * int(c.frein > 0.0)
			var secteur: int = total if e.temps else (e.tour - 1) * course.piste.portes.size() + e.porte
			if kart.hors_piste or e.abandon or c.objet_appui or c.retour_appui:
				b.faute = "sortie ou commande interdite"
			elif course.variante and Pont.franchissements(course.variante, concurrent[3], kart.global_position) and (kart.is_on_floor() or concurrent[3].distance_to(kart.global_position) >= 8):
				b.faute = "barrière"
			elif secteur != b.portes:
				if secteur != b.portes + 1:
					b.faute = "porte sautée"
				b.portes = secteur
				b.dernier = pas
				if commandes:
					b.partiels.append([pas, kart.vitesse_avant, kart.turbo_restant, kart.charge, kart.aura.points])
					if secteur == horizon and horizon < total:
						b.pas = pas
			elif pas - b.dernier > (155 if commandes and course.variante else 600):
				b.faute = "bloqué"
			concurrent[3] = kart.global_position
			if e.temps and not b.faute and b.portes == total and e.passages.size() == course.tours:
				b.pas = pas
			reste = reste or not (b.pas or b.faute)
		if not reste and (not reference or arrivees.size() == 4):
			break
	if "--exporter" in OS.get_cmdline_user_args() and bilans[0].pas and not bilans[0].faute:
		var t: Trace = concurrents[0][0].commandes.trace
		if commandes:
			t.set_meta("commandes_optimisees", true)
		verifier(t.portes.size() == total and t.points.size() == bilans[0].pas, "trace incomplète")
		verifier(ResourceSaver.save(t, dossier.path_join("diamant.res"), ResourceSaver.FLAG_COMPRESS) == OK, "écriture impossible")
	print("DIAMANT ", JSON.stringify({"bilans": bilans, "arrivees": arrivees, "total": total, "erreurs": erreurs}))
	await terminer()
