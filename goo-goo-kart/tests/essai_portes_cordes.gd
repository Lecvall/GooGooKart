extends SceneTree
## Une trajectoire qui coupe les virages valide chaque tour ;
## une traversée de l'intérieur ne valide aucune porte.

const Course := preload("res://modes/course/course.gd")
const PISTES := ["res://modes/course/piste_test.tscn", "res://modes/course/blocus_2/blocus_2.tscn",
	"res://modes/course/googoo/googoo.tscn"]

class CombatEssai extends Node:
	var teleportations := 0
	@rpc("authority", "call_local", "reliable")
	func teleporter(_id: int, _point: Transform3D) -> void:
		teleportations += 1

class PartieEssai extends Node3D:
	var revue := ""
	var serveur := false
	var journal := false
	var places := {1: 0}
	var phase := "en_cours"

	func est_fantome(_id: int) -> bool:
		return false

class VenerarbreEssai extends Node:
	func est_actif(_id: int) -> bool:
		return false

var erreurs := 0

func _initialize() -> void:
	essayer.call_deferred()

func verifier(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		erreurs += 1

func preparer(chemin: String) -> Array:
	var partie := PartieEssai.new()
	var combat := CombatEssai.new()
	combat.name = "Combat"
	partie.add_child(combat)
	var venerarbre := VenerarbreEssai.new()
	venerarbre.name = "Venerarbre"
	partie.add_child(venerarbre)
	var karts := Node3D.new()
	karts.name = "Karts"
	partie.add_child(karts)
	var kart := Kart.new()
	kart.name = "1"
	kart.set_physics_process(false)
	var pseudo := Label3D.new()
	pseudo.name = "Pseudo"
	kart.add_child(pseudo)
	karts.add_child(kart)
	var piste: Path3D = load(chemin).instantiate()
	partie.add_child(piste)
	var course := Course.new()
	course.piste = piste
	course.partie = partie
	course.variante = piste.get_node_or_null("Variante")
	course.tours = 3
	partie.add_child(course)
	root.add_child(partie)
	course.inscrire(1)
	combat.teleportations = 0
	return [partie, course, piste, combat]

## Corde : milieu des points du tracé à ±demi mètres, à un mètre du sol.
func corde(piste: Path3D, d: float, demi: float) -> Vector3:
	var longueur := piste.curve.get_baked_length()
	var a := piste.curve.sample_baked(fposmod(d - demi, longueur))
	var b := piste.curve.sample_baked(fposmod(d + demi, longueur))
	return piste.to_global((a + b) / 2.0 + Vector3.UP * 0.5)

func essayer() -> void:
	for chemin in PISTES:
		var objets := preparer(chemin)
		var course = objets[1]
		var piste: Path3D = objets[2]
		var combat: CombatEssai = objets[3]
		var e: Dictionary = course.pilotes[1]
		var longueur := piste.curve.get_baked_length()
		var demi := 16.0
		var d: float = piste.distance_depart(0)
		var temps := 0
		while d < longueur * 3 + 5 and not e.temps:
			temps += 16
			d += 0.6
			course.mesurer(e, corde(piste, d, demi), temps)
		print(chemin.get_file(), " corde ±", demi, " m : tour ", e.tour, " porte ", e.porte, " arrivée ", e.temps > 0, " replacements ", combat.teleportations)
		verifier(e.temps > 0 and combat.teleportations == 0, "Les trois tours en coupant les virages doivent compter sur " + chemin)
		objets[0].free()
	# Raccourci : du premier checkpoint, traverser tout droit vers le milieu du tour.
	var objets := preparer(PISTES[0])
	var course = objets[1]
	var piste: Path3D = objets[2]
	var e: Dictionary = course.pilotes[1]
	var longueur := piste.curve.get_baked_length()
	var d: float = piste.distance_depart(0)
	while d < piste.distances[1] + 2.0:
		d += 0.6
		course.mesurer(e, piste.to_global(piste.curve.sample_baked(fposmod(d, longueur)) + Vector3.UP * 0.5), 0)
	var depuis: Vector3 = e.precedent
	var vers := piste.to_global(piste.curve.sample_baked(longueur * 0.55) + Vector3.UP * 0.5)
	for k in 101:
		course.mesurer(e, depuis.lerp(vers, k / 100.0), 0)
	print("Raccourci : porte ", e.porte, " sur ", piste.portes.size())
	verifier(e.porte == 1, "Le raccourci ne doit valider aucune porte.")
	objets[0].free()
	print("OK : cordes validées, raccourci refusé." if erreurs == 0 else "ÉCHEC : %d erreur(s)" % erreurs)
	quit(erreurs)
