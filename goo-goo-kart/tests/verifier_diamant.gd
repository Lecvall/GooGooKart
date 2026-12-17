extends SceneTree
## Contrôle des données ; les arrivées sont mesurées par essai_diamant.gd.
const Trace := preload("res://bots/trace.gd")
const PORTES := {"googoo":27, "alpinus":116, "hmigo":117, "blocus_2":135, "voie_lardon":78}

func _initialize() -> void:
	var nombre := 0
	for circuit: String in PORTES:
		for cc in [300, 500, 1000]:
			var chemin := "res://bots/diamant_tas/%s_%d.res" % [circuit, cc]
			assert(ResourceLoader.exists(chemin), chemin)
			var t: Trace = load(chemin)
			assert(t != null and t.points.size() > 0, chemin)
			assert(t.points.size() == t.volant.size() and t.points.size() == t.boutons.size(), chemin)
			assert(t.portes.size() == PORTES[circuit] and t.secteurs.size() == PORTES[circuit]*2, chemin)
			assert(t.portes[0] == 0, chemin)
			var precedent := -1
			for porte in t.portes:
				assert(porte > precedent and porte < t.points.size(), chemin)
				precedent = porte
			for i in t.points.size():
				assert(t.points[i].is_finite() and is_finite(t.volant[i]), chemin)
				assert(absf(t.volant[i]) <= 1.0 and (t.boutons[i] & ~7) == 0, chemin)
			for gene in t.secteurs:
				assert(gene.is_finite(), chemin)
			nombre += 1
	print("DIAMANT DONNEES OK : ", nombre, " traces, commandes finies et secteurs complets")
	quit()
