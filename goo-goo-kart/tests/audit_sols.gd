extends SceneTree
## nice -n 10 godot --headless --fixed-fps 60 -s tests/audit_sols.gd -- blocus_2 voie_lardon googoo hmigo
## Sans argument, vérifier Le Blocus 2. --details liste toutes les anomalies.
## La normale locale suit les boucles de la Voie Lardon. Les rives décoratives
## de GooGoo sont derrière les murets et ne font pas partie de la route.

var espace: PhysicsDirectSpaceState3D
var sonde := PhysicsPointQueryParameters3D.new()
var blocus := false
var magnetique := false
var rayon := PhysicsRayQueryParameters3D.new()
var balayage := PhysicsShapeQueryParameters3D.new()
var capsule: Transform3D
var erreurs := 0
var bilan := {}
var details := false


func _initialize() -> void:
	essayer.call_deferred()


func essayer() -> void:
	var kart: Kart = load("res://karts/kart.tscn").instantiate()
	var collision: CollisionShape3D = kart.get_node("Collision")
	capsule = collision.transform
	balayage.shape = collision.shape
	balayage.collision_mask = kart.collision_mask & 1
	rayon.collision_mask = balayage.collision_mask
	kart.free()
	var circuits := OS.get_cmdline_user_args()
	details = "--details" in circuits
	if details:
		circuits.remove_at(circuits.find("--details"))
	if circuits.is_empty():
		circuits.append("blocus_2")
	for nom in circuits:
		var piste = load("res://modes/course/%s/%s.tscn" % [nom, nom]).instantiate()
		root.add_child(piste)
		await physics_frame
		await physics_frame
		espace = piste.get_world_3d().direct_space_state
		# Ne pas prendre une voiture garée ou une façade pour le sol.
		blocus = nom == "blocus_2"
		var exclusions: Array[RID] = []
		if blocus:
			exclusions.append(piste.get_node("Campus/CampusConstruit/ObstaclesEtBatiments").get_rid())
		magnetique = piste.gravite_piste
		sonde.exclude = exclusions
		sonde.collision_mask = balayage.collision_mask
		rayon.exclude = exclusions
		balayage.exclude = exclusions
		bilan.clear()
		print(nom)
		if nom == "alpinus":
			await verifier_alpinus(piste)
		else:
			verifier_trace(piste, nom)
		if blocus:
			verifier_parking(piste)
		print(bilan)
		piste.free()
	quit(int(erreurs > 0))


func verifier_trace(piste, nom: String) -> void:
	var longueur: float = piste.curve.get_baked_length()
	var n := ceili(longueur / 0.4)
	for i in n:
		var d := longueur * i / n
		var pose: Transform3D = piste.repere(d)
		var largeur := Vector2.ONE * 8.0 # Couloir libre de la maison.
		var marge := 0.0
		match nom:
			"blocus_2":
				largeur = Vector2.ONE * 6.4
				var s: PackedFloat32Array = piste.get_node("Campus").stations
				var bord := 7.02 + 1.13 * smoothstep(3, 10, absf(d - s[16]))
				if d >= s[7] and d < s[9]:
					bord = 7.55
				elif d >= s[4] and d < s[12]:
					bord = 8.6
				elif (d >= s[22] and d < s[24]) or (d >= s[26] and d < s[28]):
					bord = 9.9
				marge = bord - largeur.x
			"voie_lardon":
				largeur = Vector2.ONE * 9.6
			"googoo":
				largeur = piste.get_node("Variante/Jardin").largeurs(piste.curve, d)
				marge = 1.2
		# Pas latéral <= 40 cm, rives incluses à 5 cm de la couture.
		sonder(pose, d, 0, "route")
		for signe: float in [-1, 1]:
			var l := largeur.x if signe < 0 else largeur.y
			var pas := ceili((l - 0.05) / 0.4)
			for j in range(1, pas + 1):
				sonder(pose, d, signe * (l - 0.05) * j / pas, "route")
			if marge > 0:
				var rive := pose.translated_local(Vector3.DOWN * (0.16 if nom == "googoo" else 0.012))
				sonder(rive, d, signe * (l + 0.25), "rive")
				var m := ceili((marge - 0.35) / 0.35)
				for j in range(1, m + 1):
					sonder(rive, d, signe * (l + 0.25 + (marge - 0.35) * j / m), "abords")


func verifier_parking(piste) -> void:
	# Les places sont des instances tournées, au-delà des pavés.
	for place: Transform3D in piste.get_node("Campus").boites.parking:
		for i in 10:
			for j in 17:
				var point := place * Vector3((i + 0.5) / 10 - 0.5, 0.5, (j + 0.5) / 17 - 0.5)
				var d: float = piste.curve.get_closest_offset(point)
				var axe: Transform3D = piste.repere(d)
				var ecart := point - axe.origin
				sonder(Transform3D(axe.basis, point), d, 0, "parking")
				if Vector2(ecart.x, ecart.z).length() > piste.largeur + piste.marge_replacement:
					signaler(bilan.parking, "replacement", "parking", d, ecart.dot(axe.basis.x), point)


