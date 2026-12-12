extends SceneTree
## Réceptions pendant la garde serveur, avec la physique et les pouvoirs réels.
var erreurs := 0
class Pedale extends KartInput:
	func lire(_delta: float) -> void:
		gaz = 1.0
func _initialize() -> void:
	executer.call_deferred()
func verifier(ok: bool, texte: String) -> void:
	if not ok:
		erreurs += 1
		printerr(texte)
func executer() -> void:
	for effet in ["carbo", "boost", "saut"]:
		var partie = load("res://partie/partie.tscn").instantiate()
		partie.serveur = true
		partie.nombre_bots = 1
		partie.choisir_arene_initiale("palais")
		root.add_child(partie)
		await process_frame
		partie.set_physics_process(false)
		partie._inscrire_kart(-1, "Départ", 0)
		var kart: Kart = partie.get_node("Karts/-1")
		kart.commandes.queue_free()
		kart.commandes = Pedale.new()
		kart.add_child(kart.commandes)
		var depart := Transform3D(Basis(Vector3.UP, PI), Vector3(0, 3.12, -33))
		kart.reapparaitre(depart)
		kart.set_meta("apparition_sure", depart)
		kart.set_meta("garde_apparition", Time.get_ticks_msec() + 2500)
		kart.velocity = Vector3.BACK * 14.0
		if effet != "saut":
			partie.get_node("Pouvoirs").ajouter(effet, -1, -1, kart.position)
		var generation: int = kart.get_node("Synchronisation").generation_attendue
		var recu := false
		for i in 145:
			await physics_frame
			partie._surveillance_apparitions()
			if kart.get_node("Synchronisation").generation_attendue != generation:
				printerr("Replacement ", effet, " à ", kart.position)
				break
			if kart.position.z > -26 and kart.position.y < .15 and kart.is_on_floor():
				recu = true
				break
		verifier(recu, "Réception sans replacement : " + effet)
		print(effet, " réception ", kart.position)
		kart.set_physics_process(false)
		kart.position = Vector3(0, -1, -20)
		partie._surveillance_apparitions()
		verifier(kart.position.distance_to(depart.origin) < .01, "Vraie chute sous le sol corrigée")
		for position_invalide in [Vector3(0, -30, -20), Vector3(500, 0, 0)]:
			kart.position = position_invalide
			partie._surveillance_apparitions()
			verifier(kart.position.distance_to(depart.origin) < .01, "Corriger une chute sans sol ou une sortie des limites")
		verifier(partie.get_node("Combat").etats[-1].pv == 100, "Conserver les PV après replacement")
		partie.free()
		await process_frame
	print("Départs palais : %d erreur(s)" % erreurs)
	quit(int(erreurs > 0))
