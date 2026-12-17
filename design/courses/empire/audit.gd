extends "res://tests/audit_sols.gd"
## Avec le même balayage que l'audit générique, distinguer les quatre vols prévus.
var vides := [0,0,0,0]
func sonder(pose: Transform3D, d: float, x: float, zone: String) -> void:
	var p := pose.origin
	if is_equal_approx(p.z,-428) and p.x > 12 and p.x < 26:
		vides[0] += 1
	elif is_equal_approx(p.z,-428) and p.x > -57 and p.x < -43:
		vides[1] += 1
	elif is_equal_approx(p.x,5) and p.z > -191 and p.z < -161:
		vides[2] += 1
	elif is_zero_approx(p.z) and p.x > -7 and p.x < 17:
		vides[3] += 1
	else:
		super.sonder(pose, d, x, zone)

func verifier_trace(piste, nom: String, rives := false) -> void:
	super.verifier_trace(piste,nom,rives)
	print("Points en vol par rupture ",vides)
	# Les replacements se font un mètre après chaque porte dans le repère local.
	var poses: Array[Vector3] = []
	for porte in piste.portes:
		poses.append(porte.to_global(Vector3(0,0.2,-1)))
	for place in piste.grille:
		poses.append(place.global_position)
	var invalides := 0
	for p in poses:
		var requete := PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.1,p-Vector3.UP*0.9,1)
		var sol := espace.intersect_ray(requete)
		if sol.is_empty() or sol.normal.y < 0.57:
			invalides += 1
			print("Retour sans appui ",p)
	erreurs += invalides
	print("Appuis de grille et de replacement ",poses.size()-invalides,"/",poses.size())
	# Les glissières simplifiées doivent arrêter un kart des deux côtés.
	var manquantes := 0
	for porte in piste.portes:
		var origine: Vector3 = porte.global_position + Vector3.UP*0.65
		for sens in [-1,1]:
			var fin: Vector3 = origine + porte.global_basis.x*14*sens
			if espace.intersect_ray(PhysicsRayQueryParameters3D.create(origine,fin,1)).is_empty():
				print("Glissière manquante ",origine," côté ",sens)
				manquantes += 1
	erreurs += manquantes
	print("Glissières absentes aux portes ",manquantes)

	# Une plaque transposée à l’export s’active encore, mais ses flèches
	# s’enfoncent dans la chaussée. Vérifier l’orientation et les coins.
	var plaques := 0
	var defauts := 0
	var angle_max := 0.0
	for element in piste.get_children():
		if not element is Area3D or not element.name.begins_with("Turbo"):
			continue
		plaques += 1
		var axe: Transform3D = piste.repere(piste.curve.get_closest_offset(element.position))
		var angle := rad_to_deg(axe.basis.z.angle_to(element.basis.z))
		angle_max = maxf(angle_max,angle)
		var valide := angle < 1.0
		for x in [-2,2]:
			for z in [-2,2]:
				var coin: Vector3 = element.to_global(Vector3(x,0.03,z))
				var rayon := PhysicsRayQueryParameters3D.create(coin+Vector3.UP,coin-Vector3.UP,1)
				var appui := espace.intersect_ray(rayon)
				if appui.is_empty() or appui.position.y >= coin.y:
					valide = false
					print("Plaque dans le sol ",element.name," ",coin)
		if not valide:
			defauts += 1
	erreurs += defauts
	print("Plaques alignées et dégagées %d/%d, écart maximal %.2f°" % [plaques-defauts,plaques,angle_max])

	# Les massifs n'ont pas de collision en jeu. Vérifier leurs surfaces visuelles
	# dans une couche de test isolée pour détecter les traversées de chaussée.
	var terrain := StaticBody3D.new()
	terrain.collision_layer = 16
	piste.add_child(terrain)
	for decor in piste.get_node("Massif").get_children():
		if not decor is MeshInstance3D or decor.name in ["Route","Rives","Glissières","Tremplins","Horizon"]:
			continue
		var enveloppe := CollisionShape3D.new()
		var forme: ConcavePolygonShape3D = decor.mesh.create_trimesh_shape()
		forme.backface_collision = true
		enveloppe.shape = forme
		enveloppe.name = decor.name
		enveloppe.transform = decor.transform
		terrain.add_child(enveloppe)
	var intrusions := 0
	var precedent := -10
	for i in ceili(piste.curve.get_baked_length()*2):
		var pose: Transform3D = piste.repere(i*.5)
		for y: float in [0.12,1.5,4.0]:
			var depart := pose * Vector3(-9.45,0,0) + Vector3.UP*y
			var fin := pose * Vector3(9.45,0,0) + Vector3.UP*y
			var contact := espace.intersect_ray(PhysicsRayQueryParameters3D.create(depart,fin,16))
			if not contact.is_empty():
				if i-precedent>4:
					print("Décor sur la piste à ",i*.5," m ",contact.position," ",terrain.get_child(contact.shape).name)
				intrusions += 1
				precedent = i
	erreurs += intrusions
	print("Intersections avec les volumes visibles ",intrusions)

	# Les glissières font 10,40 m depuis l'axe en incluant leur chaperon.
	# Chercher aussi les murs qui mordent seulement sur la bordure extérieure.
	var murs := StaticBody3D.new()
	murs.collision_layer = 32
	piste.add_child(murs)
	var volume := CollisionShape3D.new()
	var parois: MeshInstance3D = piste.get_node("Massif/Parois")
	var solide := parois.mesh.create_trimesh_shape()
	solide.backface_collision = true
	volume.shape = solide
	volume.transform = parois.transform
	murs.add_child(volume)
	var collisions := 0
	var dernier_contact := -100
	var coudes := 0
	for k in range(1736*4,2640*4):
		var pose: Transform3D = piste.repere(k*0.25)
		var a := pose.origin + Vector3.UP*1.27
		var rayon := pose.basis.x * 10.45
		var impact := espace.intersect_ray(PhysicsRayQueryParameters3D.create(a-rayon,a+rayon,32))
		if not impact.is_empty():
			if k-dernier_contact > 12:
				print("Paroi dans la glissière à ",k*0.25," m ",impact.position)
				coudes += 1
			dernier_contact = k
			collisions += 1
	erreurs += collisions
	print("Murs dans les glissières du bunker ",coudes," secteurs, ",collisions," sondes en contact")