func sonder(pose: Transform3D, d: float, x: float, zone: String) -> void:
	if not bilan.has(zone):
		bilan[zone] = {"points": 0, "vertical": 0, "oblique": 0, "capsule": 0, "depart_occupe": 0, "mince": 0, "replacement": 0}
	var compte: Dictionary = bilan[zone]
	compte.points += 1
	var p := pose * Vector3(x, 0, 0)
	var haut := pose.basis.y
	var avant := -pose.basis.z
	if blocus:
		sonde.position = p - haut * 0.35
		# Jolt peut considérer l'intérieur d'un maillage ouvert comme
		# plein. Exiger une forme volumique au point sondé.
		var plein := false
		for contact in espace.intersect_point(sonde):
			var corps: StaticBody3D = contact.collider
			var proprietaire := corps.shape_find_owner(contact.shape)
			var forme := corps.shape_owner_get_shape(proprietaire, 0)
			if forme is BoxShape3D or forme is ConvexPolygonShape3D:
				plein = true
				break
		if not plein:
			signaler(compte, "mince", zone, d, x, p)
	for type in ["vertical", "oblique"]:
		var axe := haut if magnetique else Vector3.UP
		if type == "oblique":
			axe = haut + avant * 0.7
		rayon.from = p + axe * 0.18
		rayon.to = p - axe * 0.18
		var hit := espace.intersect_ray(rayon)
		if hit.is_empty() or absf((hit.position - p).dot(haut)) > 0.10 or hit.normal.dot(haut) < 0.57:
			if details:
				print("  ", hit)
			signaler(compte, type, zone, d, x, p)
	# Pas de réception à 49 m/s, avec une composante latérale vers le bord.
	# La capsule part entièrement au-dessus du sol (cast_motion ignore les
	# formes déjà en contact), puis traverse le plan attendu à mi-pas.
	var direction := (avant + pose.basis.x * signf(x) * 0.25).normalized()
	balayage.motion = direction * (49.0 / 60) - haut * 0.62
	balayage.transform = Transform3D(pose.basis, p - balayage.motion / 2) * capsule
	if espace.cast_motion(balayage)[0] >= 1:
		balayage.motion = Vector3.ZERO
		if espace.intersect_shape(balayage, 1).is_empty():
			signaler(compte, "capsule", zone, d, x, p)
		else:
			# Un départ dans un obstacle ne permet pas de conclure sur le sol.
			compte.depart_occupe += 1
			if blocus:
				erreurs += 1


func signaler(compte: Dictionary, type: String, zone: String, d: float, x: float, p: Vector3) -> void:
	if compte[type] < 2 or details:
		print("%s %s à %.2f m, x=%.2f, %s" % [type, zone, d, x, p])
	compte[type] += 1
	erreurs += 1


func verifier_alpinus(piste: Path3D) -> void:
	var club := piste.get_node("Bifurcation")
	club.set_physics_process(false)
	# Comme pour les façades du Blocus, isoler le sol du séparateur central.
	var exclusions: Array[RID] = [club.get_node("Rails").get_rid()]
	rayon.exclude = exclusions
	balayage.exclude = exclusions
	# Chaque section comporte deux triangles roulants puis deux de sous-face.
	# Échantillonner les arêtes communes aussi, y compris dans les deux voies.
	var faces: PackedVector3Array = club.get_node("Scene/Sol").mesh.get_faces()
	for i in range(0,faces.size(),12):
		var d := piste.curve.get_closest_offset(club.projeter(faces[i]))
		for decalage in [0,3]:
			var a := faces[i+decalage]
			var b := faces[i+decalage+1]
			var c := faces[i+decalage+2]
			if a.distance_to(b) < 10:
				var ancien := a
				a = c
				c = ancien
			elif a.distance_to(c) < 10:
				var ancien := a
				a = b
				b = ancien
			var direction := (b-c).normalized()
			var n := ceili((b-c).length()/.81)
			var largeur := ceili(a.distance_to(b))
			for j in n+1:
				var bord := b.lerp(c,float(j)/n)
				for k in largeur:
					sonder(Transform3D(Basis.looking_at(direction),a.lerp(bord,(k+.5)/largeur)),d,0,"route")
	for t in [0.0,PI/2,-PI/2]:
		club.temps = t/1.35 + TAU/1.35
		club._animer()
		await physics_frame
		await physics_frame
		for tablier in club.tabliers:
			var longueur: float = tablier.get_child(1).position.z*2
			var n := ceili(longueur/.8)
			for j in n+1:
				for x in range(-10,11):
					sonder(tablier.transform.translated_local(Vector3(0,0,longueur*j/n)),longueur*j/n,x,"pont")
