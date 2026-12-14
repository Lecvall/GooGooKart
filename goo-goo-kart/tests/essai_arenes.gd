extends SceneTree
## godot --headless --path goo-goo-kart --fixed-fps 60 -s res://tests/essai_arenes.gd
## Ajouter « -- docks » pour limiter le contrôle à une arène ou « -- braquage »
## pour mesurer le kart standard sur une dalle sèche, sans obstacle.
const Catalogue := preload("res://arenes/catalogue.gd")
const KartScene := preload("res://karts/kart.tscn")
const DECOR := 1
const VITESSE_IMPACT := 28.0
const STANDARD := preload("res://karts/stats/standard.tres")
const PAS_GRILLE := 1

class CommandesAudit extends KartInput:
	func lire(_delta: float) -> void:
		pass

var erreurs := 0
var espace: PhysicsDirectSpaceState3D
var arene: Node3D
var id_arene: String
var altitudes := Vector2(-0.2, 12.0)

func _initialize() -> void:
	executer.call_deferred()

func executer() -> void:
	var filtre := OS.get_cmdline_user_args()
	if filtre == PackedStringArray(["braquage"]):
		await mesurer_braquage()
		quit()
		return
	if not filtre.is_empty() and not Catalogue.disponible(filtre[0]):
		printerr("Arène absente du catalogue : ", filtre[0])
		quit(1)
		return
	for id: String in Catalogue.ARENES:
		if Catalogue.disponible(id) and (filtre.is_empty() or filtre[0] == id):
			id_arene = id
			arene = (load(Catalogue.scene(id)) as PackedScene).instantiate()
			root.add_child(arene)
			await physics_frame
			await physics_frame
			espace = root.world_3d.direct_space_state
			altitudes = arene.get_meta("audit_altitudes", Vector2(-0.2, 12.0))
			await auditer()
			arene.free()
	print("Audit des arènes : %d erreur(s)" % erreurs)
	quit(int(erreurs > 0))

func signaler(message: String) -> void:
	erreurs += 1
	printerr("%s — %s" % [id_arene, message])

func rayon(depart: Vector3, arrivee: Vector3) -> Dictionary:
	return espace.intersect_ray(PhysicsRayQueryParameters3D.create(depart, arrivee, DECOR))

func sol(x: float, z: float, haut := 12.0, bas := -0.2) -> Dictionary:
	return rayon(Vector3(x, haut, z), Vector3(x, bas, z))

