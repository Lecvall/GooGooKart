## Vérifie les deux voies sur trois tours avec les vraies portes de Course.
extends "res://tests/essai_portes_cordes.gd"

func essayer() -> void:
	var objets := preparer("res://modes/course/alpinus/alpinus.tscn")
	var course = objets[1]
	var piste: Path3D = objets[2]
	var club := piste.get_node("Bifurcation")
	course.bifurcation = club
	var e: Dictionary = course.pilotes[1]
	var longueur := piste.curve.get_baked_length()
	var d := 0.0
	for tour in 3:
		while d < longueur*(tour+1)+2:
			d += 49.0/60
			var p := piste.curve.sample_baked(fmod(d,longueur))
			if tour != 1 and p.z < -422 and p.z > -602 and absf(p.x)<48:
				p.x = absf(p.x)
			course.mesurer(e,p,roundi(d*1000/49))
			if absf(p.z+512)<.5 and absf(p.x)<48:
				verifier(course._retour(e).origin.x*p.x>0,"Mauvaise branche au replacement")
	verifier(e.temps>0 and objets[3].teleportations==0,"Trois tours attendus sans replacement")
	verifier(club.positions_notes[1].x == -35.0,"Position de note absente du serveur")
	print("Club Alpinus · ",longueur," m · ",e.tour," tours · ",objets[3].teleportations," replacements")
	# Un kart sans accélération reste posé pendant deux oscillations.
	var kart := preload("res://karts/kart.tscn").instantiate()
	kart.add_child(KartInput.new())
	kart.position = Vector3(185,56.2,-418)
	root.add_child(kart)
	var ecart := 0.0
	for tick in 600:
		await physics_frame
		if tick > 30:
			var hauteur: float = club.retour(kart.transform,false).origin.y - .25
			ecart = maxf(ecart,absf(kart.position.y-hauteur))
	verifier(ecart<.1,"Le kart a quitté le tablier mobile.")
	print("Écart maximal sur le pont en mètres ",ecart)
	kart.free()
	objets[0].free()
	quit(int(erreurs>0))
