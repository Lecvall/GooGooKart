extends SceneTree
## Même départ arrêté et même graine que tests/essai_cylindrees.gd.
var replacements := 0
var erreurs := 0

func _initialize() -> void:
	essayer.call_deferred()

func essayer() -> void:
	for cc in [300, 500, 1000]:
		await tour(cc)
	quit(int(erreurs > 0))

func tour(cc: int) -> void:
	seed(441)
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.joueurs_min = 1
	root.add_child(partie)
	partie.charger_course("res://modes/course/empire/empire.tscn", cc)
	var course: Node = partie.course
	course.balade_s = 0
	await physics_frame
	# Garder le modèle pour mesurer le saut des quatre roues en mode sans écran.
	partie.solo = "--derapages" in OS.get_cmdline_user_args()
	partie.remplir_bots(1)
	partie.solo = false
	await physics_frame
	partie.fin_ms = 0
	await physics_frame
	var kart: Kart = partie.get_node("Karts/-1")
	var camera := KartCamera.new()
	camera.cible = kart
	partie.add_child(camera)
	camera.make_current()
	var bas := 0.0
	var haut := 1.0
	var libre := INF
	var ecart := INF
	var largeur := INF
	var obstacle := 0
	var pont: float = course.abscisse(Vector3(70,127,-428))
	var arrive_pont := false
	var turbos := 0
	var en_turbo := false
	var debut_bunker := 0
	var fin_bunker := 0
	var espace := kart.get_world_3d().direct_space_state
	replacements = 0
	kart.replace.connect(func(): replacements += 1)
	var e: Dictionary = course.pilotes[-1]
	var options := OS.get_cmdline_user_args()
	if "--passages" in options or "--derapages" in options or "--pieges" in options:
		if "--pieges" in options:
			await pieges(cc, course, kart)
		elif "--derapages" in options:
			await derapages(cc, course, kart, e)
		else:
			await passages(cc, course, kart, camera, e)
		partie.queue_free()
		await process_frame
		await process_frame
		return
	var entree: float = course.abscisse(Vector3(-130,240,-335))
	var sortie: float = course.abscisse(Vector3(5,2,-43))
	var portes := 0
	var total: int = course.piste.portes.size()
	print(cc, " cc, ", course.piste.curve.get_baked_length(), " m, ", total, " portes")
	var en_air := false
	var debut := Vector3.ZERO
	var sommet := 0.0
	for tick in range(1, 12001):
		await physics_frame
		var centre := kart.position + Vector3.UP*0.7
		var place := camera.unproject_position(centre).y / root.get_visible_rect().size.y
		var dans_puits := kart.position.z > -191 and kart.position.z < -123.59 and absf(kart.position.x-5) < 11
		if not arrive_pont:
			if kart.turbo_actif() and not en_turbo:
				turbos += 1
			en_turbo = kart.turbo_actif()
			if tick > 60 and e.abscisse >= pont:
				arrive_pont = true
				print("%d cc, première montée %.2f s, %d turbos" % [cc,tick/60.0,turbos])
		if debut_bunker == 0 and tick > 60 and e.abscisse > entree:
			debut_bunker = tick
		if fin_bunker == 0 and tick > 60 and e.abscisse > sortie:
			fin_bunker = tick
		if e.abscisse > 1300 and e.abscisse < sortie:
			haut = minf(haut,place)
			bas = maxf(bas,place)
			if not espace.intersect_ray(PhysicsRayQueryParameters3D.create(centre,camera.global_position,1)).is_empty():
				obstacle += 1
			var plafond := espace.intersect_ray(PhysicsRayQueryParameters3D.create(centre,centre+Vector3.UP*50,1))
			if not plafond.is_empty():
				libre = minf(libre,plafond.position.y-centre.y)
			if dans_puits:
				largeur = minf(largeur,10-absf(kart.position.x-5))
				if kart.position.y > 49.85:
					ecart = minf(ecart,-123.59-kart.position.z)
				if tick%8 == 0 and "--details" in OS.get_cmdline_user_args():
					print("Puits ", kart.position," caméra ",camera.position," écran ",place)
		if "--details" in OS.get_cmdline_user_args() and tick % 60 == 0:
			print(tick," ",e.porte," ",snappedf(e.abscisse,0.1)," ",kart.position," ", kart.velocity)
		if not kart.au_sol and not en_air:
			debut = kart.position
			sommet = debut.y
			en_air = true
		if en_air:
			sommet = maxf(sommet,kart.position.y)
			if kart.au_sol:
				if debut.distance_to(kart.position)>5:
					print("Vol ",debut," à ", kart.position," sommet ",snappedf(sommet,0.01))
				en_air = false
		if e.porte != portes % total:
			portes += 1
			assert(e.porte == portes % total)
		if e.temps or e.tour > 1:
			print("%d cc, %.2f s, %d/%d portes, %d replacements" % [cc, tick/60.0, portes, total, replacements])
			print("Bunker %.2f s" % ((fin_bunker-debut_bunker)/60.0))
			print("Écran %.2f à %.2f, obstacles %d, plafond %.2f, puits %.2f de côté et %.2f devant" % [haut,bas,obstacle,libre,largeur,ecart])
			if portes != total or replacements or obstacle or bas >= 1 or haut <= 0 or libre <= 1 or largeur <= 1 or ecart <= 1:
				erreurs += 1
			break
		if tick == 12000 or replacements > 2:
			push_error("%d cc bloqué à la porte %d, position %s" % [cc,e.porte,kart.position])
			erreurs += 1
			break
	partie.queue_free()
	await process_frame
	await process_frame

