## Scénarios reproductibles avec le vrai décor physique, au-dessus de l'arène.
extends SceneTree

var echecs := 0
var v
var kart: Kart
var depart := Vector3(0, 101.55, 0)
const CIBLE := -101

func _initialize() -> void:
	essayer.call_deferred()

func verifier(ok: bool, nom: String) -> void:
	print(nom, " ", "OK" if ok else "ÉCHEC")
	if not ok:
		echecs += 1
		push_error(nom)

func viser(point: Vector3, aide := false, tireur := 1) -> bool:
	return v.tracer(tireur, depart, depart.direction_to(point), true, aide).id == CIBLE

func essayer() -> void:
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	root.add_child(partie)
	await physics_frame
	await physics_frame
	partie.set_physics_process(false)
	partie.phase = "en_cours"
	partie._inscrire_kart(CIBLE, "Cible", 0)
	v = partie.get_node("Venerarbre")
	v.set_physics_process(false)
	v.combat.set_physics_process(false)
	partie.get_node("Pouvoirs").set_physics_process(false)
	kart = partie.get_node("Karts/-101")
	kart.set_physics_process(false)
	kart.transform = Transform3D(Basis.IDENTITY, Vector3(0, 100, -10))
	kart.rotation.y = PI
	verifier(viser(kart.position + Vector3(.59, .42, 0)), "Face, roue")
	kart.rotation.y = PI / 2
	verifier(viser(kart.position + Vector3(-.84, .42, 0)), "Profil, avant")
	verifier(viser(kart.position + Vector3(.92, .42, 0)), "Profil, arrière")
	kart.rotation.y = PI / 4
	verifier(viser(kart.position + Vector3(.99, .42, 0)), "Trois quarts")
	verifier(viser(kart.position + Vector3.UP * 1.32), "Tête du pilote")
	kart.rotation.y = 0
	var proche := kart.position + Vector3(.89, .42, 0)
	verifier(not viser(proche) and viser(proche, true), "Tolérance humaine activée et désactivée")
	verifier(not viser(proche, true, -102), "Aucune aide aux bots")
	# Traverser la file de commandes et le vrai tir avec dispersion et dégâts.
	var marcheur := Node3D.new()
	v.add_child(marcheur)
	marcheur.position = depart - Vector3.UP * 1.55
	v.personnages[1] = marcheur
	v.actifs[1] = {"session": 1, "numero": 0, "prochain_tir": 0.0}
	v.combat.etats[CIBLE].protection = 0
	var direction := depart.direction_to(proche)
	for numero in [1, 2]:
		v.recevoir_commandes(1, [{"numero": numero, "marche": Vector2.ZERO,
			"lacet": atan2(-direction.x, -direction.z), "tangage": asin(direction.y),
			"tir": true, "vise": false, "aide": numero == 2}], 1)
		v.consommer_commande(1)
		v.horloge += .1
		v.tirer(1)
		verifier(v.combat.etats[CIBLE].pv == (100 if numero == 1 else 92), "Tir serveur, commande %d" % numero)
	v.personnages.erase(1)
	v.actifs.erase(1)
	marcheur.queue_free()
	verifier(not viser(kart.position + Vector3(1.11, .42, 0), true), "Hors angle")
	kart.position.z = -30
	verifier(not viser(kart.position + Vector3(1.32, .42, 0), true), "Hors plafond de 60 cm")
	v.horloge = 1.0
	kart.position.x = 14 * .08
	v.historiques[CIBLE] = [[.90, Vector3(-.28, 100, -30), Basis(Vector3.UP, PI/2), false],
		[.94, Vector3(.28, 100, -30), Basis(Vector3.UP, PI/2), false]]
	var passe := Vector3(-.84, 100.42, -30)
	verifier(viser(passe) and not v.tracer(1, depart, depart.direction_to(passe), false, false).id,
		"14 m/s à 30 m, pose et orientation interpolées à 80 ms")
	kart.position.x = 12
	verifier(is_equal_approx(v.pose_cible(CIBLE, true).origin.x, 10.0), "Recul borné à deux mètres")
	v.historiques.clear()
	kart.position = Vector3(0, 100, -10)
	var mur := StaticBody3D.new()
	var forme := CollisionShape3D.new()
	forme.shape = BoxShape3D.new()
	forme.shape.size = Vector3(4, 4, .1)
	mur.add_child(forme)
	mur.position = Vector3(-1.63, 101, -5)
	partie.add_child(mur)
	await physics_frame
	await physics_frame
	verifier(not viser(kart.position + Vector3.UP * .42, true), "Derrière le mur")
	verifier(not viser(proche, true), "Rayon libre mais correction occultée")
	print("Visée Vénérarbre ", echecs, " échec(s)")
	partie.queue_free()
	await process_frame
	quit(1 if echecs else 0)
