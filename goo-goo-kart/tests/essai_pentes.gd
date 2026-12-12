extends SceneTree
## Mesures reproductibles des rampes avec le vrai kart et Jolt, à 60 Hz.
## Sans argument : régression ; -- mesure : balayage 0..65° ; -- limite : 30 s.
## -- audit [chemin.csv] : normales de toutes les collisions statiques exposées.
const Catalogue := preload("res://arenes/catalogue.gd")
const KartScene := preload("res://karts/kart.tscn")
var erreurs := 0

class Pedale extends KartInput:
	func lire(_delta: float) -> void:
		gaz = 1.0

func _initialize() -> void:
	executer.call_deferred()

func executer() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("audit"):
		await auditer()
	elif args.has("mesure") or args.has("limite"):
		await mesurer()
	else:
		await mesurer(true)
		await parcourir()
	quit(int(erreurs > 0))

func verifier(ok: bool, message: String) -> void:
	if not ok:
		erreurs += 1
		printerr(message)

func kart_neuf() -> Kart:
	var kart := KartScene.instantiate() as Kart
	kart.commandes = Pedale.new()
	kart.add_child(kart.commandes)
	root.add_child(kart)
	return kart

func mesurer(regression := false) -> void:
	for angle in range(0, 66):
		if regression and angle not in [0,33,40,50,54,56,65]:
			continue
		if OS.get_cmdline_user_args().has("limite") and angle not in [53,54,55,56]:
			continue
		var rad := deg_to_rad(float(angle))
		var longueur := 12.0
		var fin := Vector3(0, longueur * sin(rad), -longueur * cos(rad))
		var terrain := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var forme := ConcavePolygonShape3D.new()
		var faces := PackedVector3Array()
		for bande in [[Vector3(0,0,20), Vector3.ZERO], [Vector3.ZERO, fin], [fin, fin + Vector3.FORWARD*10]]:
			var a: Vector3 = bande[0] + Vector3.LEFT*5
			var b: Vector3 = bande[0] + Vector3.RIGHT*5
			var c: Vector3 = bande[1] + Vector3.RIGHT*5
			var d: Vector3 = bande[1] + Vector3.LEFT*5
			faces.append_array(PackedVector3Array([a,c,b,a,d,c]))
		forme.set_faces(faces)
		collision.shape = forme
		terrain.add_child(collision)
		root.add_child(terrain)
		await physics_frame
		var resultats := []
		for vitesse in [0.0, 14.0, -1.0]:
			var kart := kart_neuf()
			kart.position = Vector3(0,.06,2)
			kart.velocity = Vector3.FORWARD*vitesse
			if vitesse < 0:
				# Repartir réellement à l'arrêt au milieu de la pente, après réception.
				kart.position = fin*.35 + Vector3.UP*1.25
				kart.velocity = Vector3.ZERO
				kart.bloque = true
				for i in 90:
					await physics_frame
				kart.velocity = Vector3.ZERO
				kart.bloque = false
			var atteint := false
			for i in (1800 if OS.get_cmdline_user_args().has("limite") else 300):
				await physics_frame
				if kart.position.z < fin.z - .5 and kart.position.y > fin.y - .1:
					atteint = true
					break
			resultats.append("%s (y=%.2f z=%.2f v=%.2f)" % [atteint,kart.position.y,kart.position.z,kart.vitesse_avant])
			if regression:
				verifier(atteint == (angle <= 54), "Montée à %d° depuis %.1f m/s : résultat inattendu" % [angle,vitesse])
			kart.free()
		print("MESURE %d° : arrêté %s ; lancé %s ; reprise en pente %s" % [angle,resultats[0],resultats[1],resultats[2]])
		terrain.free()

func auditer() -> void:
	var args := OS.get_cmdline_user_args()
	var indice := args.find("audit")
	var chemin := args[indice+1] if indice+1 < args.size() else "user://pentes-faces.csv"
	var fichier := FileAccess.open(chemin, FileAccess.WRITE)
	if fichier == null:
		verifier(false, "Impossible d'écrire l'audit : " + chemin)
		return
	fichier.store_csv_line(PackedStringArray(["arene","collision","x","y","z","angle","aire"]))
	for id: String in Catalogue.ARENES:
		var arene := (load(Catalogue.scene(id)) as PackedScene).instantiate() as Node3D
		root.add_child(arene)
		await physics_frame
		await physics_frame
		var nombre := 0
		var maximum := 0.0
		for collision: CollisionShape3D in arene.find_children("*", "CollisionShape3D", true, false):
			if collision.disabled or not collision.get_parent() is StaticBody3D or not collision.get_parent().collision_layer & 1:
				continue
			var faces := collision.shape.get_debug_mesh().get_faces()
			for i in range(0,faces.size(),3):
				var a := collision.global_transform*faces[i]
				var b := collision.global_transform*faces[i+1]
				var c := collision.global_transform*faces[i+2]
				var croix := (b-a).cross(c-a)
				if croix.length() < .0001:
					continue
				var n := croix.normalized()
				var angle := rad_to_deg(acos(clampf(absf(n.y),0,1)))
				if angle < .1 or angle > 89.9:
					continue
				var p := (a+b+c)/3
				var rayon := PhysicsRayQueryParameters3D.create(p+Vector3.UP*.1,p+Vector3.DOWN*.1,1)
				var touche := root.world_3d.direct_space_state.intersect_ray(rayon)
				if touche.is_empty() or touche.normal.y <= .001 or touche.position.distance_to(p) > .02:
					continue
				nombre += 1
				maximum = maxf(maximum,angle)
				fichier.store_csv_line(PackedStringArray([id,str(arene.get_path_to(collision)),str(p.x),str(p.y),str(p.z),str(angle),str(croix.length()/2)]))
		print("AUDIT %s : %d faces inclinées exposées, max %.2f°" % [id,nombre,maximum])
		arene.free()
	fichier.close()