# Commandes directes, sans les ralentissements et les corrections du pilote automatique.
func passages(cc: int, course: Node, kart: Kart, camera: KartCamera, e: Dictionary) -> void:
	kart.commandes = KartInput.new()
	kart.add_child(kart.commandes)
	for site in ["Montée", "Puits", "Nord 1", "Nord 2", "Tank"]:
		var origine: Vector3 = {
			"Montée": Vector3(-158,156,-180), "Puits": Vector3(5,110,-209),
			"Nord 1": Vector3(41,128,-428), "Nord 2": Vector3(-28,131,-428),
			"Tank": Vector3(-22,12,0)
		}[site]
		var distance: float = course.abscisse(origine)
		var pose: Transform3D = course.piste.repere(distance)
		var avant := -pose.basis.z.slide(Vector3.UP).normalized()
		var nombre := 2 if site == "Montée" else (4 if site == "Puits" else 3)
		for essai in nombre:
			var turbo: bool = essai == 2 or (site == "Montée" and essai == 1)
			e.porte = 0
			for i in course.piste.distances.size():
				if course.piste.distances[i] <= distance:
					e.porte = i
			e.abscisse = distance
			e.precedent = pose.origin
			kart._point_retour = Transform3D(Basis.looking_at(avant), pose.origin + Vector3.UP*0.04)
			kart.replacer()
			kart.commandes.gaz = 1.0
			kart.commandes.derapage_appui = false
			kart.aura.reinitialiser()
			kart.aura.points = 100 if turbo else 0
			var facteur := 1.0
			if turbo or essai == 3:
				kart.turbo(1.0)
				facteur = kart.aura.multiplicateur(true) * kart.stats.turbo_multiplicateur
			elif essai == 1 and site == "Puits":
				facteur = 0.1
				kart.commandes.gaz = 0.1
			kart.velocity = -pose.basis.z * kart.stats.vitesse_max * facteur
			replacements = 0
			var vol := 0
			var appui := false
			var ok := false
			var recul := INF
			var depart := false
			var pente := 0.0
			var reception := false
			var contact := 0
			var vitesse_apres := 0.0
			var duree_turbo := 0.0
			var fin_turbo := INF
			var rebond := false
			var angle_camera := 0.0
			var variation := 0.0
			for tick in range(1,901):
				await physics_frame
				if replacements:
					break
				if site == "Montée":
					if kart.position.z < -225 and kart.position.z > -262:
						recul = minf(recul, camera.global_position.distance_to(kart.position))
					if kart.position.z < -307:
						print(cc," cc montée, essai ",essai," en ",snappedf(tick/60.0,0.01)," s, recul minimal ",recul)
						ok = recul > 7
						break
					continue
				if site != "Puits":
					kart.commandes.derapage_appui = not appui and (vol >= 3 if essai == 1 else (kart.position-pose.origin).dot(avant) > 12)
					appui = appui or kart.commandes.derapage_appui
				if not kart.au_sol and tick > 3:
					vol += 1
				if site == "Puits" and kart.position.z > -191 and not depart:
					depart = true
					kart.commandes.gaz = 1.0
				if site == "Puits" and depart:
					if kart.au_sol and vol > 0 and not reception:
						reception = true
						contact = tick
						duree_turbo = kart.turbo_restant
						pente = rad_to_deg(kart.normale_sol.angle_to(Vector3.UP))
						print(cc," cc réception ",essai," à ",kart.position," pente ",snappedf(pente,0.1),"°")
					if reception and tick == contact + 60:
						vitesse_apres = kart.velocity.length()
					if reception and not kart.turbo_actif() and is_inf(fin_turbo):
						fin_turbo = kart.position.z
					if reception and not kart.au_sol:
						rebond = true
					var angle := rad_to_deg(camera.global_rotation.x)
					if kart.position.y < 95 and kart.position.z < -135:
						variation = maxf(variation,absf(angle - angle_camera))
					angle_camera = angle
				if site == "Puits" and kart.position.z > -43:
					print("%d cc, essai %d, après 1 s %.2f m/s, sortie en %.2f s à %.2f m/s" % [cc,essai,vitesse_apres,(tick-contact)/60.0,kart.velocity.length()])
					print("Variation caméra au plus ",snappedf(variation,0.01),"° par pas, rebond ",rebond)
					ok = pente >= 25 and variation < 3.0 and not rebond and vol > 0 and vol <= 85 and e.porte >= course.piste.distances.bsearch(course.abscisse(Vector3(5,2,-43)))-1
					# Le bonus doit démarrer au contact et s'éteindre avant le virage du tank.
					var vitesse_normale := kart.stats.vitesse_max * kart.aura.multiplicateur(true)
					ok = ok and duree_turbo > 1.4 and vitesse_apres > vitesse_normale * 1.4
					for pas in 150:
						if not kart.turbo_actif() or kart.position.z >= 30 or replacements:
							break
						await physics_frame
					fin_turbo = minf(fin_turbo, kart.position.z)
					print("Turbo de réception %.2f s, marge avant le virage %.1f m" % [duree_turbo, 30-fin_turbo])
					ok = ok and not kart.turbo_actif() and replacements == 0 and fin_turbo < 30
					break
				if site != "Puits" and kart.au_sol and vol > 6 and not kart.aura.en_vol:
					ok = kart.aura.points >= 20 and kart.turbo_actif() and kart.aura.anneau and kart.aura.message.begins_with("FIGURE")
					break
			if site != "Montée":
				print(cc," cc ",site," essai ",essai," vol ",snappedf(vol/60.0,0.01)," s, ",kart.position," aura ",kart.aura.points," turbo ",kart.turbo_restant," replacements ",replacements)
			if not ok:
				erreurs += 1
				push_error("%s, essai %d en %d cc" % [site,essai,cc])

