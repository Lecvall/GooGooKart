extends SceneTree
## nice -n 10 godot --headless --fixed-fps 60 --path goo-goo-kart -s res://tests/essai_sortie_pont.gd

const Cylindree := preload("res://modes/course/cylindree.gd")
const PONT := preload("res://modes/course/googoo/passerelle.tres")
var erreurs := 0
var rayons := 0
var espace: PhysicsDirectSpaceState3D


func _initialize() -> void:
	essayer.call_deferred()


func essayer() -> void:
	var piste: Path3D = load("res://modes/course/googoo/googoo.tscn").instantiate()
	root.add_child(piste)
	var variante := piste.get_node("Variante")
	var jardin := variante.get_node("Jardin")
	await physics_frame
	espace = piste.get_world_3d().direct_space_state
	balayer(jardin)
	print("%d rayons sur les surfaces roulables, %d sans appui" % [rayons, erreurs])
	for etat in [[1, 0, 0, false, false, 0], [2, 8, 8, false, false, 0],
			[3, 4, 30, true, true, 0.4], [3, 6, 32, true, true, 2.4]]:
		variante.appliquer(etat)
		await physics_frame
		var milieu := PONT.sample_baked(PONT.get_baked_length() / 2)
		if porte(milieu) != jardin.lattes.visible or not porte(Vector3(-72, 0, 17)):
			push_error("Collision incohérente pendant la phase %s" % [etat])
			erreurs += 1
		# Au tour 3, partir sur la culée après le barrage, sinon sur le tablier.
		var depart := PONT.get_baked_length() - (13.0 if etat[4] else 18.0)
		for cc in [300, 500, 1000]:
			var avant := erreurs
			for x: float in [-3.9, 0.0, 3.9, -3.6, 3.6]:
				var pose: Transform3D = jardin.repere(PONT, depart)
				pose = pose.translated_local(Vector3(x, 0.06, 0))
				if x < 0:
					# Un léger écart vers le talus reproduit la chute à gauche.
					pose.basis = pose.basis.rotated(Vector3.UP, 0.13)
				await rouler(pose, cc, x, absf(x) == 3.6)
			print("Tour %d, fonte %.1f s, %d cc : %d/5" % [etat[0], etat[5], cc, 5 - (erreurs - avant)])
	quit(int(erreurs > 0))


func porte(p: Vector3) -> bool:
	return not espace.intersect_ray(PhysicsRayQueryParameters3D.create(
		p + Vector3.UP * 0.08, p - Vector3.UP * 0.08, 1)).is_empty()


func balayer(jardin: Node) -> void:
	# Partir du rendu, indépendamment des StaticBody3D. Chaque quad du jardin
	# est émis dans l'ordre A D B, D C B. Serrer le pas à 10 cm à la jonction.
	for objet: MeshInstance3D in jardin.find_children("*", "MeshInstance3D", true, false):
		if not objet.mesh is ArrayMesh or objet.material_override not in [
				jardin.tons.sable, jardin.tons.joint, jardin.tons.rouge]:
			continue
		var faces := objet.mesh.get_faces()
		if faces.size() % 6 != 0: # Pointe de flèche peinte.
			continue
		for i in range(0, faces.size(), 6):
			var a := objet.to_global(faces[i])
			var b := objet.to_global(faces[i + 2])
			var c := objet.to_global(faces[i + 4])
			var d := objet.to_global(faces[i + 1])
			var pas := 0.1 if a.x < -50 and a.z > -5 and a.z < 32 else 0.4
			var n := ceili(maxf(a.distance_to(d), b.distance_to(c)) / pas)
			for j in n:
				var t := (j + 0.5) / n
				var gauche := a.lerp(d, t)
				var droite := b.lerp(c, t)
				var m := ceili(gauche.distance_to(droite) / pas)
				for k in m:
					var p := gauche.lerp(droite, (k + 0.5) / m)
					rayons += 1
					if not porte(p):
						if erreurs < 5:
							push_error("Sol visible sans collision à %s" % p)
						erreurs += 1


func rouler(pose: Transform3D, cc: int, x: float, saut: bool) -> void:
	var kart: Kart = load("res://karts/kart.tscn").instantiate()
	kart.stats = Cylindree.reglages(cc)
	kart.commandes = KartInput.new()
	kart.add_child(kart.commandes)
	kart.commandes.gaz = 1.0
	kart.transform = pose
	kart.en_course = true
	kart.velocity = -pose.basis.z * kart.stats.vitesse_max
	root.add_child(kart)
	var haut := 0.0
	for tick in 180:
		kart.commandes.derapage_appui = saut and tick == 3
		await physics_frame
		haut = maxf(haut, kart.position.y)
		if kart.position.z < -4 or kart.position.y < -0.02:
			break
	if kart.position.y < -0.02 or kart.position.z >= -4 or not kart.au_sol or (saut and haut < 0.15):
		push_error("%d cc, décalage %.1f m, saut %s : échec à %s" % [cc, x, saut, kart.position])
		erreurs += 1
	kart.free()