func parcourir() -> void:
	seed(511)
	for id: String in Catalogue.ARENES:
		var partie = load("res://partie/partie.tscn").instantiate()
		partie.serveur = true
		partie.choisir_arene_initiale(id)
		root.add_child(partie)
		await physics_frame
		await physics_frame
		partie.set_physics_process(false)
		for enfant in partie.get_children():
			if enfant.name != "Karts":
				enfant.set_physics_process(false)
		partie.phase = "en_cours"
		partie.fin_ms = Time.get_ticks_msec()+180000
		partie.get_node("Venerarbre").arbre_visible = false
		partie._inscrire_kart(-101, "Grimpeur", 0)
		var bot := partie.get_node("Karts/-101") as Kart
		bot.set_physics_process(false)
		var cubes: Array = partie.get_node("Cubes").cubes.values()
		for cube: Node3D in cubes:
			cube.visible = false
		var cible := cubes[0] as Node3D
		cible.visible = true
		var kart := kart_neuf()
		kart.set_physics_process(false)
		var trajets: Array = []
		match id:
			"essai": trajets = [[Vector3(6,0,0),Vector3(24,2.4,0)]]
			"docks": trajets = [[Vector3(-38,0,0),Vector3(-38,2,-20)]]
			"mine":
				for x in [-31.578947,31.578947]:
					trajets.append([Vector3(x,0,-4),Vector3(x,4,-28)])
			"palais":
				for x in [-9,-8,-7,-6,-5,-3,0,3,5,6,7,8,9]:
					trajets.append([Vector3(x,0,-17),Vector3(x,3,-32)])
				for trajet: PackedVector3Array in partie.get_node("Arene").get_meta("audit_rampes"):
					trajets.append([trajet[0],trajet[1]])
			"toits":
				for s in [-1,1]:
					trajets.append([Vector3(s*20,0,6),Vector3(s*28,4,-17)])
					trajets.append([Vector3(s*14,4,-21.6 if s < 0 else -31.4),Vector3(s*-1,7.08,-21.6 if s < 0 else -31.4)])
			"lac": pass # Aucun tremplin instancié dans la scène actuelle, les blocs sont des obstacles.
		for trajet: Array in trajets:
			var depart: Vector3 = trajet[0]+Vector3.UP*.06
			var arrivee: Vector3 = trajet[1]
			var direction := (arrivee-depart)*Vector3(1,0,1)
			for pilote: Kart in [kart,bot]:
				# Les bots du jeu contournent volontairement les sauts entre toits.
				if pilote == bot and id == "toits" and arrivee.y > 4.5:
					continue
				# Le pilote du passage précédent ne doit pas encombrer l'arrivée.
				kart.collision_layer = 0
				bot.collision_layer = 0
				pilote.collision_layer = 2
				cible.position = arrivee+Vector3.UP
				pilote.reapparaitre(Transform3D(Basis.looking_at(direction),depart))
				if pilote == bot:
					bot.commandes.decision = 0
					bot.commandes.observation = 0
					bot.commandes.point_temoin = depart
					bot.commandes.tentatives = 0
					bot.commandes.etat = 0
				var replacements := [0]
				var observer := func(): replacements[0] += 1
				pilote.replace.connect(observer)
				pilote.set_physics_process(true)
				var atteint := false
				for i in 360:
					await physics_frame
					var ecart := (pilote.position-arrivee)*Vector3(1,0,1)
					if ecart.length() < 2.5 and pilote.position.y >= arrivee.y-.2 and pilote.au_sol:
						atteint = true
						break
				pilote.set_physics_process(false)
				pilote.replace.disconnect(observer)
				verifier(atteint and replacements[0] == 0,"%s %s bloqué : départ %s, arrivée %s, position %s" % [id,"bot" if pilote == bot else "kart",depart,arrivee,pilote.position])
				print("TRAJET %s %s : %s -> %s : %s" % [id,"bot" if pilote == bot else "kart",depart,arrivee,atteint])
		kart.free()
		partie.free()
	print("Pentes : %d erreur(s)" % erreurs)
