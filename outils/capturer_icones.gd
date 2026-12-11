## Vérification ciblée et captures des deux grilles, avec un moteur graphique.
## godot --path goo-goo-kart -s ../outils/capturer_icones.gd -- DOSSIER
extends SceneTree

var dossier: String

func _initialize() -> void:
	dossier = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dossier)
	_verifier.call_deferred()

func capture(nom: String) -> void:
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dossier.path_join(nom + ".png")) == OK)

func _verifier() -> void:
	var interface := load("res://ui/grille_depart.gd").new() as Control
	root.add_child(interface)
	interface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	interface.size = root.size
	interface._adapter()
	await interface.vitrine.prete
	await create_timer(0.8).timeout
	interface.choix_regles()
	await capture("objets-hud")
	interface.pilote = 1
	interface.choix_pilote()
	await capture("pilotes-roulette")
	await capture("pilotes-roulette-suite")
	var roulette := preload("res://ui/portrait_aleatoire.gd").texture()
	assert(roulette.frames == 16)
	for i in 16:
		assert(roulette.get_frame_texture(i).get_size() == Vector2(56, 40))
	print("ICONES_OK : grilles affichées, 8 têtes et 8 transitions chargées")
	quit()