# Mesurer le décollage par rapport à la surface, même quand l'altitude diminue.
func derapages(cc: int, course: Node, kart: Kart, e: Dictionary) -> void:
	kart.commandes = KartInput.new()
	kart.add_child(kart.commandes)
	var rig := kart.get_node("KartRig") as KartRig
	var stations := {
		"Descente": Vector3(-218,195,-237), "Montée": Vector3(-158,190,-234),
		"Galerie": Vector3(110,193,-240), "Tunnel": Vector3(5,44,-126),
		"Plat": Vector3(5,2,-18)
	}
	for site in stations:
		var d: float = course.abscisse(stations[site])
		var pose: Transform3D = course.piste.repere(d)
		var avant := -pose.basis.z.slide(Vector3.UP).normalized()
		for turbo in [false,true]:
			e.porte = course.piste.distances.bsearch(d)-1
			e.abscisse = d
			e.precedent = pose.origin
			kart.reapparaitre(Transform3D(Basis.looking_at(avant),pose.origin + Vector3.UP*0.04))
			kart.commandes.remettre_a_zero()
			kart.commandes.gaz = 1.0
			kart.aura.reinitialiser()
			if turbo:
				kart.turbo(1.0)
			kart.velocity = -pose.basis.z * kart.stats.vitesse_max * (kart.stats.turbo_multiplicateur if turbo else 1.0)
			replacements = 0
			for i in 8:
				await physics_frame
			var contact := kart.au_sol
			var vol := 0
			var hauteur := 0.0
			var roues := 0.0
			var repos := garde_au_sol(rig)
			var accrochage := kart.floor_snap_length
			var origine := kart.position
			var normale := kart.normale_sol
			kart.commandes.derapage = true
			kart.commandes.direction = -1.0 if turbo else 1.0
			for tick in 32:
				kart.commandes.derapage_appui = tick == 0
				await physics_frame
				if kart.au_sol:
					break
				vol += 1
				roues = maxf(roues, garde_au_sol(rig) - repos)
				hauteur = maxf(hauteur, (kart.position-origine).dot(normale))
			print(cc," cc ",site," turbo ",turbo," contact ",contact," vol ",vol," pas, hauteur ",snappedf(hauteur,0.01)," m, roues ",snappedf(roues,0.01)," m, dérapage ",kart.derape)
			if not is_equal_approx(kart.floor_snap_length,accrochage) or not contact or not kart.derape or vol < 4 or hauteur < 0.10 or roues < 0.2 or replacements:
				erreurs += 1
				push_error("Saut de dérapage sur %s en %d cc" % [site,cc])

