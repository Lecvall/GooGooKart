extends SceneTree
## nice -n 10 godot --headless --fixed-fps 60 -s tests/essai_receptions.gd

const Cylindree := preload("res://modes/course/cylindree.gd")
var erreurs := 0


func _initialize() -> void:
	essayer.call_deferred()


func essayer() -> void:
	for nom in ["googoo", "hmigo"]:
		var piste = load("res://modes/course/%s/%s.tscn" % [nom, nom]).instantiate()
		root.add_child(piste)
		if nom == "googoo":
			# La branche de la courbe principale est ouverte au dernier tour.
			piste.get_node("Variante").appliquer([3, 5, 25, true, true, 2.4])
		await physics_frame
		for cc in [300, 500, 1000]:
			if nom == "googoo":
				var avant := erreurs
				for corps in piste.get_node("Variante/Jardin").tremplins:
					await franchir(corps, cc)
				print("%d cc, %d/9 réceptions de tremplin" % [cc, 9 - (erreurs - avant)])
			await rouler(piste, cc)
		piste.free()
	quit(int(erreurs > 0))


func creer(pose: Transform3D, cc: int) -> Kart:
	var kart: Kart = load("res://karts/kart.tscn").instantiate()
	kart.stats = Cylindree.reglages(cc)
	kart.commandes = KartInput.new()
	kart.add_child(kart.commandes)
	kart.en_course = true
	kart.transform = pose
	kart.velocity = -pose.basis.z * kart.stats.vitesse_max
	kart.commandes.gaz = 1
	root.add_child(kart)
	kart.replace.connect(func(): echec("Replacement à %d cc" % cc))
	return kart


func franchir(corps: StaticBody3D, cc: int) -> void:
	var rampe := corps.get_node("Rampe") as MeshInstance3D
	var faces := rampe.mesh.get_faces()
	var direction := (faces[1] - faces[0]).slide(Vector3.UP).normalized()
	var pied := (faces[0] + faces[2]) / 2
	var pose := Transform3D(Basis.looking_at(direction), pied - direction * 3 + Vector3.UP * 0.02)
	for x: float in [0, -1.7, 1.7]:
		var kart := creer(pose.translated_local(Vector3.RIGHT * x), cc)
		var sommet := 0.0
		var recu := false
		for tick in 150:
			await physics_frame
			sommet = maxf(sommet, kart.position.y)
			if kart.position.y < -0.02:
				break
			if sommet > 1.1 and kart.position.y < 0.1 and kart.au_sol:
				recu = true
				break
		if not recu:
			echec("%s, %d cc, x=%.1f, sommet %.2f, fin %s" % [corps.name, cc, x, sommet, kart.position])
		kart.free()


func rouler(piste, cc: int) -> void:
	var kart := creer(piste.repere(0).translated_local(Vector3.UP * 0.05), cc)
	var longueur: float = piste.curve.get_baked_length()
	var precedent := 0.0
	var parcours := 0.0
	var vmax := 0.0
	var saut := false
	for i in 12000:
		var d: float = piste.curve.get_closest_offset(kart.position)
		parcours += wrapf(d - precedent, -longueur / 2, longueur / 2)
		precedent = d
		var pose: Transform3D = piste.repere(d)
		if kart.position.y < pose.origin.y - 0.25:
			break
		vmax = maxf(vmax, kart.velocity.length())
		if parcours >= longueur * 2:
			print(piste.name, " %d cc, deux tours, vitesse maximale %.2f m/s" % [cc, vmax])
			break
		var avance := clampf(kart.velocity.length() * 0.33, 5, 12)
		var cible: Transform3D = piste.repere(d + avance)
		var angle := pose.basis.z.angle_to(piste.repere(d + 18).basis.z)
		var vitesse := lerpf(kart.stats.vitesse_max, 15.0 + cc * 0.006, smoothstep(0.10, 0.65, angle))
		var cmd := kart.commandes
		cmd.gaz = vitesse / kart.stats.vitesse_max
		cmd.frein = 1.0 if kart.velocity.length() > vitesse + 5 else 0.0
		var but := kart.to_local(cible.origin)
		cmd.direction = clampf(atan2(but.x, -but.z) * 3.3, -1, 1)
		cmd.derapage_appui = not saut and d > 9 and d < 15
		saut = (saut or cmd.derapage_appui) and d < longueur - 10
		await physics_frame
	if parcours < longueur * 2:
		echec("%s %d cc à %.1f m, %s" % [piste.name, cc, parcours, kart.position])
	kart.free()


func echec(message: String) -> void:
	push_error(message)
	erreurs += 1