func auditer() -> void:
	var contour: PackedVector2Array = arene.get_meta("audit_contour", PackedVector2Array())
	if contour.size() < 3:
		signaler("Définir audit_contour sur la racine (polygone du sol jouable).")
		return
	var avant := erreurs
	var bornes := Rect2(contour[0], Vector2.ZERO)
	for point in contour:
		bornes = bornes.expand(point)
	var trous := PackedVector2Array()
	var echantillons := 0
	for x in range(ceili(bornes.position.x), ceili(bornes.end.x), PAS_GRILLE):
		for z in range(ceili(bornes.position.y), ceili(bornes.end.y), PAS_GRILLE):
			var point := Vector2(x + 0.5, z + 0.5)
			if not Geometry2D.is_point_in_polygon(point, contour):
				continue
			echantillons += 1
			if sol(point.x, point.y, altitudes.y, altitudes.x).is_empty():
				trous.append(point)
	if not trous.is_empty():
		signaler("%s lacunes sur %s rayons, première à %s" % [trous.size(), echantillons, trous[0]])

	var kart := KartScene.instantiate() as Kart
	var capsule := kart.get_node("Collision") as CollisionShape3D
	var requete := PhysicsShapeQueryParameters3D.new()
	requete.shape = capsule.shape
	requete.collision_mask = DECOR
	var effectifs := {"points_reapparition": Vector2i(8, 8), "points_cubes": Vector2i(6, 6),
		"emplacements_venerarbre": Vector2i(3, 4)}
	for groupe in effectifs:
		var reperes := get_nodes_in_group(groupe)
		var effectif: Vector2i = effectifs[groupe]
		if reperes.size() < effectif.x or reperes.size() > effectif.y:
			signaler("Nombre de repères incorrect pour " + groupe)
		for point: Marker3D in reperes:
			var p := point.global_position
			var sous := sol(p.x, p.z, p.y + 0.01, p.y - 0.9)
			requete.transform = point.global_transform * capsule.transform
			if sous.is_empty() or not espace.intersect_shape(requete, 1).is_empty():
				signaler("Repère obstrué ou sans sol : " + str(arene.get_path_to(point)))

	auditer_bords(contour)
	auditer_circulation(contour)
	auditer_maillages(contour)
	kart.commandes = CommandesAudit.new()
	kart.add_child(kart.commandes)
	kart.commandes.gaz = 1.0
	root.add_child(kart)
	kart.set_physics_process(false)
	var camera := KartCamera.new()
	kart.add_child(camera)
	camera.suivre(kart)
	camera.set_process(false)
	var solides := 0
	for collision: CollisionShape3D in arene.find_children("*", "CollisionShape3D", true, false):
		if collision.disabled or not collision.get_parent() is PhysicsBody3D:
			continue
		if collision.shape == null:
			signaler("Forme manquante : " + str(arene.get_path_to(collision)))
			continue
		if not collision.get_parent().collision_layer & DECOR:
			continue
		var taille := collision.shape.get_debug_mesh().get_aabb().size
		if collision.shape is BoxShape3D and minf(taille.x, taille.z) < 0.5 and taille.y > 0.3:
			signaler("Obstacle de moins de 0,50 m : " + str(arene.get_path_to(collision)))
		if await percuter(collision, kart, camera, contour):
			solides += 1
	for trajet: PackedVector3Array in arene.get_meta("audit_rampes", []):
		await parcourir_rampe(kart, trajet)
	for trajet: PackedVector3Array in arene.get_meta("audit_chutes", []):
		await verifier_chute(kart, trajet)
	kart.free()
	print("%s : %.1f × %.1f m, %d rayons verticaux, %d volumes percutés, %d erreur(s)"
		% [id_arene, bornes.size.x, bornes.size.y, echantillons, solides, erreurs - avant])

func auditer_bords(contour: PackedVector2Array) -> void:
	var ouvertures: Dictionary = arene.get_meta("audit_bords_ouverts", {})
	for i in contour.size():
		var a := contour[i]
		var b := contour[(i + 1) % contour.size()]
		var interieur := (b - a).orthogonal().normalized()
		if not Geometry2D.is_point_in_polygon((a + b) * 0.5 + interieur, contour):
			interieur = -interieur
		var nombre := ceili(a.distance_to(b) / 2.0)
		for j in nombre:
			var t := (j + 0.5) / nombre
			var ouvert := false
			for intervalle: Vector2 in ouvertures.get(i, []):
				ouvert = ouvert or (t >= intervalle.x and t <= intervalle.y)
			if ouvert:
				continue
			var point := a.lerp(b, t)
			var dedans := point + interieur * 1.7
			var dehors := point - interieur
			var plancher := sol(dedans.x, dedans.y, altitudes.x + 0.55, altitudes.x)
			if plancher.is_empty():
				plancher = sol(dedans.x, dedans.y, altitudes.y, altitudes.x)
			if plancher.is_empty():
				continue
			var y: float = plancher.position.y + 0.58
			if rayon(Vector3(dedans.x, y, dedans.y), Vector3(dehors.x, y, dehors.y)).is_empty():
				signaler("Bord sans protection à %s" % point)

