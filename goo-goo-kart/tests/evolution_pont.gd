extends "res://tests/evolution_or.gd"
## Réenregistrer légalement GooGoo en conservant d'abord les réglages Or.
## Dans une copie isolée uniquement ; n'écrit que le dossier candidat donné.

func enfant() -> PackedVector4Array:
	if iteration == 0:
		var origine: Resource = load(Trace.chemin(circuit, 1000, seconde, relance))
		return origine.secteurs.duplicate()
	return super.enfant()

func mesurer(nouvelle: Trace) -> int:
	partie.remplir_bots(0)
	if partie.id_bot_or:
		partie._depart(partie.id_bot_or)
	partie._remplir_fantomes()
	kart = partie.get_node("Karts/" + str(partie.id_bot_or))
	if seconde:
		partie.places[partie.id_bot_or] = 1
	if relance or "--depart-pose" in OS.get_cmdline_user_args():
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
	pilote.trace = nouvelle
	for i in 8:
		await physics_frame
	partie.fin_ms = 0
	remplacements = 0
	var e: Dictionary = course.pilotes[partie.id_bot_or]
	var precedent := 0
	var position_precedente := kart.global_position
	var limite := 5000
	if population.size() == 8 and population[-1][0] < limite:
		limite = population[-1][0] + 1
	for tick in limite:
		await physics_frame
		if course.variante and preload("res://tests/controle_pont.gd").franchissements(course.variante, position_precedente, kart.global_position):
			break
		position_precedente = kart.global_position
		if remplacements or kart.paralyse or tick - precedent > 210:
			break
		if nouvelle.portes.size() and nouvelle.portes[-1] == tick:
			precedent = tick
			var porte := nouvelle.portes.size() - 1
			if porte > 0 and porte % pas == 0:
				var cout := tick - 0.32 * kart.vitesse_avant - 0.75 * kart.aura.points - 5 * kart.turbo_restant
				if not archives.has(porte) or cout < archives[porte][0]:
					archives[porte] = [cout, nouvelle.secteurs.slice(0, 2 * porte)]
		if e.temps:
			if e.passages.size() == course.tours and nouvelle.portes.size() == nombre and tick == nouvelle.points.size():
				return tick
			break
	return 5000 + nombre - nouvelle.portes.size()
