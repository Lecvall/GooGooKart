extends SceneTree
## Contrôle des données ; les arrivées sont mesurées par essai_diamant.gd.
const Trace := preload("res://bots/trace.gd")
const PORTES := {"googoo":27, "alpinus":116, "hmigo":117, "blocus_2":135, "voie_lardon":78, "aleatoire":135, "empire":268}

func _initialize() -> void:
	var nombre := 0
	for circuit: String in PORTES:
		for cc in ([1000] if circuit == "empire" else [300, 500, 1000]):
			var chemin := "res://bots/diamant_tas/%s_%d.res" % [circuit, cc]
			assert(ResourceLoader.exists(chemin), chemin)
			var t: Trace = load(chemin)
			assert(t != null and t.points.size() > 0, chemin)
			assert(t.points.size() == t.volant.size() and t.points.size() == t.boutons.size(), chemin)
			var secteurs := t.secteurs
			if secteurs.is_empty() and circuit == "alpinus" and cc == 1000:
				secteurs = t.get_meta("secteurs_recherche")
				var capture: Resource = load("res://bots/trajectoires/alpinus_1000_diamant.res")
				assert(t.points.size() == capture.duree_pas, chemin)
			assert(t.portes.size() == PORTES[circuit] and secteurs.size() == PORTES[circuit]*2, chemin)
			assert(t.portes[0] == 0, chemin)
			var precedent := -1
			for porte in t.portes:
				assert(porte > precedent and porte < t.points.size(), chemin)
				precedent = porte
			for i in t.points.size():
				assert(t.points[i].is_finite() and is_finite(t.volant[i]), chemin)
				assert(absf(t.volant[i]) <= 1.0 and (t.boutons[i] & ~7) == 0, chemin)
			for gene in secteurs:
				assert(gene.is_finite(), chemin)
			nombre += 1
	print("DIAMANT DONNEES OK : ", nombre, " traces, commandes finies et secteurs complets")
	quit()
