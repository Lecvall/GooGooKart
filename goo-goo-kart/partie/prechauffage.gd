## GL Compatibility compile au premier dessin dans le champ de la caméra.
## Ce monde jetable n'ajoute ni collision ni lumière dans la vraie partie.
extends SubViewport

const PILOTES := preload("res://karts/pilotes.gd")


func dessiner(carte: Node3D, formes: RefCounted, progression: Signal) -> Array[Texture2D]:
	size = Vector2i(128, 96)
	world_3d = World3D.new()
	world_3d.environment = carte.get_world_3d().environment
	render_target_update_mode = UPDATE_ALWAYS
	var camera := Camera3D.new()
	camera.position.z = 21
	add_child(camera)
	# Les ombres sont déjà réglées par Qualite, y compris sur une piste reçue par RPC.
	for soleil: DirectionalLight3D in carte.find_children("*", "DirectionalLight3D", true, false):
		if soleil.is_visible_in_tree():
			add_child(soleil.duplicate(0))
	progression.emit("Préparation du décor…", 40)
	await RenderingServer.frame_post_draw
	_materiaux(carte)
	# Les livrées transparentes des fantômes ont leurs propres variantes sous les lampes.
	var avec_lampes := not carte.find_children("*", "OmniLight3D", true, false).is_empty()
	if avec_lampes and OS.has_feature("web"):
		for kart: Kart in get_parent().get_node("Karts").get_children():
			if kart.fantome:
				_materiaux(kart.get_node("KartRig"))
	await RenderingServer.frame_post_draw
	progression.emit("Préparation des pilotes…", 55)
	_pilotes()
	await RenderingServer.frame_post_draw
	progression.emit("Préparation des effets…", 70)
	var drone: Node3D = await formes.prechauffer(self)
	var flux := preload("res://effets/aspiration.gd").new()
	add_child(flux)
	flux.dessiner(Vector3.LEFT * 3, Vector3.RIGHT * 3, Vector3.UP)
	var traits_vitesse := preload("res://core/traits_vitesse.gd").new()
	add_child(traits_vitesse)
	traits_vitesse.actualiser(1.0, 0.0, false)
	await RenderingServer.frame_post_draw
	var grille := preload("res://ui/hud/grille.gd").new()
	add_child(grille)
	var textures := grille.prechauffer()
	if OS.has_feature("web"):
		var podium := preload("res://ui/refonte/en_jeu/podium.gd").new()
		podium.size = Vector2(64, 64)
		add_child(podium)
		podium.afficher(PILOTES.skin(0))
	add_child(preload("res://partie/cube_bonus.tscn").instantiate())
	var eclat := preload("res://effets/cube_eclat.tscn").instantiate() as CPUParticles3D
	add_child(eclat)
	eclat.restart()
	await RenderingServer.frame_post_draw
	var visee := preload("res://effets/visee_caca.gd").new()
	add_child(visee)
	visee.actualiser(Vector3.ZERO, [Vector3.RIGHT * 3], 1.2)
	var balise := preload("res://effets/apparition_venerarbre.gd").new()
	add_child(balise)
	balise.afficher(true)
	# Le flash initial peut s'éteindre pendant les lots suivants.
	formes.flash_salve(drone)
	# Les particules CPU et GPU doivent avoir soumis leurs premiers maillages.
	for image in 3:
		await RenderingServer.frame_post_draw
	# Une lampe de couloir qui entre dans le champ active une autre variante
	# même pour les objets transparents et les MultiMesh du décor.
	if avec_lampes:
		progression.emit("Préparation des éclairages…", 80)
		var lampe := OmniLight3D.new()
		lampe.omni_range = 40
		add_child(lampe)
		formes.flash_salve(drone)
		for image in 2:
			await RenderingServer.frame_post_draw
	if not carte.find_children("*", "SpotLight3D", true, false).is_empty():
		var spot := SpotLight3D.new()
		spot.position.z = 16
		spot.spot_range = 40
		add_child(spot)
		formes.flash_salve(drone)
		for image in 2:
			await RenderingServer.frame_post_draw
	if "--mesure-effets" in OS.get_cmdline_user_args():
		print("Effets préchauffés")
	return textures


func _pilotes() -> void:
	var dore := preload("res://karts/kart.tscn").instantiate() as Kart
	dore.get_node("KartRig").dore = true
	dore.position.y = 3
	add_child(dore)
	dore.set_physics_process(false)
	# Les pilotes partagent le ciel et les lumières de la carte avec le kart doré.
	for i in PILOTES.FICHES.size():
		var kart := preload("res://karts/kart.tscn").instantiate() as Kart
		kart.skin = PILOTES.skin(i)
		kart.position.x = (i - (PILOTES.FICHES.size() - 1) * .5) * 2.5
		var pieton := preload("res://effets/pilote_a_pied.gd").new()
		pieton.configurer(i)
		pieton.position = kart.position + Vector3.DOWN * 3
		add_child(pieton)
		add_child(kart)
		kart.set_physics_process(false)
		if i == 0:
			kart.au_sol = true
			kart.derape = true
			kart.turbo_restant = 1.0
			kart.atterrissage.emit(5.0)
			kart.derapage_palier.emit(1)


## La portée de visibilité des lots de décor empêche une vue aérienne de
## couvrir la carte. Dessiner chaque matériau actif sur un petit support,
## en distinguant les surfaces ordinaires de celles rendues par instanciation.
func _materiaux(carte: Node3D) -> void:
	var simples := {}
	var lots := {}
	for objet: GeometryInstance3D in carte.find_children("*", "GeometryInstance3D", true, false):
		if objet is MeshInstance3D and objet.mesh:
			for i in objet.mesh.get_surface_count():
				simples[objet.get_active_material(i)] = true
		elif objet is MultiMeshInstance3D and objet.multimesh and objet.multimesh.mesh:
			var mesh: Mesh = objet.multimesh.mesh
			for i in mesh.get_surface_count():
				lots[objet.material_override if objet.material_override else mesh.surface_get_material(i)] = true
		elif objet is Label3D:
			var texte := objet.duplicate(0) as Label3D
			texte.transform = Transform3D.IDENTITY
			texte.visibility_range_begin = 0
			texte.visibility_range_end = 0
			add_child(texte)
		if objet.material_overlay:
			simples[objet.material_overlay] = true
	var cube := BoxMesh.new()
	for mat in simples:
		var forme := MeshInstance3D.new()
		forme.mesh = cube
		forme.material_override = mat
		add_child(forme)
	var lot := MultiMesh.new()
	lot.transform_format = MultiMesh.TRANSFORM_3D
	lot.mesh = cube
	lot.instance_count = 1
	lot.set_instance_transform(0, Transform3D.IDENTITY)
	for mat in lots:
		var forme := MultiMeshInstance3D.new()
		forme.multimesh = lot
		forme.material_override = mat
		add_child(forme)
