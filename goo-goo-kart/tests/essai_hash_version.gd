extends SceneTree

const AUTH = preload("res://reseau/authentification.gd")

func _initialize() -> void:
	var sortie: Array = []
	var script := ProjectSettings.globalize_path("res://../outils/generer_version.py")
	var code := "import sys; sys.path.insert(0, sys.argv[1]); from generer_version import calculer; print(calculer())"
	var resultat := OS.execute("python3", ["-c", code, script.get_base_dir()], sortie)
	assert(resultat == 0, str(sortie))
	var attendu := str(sortie[0]).strip_edges()
	assert(AUTH.calculer_build() == attendu, "Les empreintes Python et GDScript diffèrent")
	assert(AUTH.identifiant() == attendu, "L’éditeur doit ignorer version.json")
	assert(AUTH.message_version("123456789", "abcdefghi", true) == AUTH.NOUVELLE_VERSION)
	assert(AUTH.message_version("123456789", "abcdefghi", false) == "Version différente du serveur (toi : 12345678, serveur : abcdefgh). Mets à jour le jeu.")
	print("OK : hash Python = GDScript, build éditeur et messages web/natif")
	quit()
