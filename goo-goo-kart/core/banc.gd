## Repères du banc de chargement (outils/banc_chargement_web.cjs).
## Inactifs sans l'argument « -- --banc » : aucun coût en jeu normal.
extends RefCounted

static var _actif := -1


static func actif() -> bool:
	if _actif < 0:
		_actif = int("--banc" in OS.get_cmdline_user_args())
	return _actif == 1


static func marquer(nom: String) -> void:
	if actif():
		print("BANC ", nom)