func garde_au_sol(rig: KartRig) -> float:
	var marge := INF
	var espace := rig.get_world_3d().direct_space_state
	for nom in rig.roues:
		var p: Vector3 = rig.roues[nom].global_position
		var sol := espace.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP,p-3*Vector3.UP,1))
		if sol.is_empty():
			return -INF
		marge = minf(marge,(p-sol.position).dot(sol.normal)-rig.rayons_roues[nom])
	return marge

# À chaque poste, vérifier l'avertissement, l'esquive, le coup puis l'immunité.
func pieges(cc: int, course: Node, kart: Kart) -> void:
	var garnison: Node = course.piste.get_node("Garnison")
	var pouvoirs: Node = course.partie.get_node("Combat").pouvoirs
	await physics_frame
	garnison.set_physics_process(false)
	var valides := 0
	for danger in garnison.dangers:
		var date: float = danger.periode * 2 - danger.decalage
		garnison.temps = date + 0.1
		garnison.touches.clear()
		garnison._physics_process(0.0)
		var but: Transform3D = danger.cible
		kart.global_position = but.origin
		garnison._physics_process(0.0)
		var ok: bool = danger.mire.visible and not pouvoirs.actif(-1,"paralyse")
		garnison.temps = date + danger.AVIS - 0.2
		garnison._physics_process(0.0)
		ok = ok and danger.projectile.visible and not danger.actif
		var lateral := -5.0 if (but.origin-course.piste.curve.get_closest_point(but.origin)).dot(but.basis.x)>0 else 5.0
		kart.global_position = but*Vector3(lateral,0.0,0.0)
		garnison.temps = date + danger.AVIS + 0.05
		garnison._physics_process(0.0)
		ok = ok and danger.onde.visible and not pouvoirs.actif(-1,"paralyse")
		kart.global_position = but.origin
		garnison._physics_process(0.0)
		ok = ok and pouvoirs.actif(-1,"paralyse")
		for n in pouvoirs.effets.keys():
			if pouvoirs.effets[n].type == "paralyse":
				pouvoirs.retirer.rpc(n)
		garnison.temps += 0.1
		garnison._physics_process(0.0)
		ok = ok and not pouvoirs.actif(-1,"paralyse")
		garnison.temps += danger.IMPACT
		garnison._physics_process(0.0)
		if ok and not danger.actif:
			valides += 1
		else:
			push_error("Échec du poste %s en %d cc" % [danger.name,cc])
			erreurs += 1
	print("%d cc, %d/%d postes validés" % [cc,valides,garnison.dangers.size()])