func auditer_circulation(contour: PackedVector2Array) -> void:
	var zones: Dictionary = arene.get_meta("audit_circulation", {})
	if zones.is_empty():
		return
	var ligne: PackedVector2Array = zones["traversee"]
	var couloir: Rect2 = zones["couloir"]
	var cercle: Vector3 = zones["rotation"] # (x, z, rayon)
	var points := PackedVector2Array()
	var longueur := ligne[0].distance_to(ligne[1])
	for i in range(ceili(longueur) + 1):
		points.append(ligne[0].lerp(ligne[1], minf(i / longueur, 1.0)))
	for x in range(ceili(couloir.position.x), floori(couloir.end.x) + 1):
		for z in range(ceili(couloir.position.y), floori(couloir.end.y) + 1):
			points.append(Vector2(x, z))
	for x in range(-floori(cercle.z), floori(cercle.z) + 1):
		for z in range(-floori(cercle.z), floori(cercle.z) + 1):
			if Vector2(x, z).length_squared() <= cercle.z * cercle.z:
				points.append(Vector2(cercle.x + x, cercle.y + z))
	var sphere := SphereShape3D.new()
	sphere.radius = 0.29
	var requete := PhysicsShapeQueryParameters3D.new()
	requete.shape = sphere
	requete.collision_mask = DECOR
	for point in points:
		var plancher := sol(point.x, point.y, 0.14, altitudes.x)
		requete.transform.origin = Vector3(point.x, 0.55, point.y)
		if (not Geometry2D.is_point_in_polygon(point, contour) or plancher.is_empty()
				or not espace.intersect_shape(requete, 1).is_empty()):
			signaler("Couloir, traversée ou aire de rotation encombrés à %s" % point)
			return
	print("%s : ligne libre de %.1f m (%.2f s), couloir de %.1f m, cercle libre de %.1f m de diamètre"
		% [id_arene, longueur, longueur / STANDARD.vitesse_max, minf(couloir.size.x, couloir.size.y), 2 * cercle.z])

func auditer_maillages(contour: PackedVector2Array) -> void:
	var lots: Dictionary = arene.get_meta("audit_lots", {})
	for chemin: String in lots:
		var noeud := arene.get_node_or_null(chemin)
		if noeud == null:
			signaler("Maillage fusionné introuvable : " + chemin)
			continue
		var donnees: Dictionary = lots[chemin]
		var sondes: PackedVector3Array = donnees.get("sondes", PackedVector3Array())
		if sondes.is_empty() or str(donnees.get("exceptions", "")).strip_edges().is_empty():
			signaler("Décrire les exceptions et sonder les solides du maillage fusionné : " + chemin)
		for p in sondes:
			if sol(p.x, p.z, p.y + 0.19, p.y - 0.19).is_empty():
				signaler("Maillage fusionné %s : solide sans collision à %s" % [chemin, p])
	# Une pièce composée déclare ses dessus dans son repère : les sondes la suivent.
	for piece: Node3D in arene.find_children("*", "Node3D", true, false):
		for p: Vector3 in piece.get_meta("audit_sondes", PackedVector3Array()):
			var g := piece.to_global(p)
			if sol(g.x, g.z, g.y + 0.19, g.y - 0.19).is_empty():
				signaler("Pièce %s : solide sans collision à %s" % [arene.get_path_to(piece), g])
	for geometrie: GeometryInstance3D in arene.find_children("*", "GeometryInstance3D", true, false):
		if not geometrie.is_visible_in_tree():
			continue
		var ancetre: Node = geometrie
		while (ancetre != arene and not ancetre.has_meta("audit_exception") and not ancetre.has_meta("audit_sondes")
				and not lots.has(str(arene.get_path_to(ancetre)))):
			ancetre = ancetre.get_parent()
		if ancetre != arene:
			if ancetre.has_meta("audit_exception") and str(ancetre.get_meta("audit_exception")).strip_edges().is_empty():
				signaler("Justification manquante : " + str(arene.get_path_to(ancetre)))
			continue
		var instances: Array[Transform3D] = [geometrie.global_transform]
		var boite := geometrie.get_aabb()
		if geometrie is MultiMeshInstance3D and geometrie.multimesh and geometrie.multimesh.mesh:
			boite = geometrie.multimesh.mesh.get_aabb()
			instances.clear()
			var poses: Array = geometrie.get_meta("audit_instances", [])
			for i in geometrie.multimesh.instance_count:
				var pose := geometrie.multimesh.get_instance_transform(i) if poses.is_empty() else poses[i] as Transform3D
				instances.append(geometrie.global_transform * pose)
		for i in instances.size():
			var volume := instances[i] * boite
			var centre := volume.get_center()
			if volume.size.y < 0.1 or not Geometry2D.is_point_in_polygon(Vector2(centre.x, centre.z), contour):
				continue
			var plancher := sol(centre.x, centre.z, volume.position.y + 0.12, altitudes.x - 0.05)
			var niveau: float = plancher.get("position", Vector3.ZERO).y
			if volume.position.y > niveau + 4.0 or volume.end.y < niveau - 0.05:
				continue
			# À plusieurs endroits de l'emprise, exige une surface physique à la
			# hauteur du modèle. La dalle sous un décor sans corps ne suffit pas.
			var avec_corps := false
			for dx in [-0.3, 0.0, 0.3]:
				for dz in [-0.3, 0.0, 0.3]:
					var touche := sol(centre.x + dx * volume.size.x, centre.z + dz * volume.size.z,
						volume.end.y + 0.18, maxf(volume.position.y, volume.get_center().y) - 0.12)
					avec_corps = avec_corps or not touche.is_empty()
			if not avec_corps:
				signaler("Maillage sans collision sur son emprise : %s [%d] à %s"
					% [arene.get_path_to(geometrie), i, centre])

