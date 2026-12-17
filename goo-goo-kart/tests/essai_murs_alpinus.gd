extends SceneTree
## Parcours Jolt à 60 Hz. Chaque départ suit la tangente locale du mur.
## godot --headless --audio-driver Dummy --fixed-fps 60 --path goo-goo-kart -s tests/essai_murs_alpinus.gd
const Mur := preload("res://modes/course/alpinus/pieces/mur.gd")
var kart: Kart
var espace: PhysicsDirectSpaceState3D
var arrets := 0
var anomalies := 0
var essais := 0
var contacts := 0
var murs := 0

func _initialize() -> void:
	essayer.call_deferred()

func essayer() -> void:
	var piste := preload("res://modes/course/alpinus/alpinus.tscn").instantiate()
	root.add_child(piste)
	var club := piste.get_node("Bifurcation")
	club.set_physics_process(false)
	club.temps = 0
	club._animer()
	kart = preload("res://karts/kart.tscn").instantiate()
	kart.stats = preload("res://modes/course/cylindree.gd").reglages(1000)
	kart.commandes = KartInput.new()
	kart.add_child(kart.commandes)
	root.add_child(kart)
	kart.set_physics_process(false)
	kart.commandes.gaz = 1.0
	await physics_frame
	await physics_frame
	espace = kart.get_world_3d().direct_space_state
	for mur in club.get_node("Pièces").find_children("*", "MeshInstance3D", true, false):
		if not mur is Mur:
			continue
		murs += 1
		var faces: PackedVector3Array = mur.global_transform * mur.faces_collision()
		for i in range(0, faces.size(), 18):
			var a := faces[i] + Vector3.UP*1.2
			var b := faces[i+4] + Vector3.UP*1.2
			var dedans := (faces[i] - faces[i+8]).slide(Vector3.UP).normalized()
			if (b-a).cross(dedans).y * (1 if mur.rose else -1) < 0:
				parcourir(b,a,dedans)
			else:
				parcourir(a,b,dedans)
	for tablier in club.tabliers:
		for cote in [-1,1]:
			var a: Vector3 = tablier.global_transform * Vector3(cote*11,0,0)
			parcourir(a,a + Vector3.BACK*tablier.get_child(1).position.z*2, Vector3.LEFT*cote)
	print("%d murs et les 6 côtés du pont, %d passages, %d contacts, %d arrêts, %d rayons anormaux" %
		[murs, essais, contacts, arrets, anomalies])
	quit(int(arrets + anomalies > 0 or murs == 0 or contacts == 0))

func parcourir(a: Vector3, b: Vector3, dedans: Vector3) -> void:
	var n := ceili(a.distance_to(b))
	var tangente := (b-a).slide(Vector3.UP).normalized()
	for j in n:
		var p := a.lerp(b, float(j)/n) + dedans*.49
		var sol := espace.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP, p-Vector3.UP, 1))
		if sol.is_empty() or sol.normal.y < .57 or absf(sol.position.y-p.y) > .45:
			anomalies += 1
			print("Rayon anormal en ", p, " ", sol)
			continue
		for vitesse in [15.0,32.0,49.0]:
			for angle in [3.0,8.0]:
				var direction := (tangente-dedans*tan(deg_to_rad(angle))).normalized()
				kart.transform = Transform3D(Basis.looking_at(direction),sol.position+Vector3.UP*.025)
				kart.au_sol = true
				kart.normale_sol = sol.normal
				kart.velocity = direction.slide(sol.normal).normalized()*vitesse
				essais += 1
				var touche := false
				for pas in ceili(1.6*60/vitesse):
					var avant := kart.velocity.length()
					kart._physics_process(1.0/60)
					touche = touche or kart.is_on_wall()
					if kart.velocity.dot(tangente) < vitesse*.25:
						print("Arrêt en ",kart.position," à ",vitesse," m/s, ",angle,"°, ",avant," puis ",kart.velocity.length()," m/s")
						arrets += 1
						break
				contacts += int(touche)
