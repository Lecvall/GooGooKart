extends SceneTree

const Pouvoirs := preload("res://partie/pouvoirs.gd")
const Cubes := preload("res://partie/cubes.gd")
const Pilotes := preload("res://karts/pilotes.gd")

class PartieEssai extends Node3D:
	var journal := false

class CombatEssai extends Node:
	var coups: Array[int] = []
	func blesser(_cible: int, _source: int, degats: int, _verbe: String) -> void:
		coups.append(degats)

class PouvoirsEssai extends Pouvoirs:
	func vulnerable(_id: int, _menace := Menace.COMBAT) -> bool:
		return true
	func kart(_id: int) -> Kart:
		return null

func _initialize() -> void:
	call_deferred("verifier")

func verifier() -> void:
	assert(Pouvoirs.NOMBRE_SBIRES == 6)
	assert(Pouvoirs.DEGATS == {"mine":35, "carbo":45, "drone":12, "sbire":22, "bras":35})
	assert(Pouvoirs.DEGATS_FRAISES == 55 and Pouvoirs.DEGATS_FAAAH == 50)
	assert(Pouvoirs.DEGATS_CACA == 120 and Pouvoirs.DEGATS_LAWIN == 12)
	assert(Pouvoirs.DUREES.bouclier == 9.0)
	assert(Pouvoirs.RAYON_FLAQUE == 3.0 and Pilotes.fiche_par_id("googoo").recharge == 24)
	assert(Pouvoirs.duree_drone(2) == 4.0 and Pouvoirs.duree_drone(8) == 12.0)
	assert(Cubes.delai_retour_ms(2) == 10000)
	assert(Cubes.delai_retour_ms(6) == 3333 and Cubes.delai_retour_ms(8) == 3000)
	var partie := PartieEssai.new()
	root.add_child(partie)
	var combat := CombatEssai.new()
	combat.name = "Combat"
	partie.add_child(combat)
	var karts := Node3D.new()
	karts.name = "Karts"
	partie.add_child(karts)
	var pouvoirs := PouvoirsEssai.new()
	partie.add_child(pouvoirs)
	pouvoirs.set_physics_process(false)
	pouvoirs.ajouter("brulure", 1, 2, Vector3.ZERO)
	# Une nouvelle touche ne doit pas remettre à zéro le calendrier.
	var numero: int = pouvoirs.numero
	pouvoirs.ajouter("brulure", 1, 2, Vector3.ZERO)
	assert(pouvoirs.numero == numero)
	# Exerce le vrai chemin de simulation, dont le dernier tick à expiration.
	for i in 301:
		pouvoirs._physics_process(1.0 / 60.0)
	assert(combat.coups == [10, 10, 10], str(combat.coups))
	assert(pouvoirs.effets.is_empty())
	# Un pas lent rattrape aussi les ticks sans en inventer un quatrième.
	var effet := {"type":"brulure", "age":5.2, "source":1, "cible":2}
	combat.coups.clear()
	pouvoirs.simuler(0, effet)
	pouvoirs.simuler(0, effet)
	assert(combat.coups == [10, 10, 10])
	print("Équilibrage : valeurs et trois ticks de brûlure validés")
	partie.free()
	quit()