func percuter(forme: CollisionShape3D, kart: Kart, camera: KartCamera, contour: PackedVector2Array) -> bool:
	var aabb := forme.shape.get_debug_mesh().get_aabb()
	var corps := forme.get_parent() as CollisionObject3D
	var capsule := kart.get_node("Collision") as CollisionShape3D
	var gabarit := PhysicsShapeQueryParameters3D.new()
	gabarit.shape = capsule.shape
	gabarit.collision_mask = DECOR
	var axes := [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]
	for axe: Vector3 in axes:
		var extents := aabb.size * 0.5
		var distance := absf(axe.dot(extents))
		var tangente := axe.cross(Vector3.UP)
		for fraction in [0.0, -0.5, 0.5]:
			var face := forme.to_global(aabb.get_center() + axe * distance
				+ tangente * fraction * absf(tangente.dot(extents)))
			var dehors := (forme.global_basis * axe).slide(Vector3.UP).normalized()
			var p := face + dehors * 2.4
			if not Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), contour):
				continue
			var terrain := sol(p.x, p.z, face.y + 0.4, altitudes.x)
			if terrain.is_empty():
				continue
			p.y = terrain.position.y + 0.06
			gabarit.transform = Transform3D(Basis.looking_at(-dehors), p) * capsule.transform
			if not espace.intersect_shape(gabarit, 1).is_empty():
				continue
			var oeil := p + Vector3.UP * 0.55
			var vers := oeil - dehors * 4.0
			var contact := rayon(oeil, vers)
			if contact.is_empty() or contact.rid != corps.get_rid() or (
					corps.shape_owner_get_owner(corps.shape_find_owner(contact.shape)) != forme):
				continue
			if absf(contact.normal.y) > 0.6:
				continue
			await verifier_impact(forme, kart, camera, p, dehors, contact, oeil, vers)
			return true
	return false

func verifier_impact(forme: CollisionShape3D, kart: Kart, camera: KartCamera, p: Vector3,
		dehors: Vector3, contact: Dictionary, oeil: Vector3, vers: Vector3) -> void:
	var nom := str(arene.get_path_to(forme))
	# La caméra de production doit s'arrêter du côté du kart.
	if (camera._eviter_decor(oeil, vers) - contact.position).dot(dehors) <= 0.0:
		signaler("Caméra à travers " + nom)
	placer(kart, p, -dehors, VITESSE_IMPACT)
	var a_heurte := false
	for i in 12:
		await physics_frame
		for j in kart.get_slide_collision_count():
			var choc := kart.get_slide_collision(j)
			a_heurte = a_heurte or (choc.get_collider_rid() == contact.rid and absf(choc.get_normal().y) < 0.6)
	if id_arene == "lac" and nom.begins_with("Blocs/"):
		# À cette vitesse le bloc doit disparaître et libérer le passage.
		var bloc := forme.get_parent().get_parent() as Node3D
		if arene.blocs_brises != 1 << bloc.get_index() or bloc.visible or forme.get_parent().collision_layer & DECOR:
			signaler("Bloc de glace resté intact après le choc : " + nom)
		kart.set_physics_process(false)
		arene.reinitialiser_decor()
		return
	var deplacement: Vector3 = kart.position - contact.position
	var contourne := a_heurte and absf(deplacement.dot(dehors.cross(Vector3.UP))) > 0.55
	if deplacement.dot(dehors) < -0.12:
		if not contourne:
			signaler("Kart passé à travers %s depuis %s, à %s, sortie vers %s"
				% [nom, p, contact.position, kart.position])
	else:
		# Un contact frontal peut arrêter le kart. Il doit pouvoir reculer
		# hors du volume, sans téléportation ni correction de pénétration.
		var apres := kart.position
		kart.commandes.gaz = 0.0
		kart.velocity = dehors * 8.0
		for i in 12:
			await physics_frame
		kart.commandes.gaz = 1.0
		if (kart.position - apres).dot(dehors) < 0.12:
			signaler("Kart coincé devant " + nom)
	kart.set_physics_process(false)

