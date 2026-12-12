## Contrôle ciblé des spots : sol, espace libre et approche depuis la piste.
extends SceneTree

const Catalogue := preload("res://arenes/catalogue.gd")
var erreurs := 0
var espace: PhysicsDirectSpaceState3D
var capsule := CapsuleShape3D.new()

func _initialize() -> void:
	executer.call_deferred()

func verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		printerr("ÉCHEC : " + message)

func sol(position: Vector3) -> Dictionary:
	return espace.intersect_ray(PhysicsRayQueryParameters3D.create(
		position + Vector3.UP * 0.2, position - Vector3.UP * 0.9, 1))

func libre(position: Vector3) -> bool:
	var requete := PhysicsShapeQueryParameters3D.new()
	requete.shape = capsule
	requete.collision_mask = 1
	requete.transform.origin = position + Vector3.UP * 0.65
	return espace.intersect_shape(requete, 1).is_empty()

func executer() -> void:
	capsule.radius = 0.6
	capsule.height = 1.2
	for id: String in Catalogue.ARENES:
		var arene := (load(Catalogue.scene(id)) as PackedScene).instantiate()
		root.add_child(arene)
		await physics_frame
		await physics_frame
		espace = root.world_3d.direct_space_state
		var spots := get_nodes_in_group("emplacements_venerarbre")
		verifier(spots.size() >= 3 and spots.size() <= 4, id + " : trois ou quatre spots")
		for spot: Marker3D in spots:
			var p := spot.global_position
			var nom := id + "/" + str(spot.name)
			var sous := sol(p)
			verifier(not sous.is_empty(), nom + " : sol à moins de 90 cm")
			if not sous.is_empty():
				verifier(sous.normal.y >= 0.8, nom + " : sol peu incliné")
			verifier(libre(p), nom + " : volume du kart dégagé")
			var approches := 0
			for i in 12:
				var approche := p + Vector3(cos(i * TAU / 12), 0, sin(i * TAU / 12)) * 2.5
				if sol(approche).is_empty() or not libre(approche):
					continue
				var lien := PhysicsRayQueryParameters3D.create(approche + Vector3.UP * 0.65, p + Vector3.UP * 0.65, 1)
				if espace.intersect_ray(lien).is_empty():
					approches += 1
			verifier(approches >= 4, nom + " : au moins quatre directions d'approche")
			if id == "palais":
				verifier(Vector2(p.x, p.z + 6).length() > 9, nom + " : hors du disque et de la portée du marteau")
			print("%s %s : %d approches libres" % [nom, p, approches])
		arene.free()
	print("Emplacements Vénérarbre : %d erreur(s)" % erreurs)
	quit(int(erreurs > 0))
