extends SceneTree
## Les .res sont déjà au format binaire de Godot. Ne pas les réenregistrer.

const TRAJECTOIRE := preload("res://bots/trajectoire.gd")

func _initialize() -> void:
	var sortie := OS.get_cmdline_user_args()[0]
	for circuit: String in TRAJECTOIRE.CIRCUITS:
		var pack := PCKPacker.new()
		if pack.pck_start(sortie.path_join("trajectoires-" + circuit + ".pck")) != OK:
			_echec(circuit)
			return
		for cc in TRAJECTOIRE.cylindrees(circuit):
			for medaille: String in TRAJECTOIRE.MEDAILLES:
				var chemin := TRAJECTOIRE.chemin(circuit, cc, medaille)
				if pack.add_file(chemin, chemin) != OK:
					_echec(chemin)
					return
		if pack.flush() != OK:
			_echec(circuit)
			return
	quit()

func _echec(cible: String) -> void:
	printerr("Impossible d’empaqueter les trajectoires : " + cible)
	quit(1)