func placer(kart: Kart, depart: Vector3, cap: Vector3, vitesse: float) -> void:
	var pose := Transform3D(Basis.looking_at(cap), depart)
	kart.reapparaitre(pose)
	kart.velocity = cap * vitesse
	kart.set_physics_process(true)

func parcourir_rampe(kart: Kart, trajet: PackedVector3Array) -> void:
	var depart := trajet[0]
	var arrivee := trajet[1]
	var cap := (arrivee - depart).slide(Vector3.UP).normalized()
	placer(kart, depart + Vector3.UP * 0.04, cap, 10.0)
	var altitude := kart.position.y
	for i in 150:
		await physics_frame
		altitude = maxf(altitude, kart.position.y)
		if (kart.position - arrivee).dot(cap) >= 0.0:
			break
	kart.set_physics_process(false)
	if (kart.position - arrivee).dot(cap) < 0.0 or altitude < arrivee.y - 0.12:
		signaler("Rampe interrompue entre %s et %s (arrêt à %s)" % [depart, arrivee, kart.position])

func verifier_chute(kart: Kart, trajet: PackedVector3Array) -> void:
	var depart := trajet[0]
	var cap := (trajet[1] - depart).slide(Vector3.UP).normalized()
	var retours := [0]
	var compter := func(): retours[0] += 1
	kart.replace.connect(compter)
	placer(kart, depart + Vector3.UP * 0.04, cap, STANDARD.vitesse_max)
	for i in 180:
		await physics_frame
		if retours[0] > 1:
			break
	kart.set_physics_process(false)
	kart.replace.disconnect(compter)
	if retours[0] < 2:
		signaler("Chute sans replacement depuis %s (arrêt à %s)" % [depart, kart.position])


func mesurer_braquage() -> void:
	var dalle := StaticBody3D.new()
	var forme := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = Vector3(100, 1, 100)
	forme.shape = boite
	forme.position.y = -0.5
	dalle.add_child(forme)
	root.add_child(dalle)
	for ratio: float in [0.5, 1.0]:
		var kart := KartScene.instantiate() as Kart
		kart.commandes = CommandesAudit.new()
		kart.add_child(kart.commandes)
		kart.commandes.gaz = ratio
		kart.commandes.direction = 1.0
		root.add_child(kart)
		placer(kart, Vector3(-12, 0.05, 0), Vector3.FORWARD, kart.stats.vitesse_max * ratio)
		var frequence := Engine.physics_ticks_per_second
		for i in 2 * frequence:
			await physics_frame
		var distance := 0.0
		var angle := 0.0
		for i in 4 * frequence:
			var p := kart.position
			var cap := kart.rotation.y
			await physics_frame
			distance += p.distance_to(kart.position)
			angle += absf(angle_difference(cap, kart.rotation.y))
		print("Gaz %.0f %% : %.2f m/s ; %.2f°/s ; rayon %.2f m"
			% [100 * ratio, distance / 4.0, rad_to_deg(angle / 4.0), distance / angle])
		kart.free()
	dalle.free()
