extends SceneTree
## nice -n 10 godot --headless --fixed-fps 60 -s tests/roulage_blocus.gd

const Cylindree := preload("res://modes/course/cylindree.gd")
var piste
var erreurs := 0


func _initialize() -> void:
	essayer.call_deferred()


func essayer() -> void:
	piste = load("res://modes/course/blocus_2/blocus_2.tscn").instantiate()
	root.add_child(piste)
	await physics_frame
	for cc in [150, 500, 1000]:
		for cote in [0, -1, 1]:
			await tour(cc, cote)
	quit(int(erreurs > 0))


func tour(cc: int, cote: int) -> void:
	var kart: Kart = load("res://karts/kart.tscn").instantiate()
	kart.stats = Cylindree.reglages(cc)
	kart.commandes = KartInput.new()
	kart.add_child(kart.commandes)
	kart.en_course = true
	kart.transform = piste.repere(0).translated_local(Vector3.UP * 0.06)
	root.add_child(kart)
	var stations: PackedFloat32Array = piste.get_node("Campus").stations
	var longueur: float = piste.curve.get_baked_length()
	var precedent := 0.0
	var parcours := 0.0
	var saut := false
	var hauteur := 0.0
	var glisse := 0
	var impulsion := -1
	var vmax := 0.0
	var ecart := 0.0
	var etat := "%d cc, côté %d" % [cc, cote]
	kart.replace.connect(func(): echec(etat + " replacement"))
	for i in 7200:
		var d: float = piste.curve.get_closest_offset(kart.position)
		parcours += wrapf(d - precedent, -longueur / 2, longueur / 2)
		precedent = d
		var pose: Transform3D = piste.repere(d)
		var local := pose.affine_inverse() * kart.position
		if local.y < -0.24 or absf(local.x) > piste.largeur + piste.marge_replacement:
			echec("%s à %.2f m, %s, écart %s" % [etat, d, kart.position, local])
			break
		vmax = maxf(vmax, kart.velocity.length())
		if absf(d - stations[8]) < 8:
			ecart = maxf(ecart, absf(local.x))
		if absf(d - stations[8]) < 15:
			hauteur = maxf(hauteur, local.y)
		if parcours >= longueur:
			if hauteur < 0.15 or glisse == 0 or (cote != 0 and ecart < 6.65):
				echec("%s, trajectoire incomplète (saut %.2f m)" % [etat, hauteur])
			print(etat, " tour complet, vmax %.1f, rive pont %.2f, dérapage %d pas" % [vmax, ecart, glisse])
			break
		var cmd := kart.commandes
		var avance := clampf(kart.velocity.length() * 0.32, 5, 12)
		var cible: Transform3D = piste.repere(d + avance)
		var angle := pose.basis.z.angle_to(piste.repere(d + 18).basis.z)
		var vitesse := lerpf(kart.stats.vitesse_max, 13.0 + cc * 0.004, smoothstep(0.08, 0.55, angle))
		cmd.gaz = minf(1, vitesse / kart.stats.vitesse_max)
		cmd.frein = 1.0 if kart.velocity.length() > vitesse + 5 else 0.0
		# Revenir au centre pour la chicane du parking, rejoindre les deux
		# rives sur les rampes et couper l'intérieur des courbes au retour.
		var x := 3.2 * (1 - smoothstep(0.2, 0.7, angle))
		x = lerpf(6.91, x, smoothstep(12, 39, absf(d + avance - stations[8])))
		if d > stations[30] and d < stations[36]:
			x = 0
		var but := kart.to_local(cible * Vector3(x * cote, 0, 0))
		cmd.direction = clampf(atan2(but.x, -but.z) * 3.3, -1, 1)
		cmd.derapage_appui = not saut and d > stations[7] + 1 and d < stations[8]
		saut = saut or cmd.derapage_appui
		cmd.derapage = saut and d < stations[8]
		if d > stations[19] + 8 and impulsion == -1:
			impulsion = i
		if impulsion >= 0 and i - impulsion < 17:
			cmd.derapage_appui = i == impulsion
			cmd.derapage = true
			cmd.direction = 0.38 if not kart.derape else -0.8
		if kart.derape:
			glisse += 1
		await physics_frame
		if i == 7199:
			echec("%s bloqué à %s, %.1f m" % [etat, kart.position, parcours])
	kart.free()


func echec(message: String) -> void:
	push_error(message)
	erreurs += 1
