extends SceneTree
const Trace := preload("res://bots/trajectoire.gd")
var erreurs: Array[String] = []
var controles := 0

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		erreurs.append(message)

func _initialize() -> void:
	essayer.call_deferred()

func essayer() -> void:
	var nombre := 0
	var poids := 0
	for circuit: String in Trace.CIRCUITS:
		for cc in Trace.cylindrees(circuit):
			var precedent := -1
			for m: String in Trace.MEDAILLES:
				var trace: Resource = Trace.charger(circuit, cc, m)
				verifier(trace != null, "chargement refusé: %s/%d/%s" % [circuit, cc, m])
				if not trace:
					continue
				nombre += 1
				poids += trace.donnees.size()
				verifier(trace.duree_pas > precedent, "ordre non strict: " + circuit)
				precedent = trace.duree_pas
	var source: Resource = Trace.charger("hmigo", 1000, "or")
	if source:
		var copie: Resource = source.duplicate()
		copie.donnees = copie.donnees.duplicate()
		copie.donnees[0] ^= 1
		verifier(not copie.valider(), "SHA invalide accepté")
		copie = source.duplicate()
		copie.donnees = copie.donnees.duplicate()
		copie.donnees.encode_float(36, NAN)
		copie.sha256 = Trace.empreinte(copie.donnees)
		verifier(not copie.valider(), "NaN accepté avec SHA correct")
		copie = source.duplicate()
		copie.donnees = copie.donnees.duplicate()
		copie.donnees.encode_float(4, 0.7)
		copie.sha256 = Trace.empreinte(copie.donnees)
		verifier(not copie.valider(), "base cisaillée acceptée")
		copie = source.duplicate()
		copie.passages_pas = copie.passages_pas.duplicate()
		copie.passages_pas[-1] -= 1
		verifier(not copie.valider(), "durée sans arrivée acceptée")
		copie = source.duplicate()
		copie.provenance = copie.provenance.duplicate(true)
		copie.provenance.valide_physique = false
		verifier(not copie.valider(), "provenance non homologuée acceptée")
		copie = source.duplicate()
		copie.donnees = copie.donnees.slice(1)
		copie.sha256 = Trace.empreinte(copie.donnees)
		verifier(not copie.valider(), "pas tronqué accepté")
		var kart := Kart.new()
		kart.stats = load("res://karts/stats/standard.tres")
		kart.commandes = KartInput.new()
		kart.add_child(kart.commandes)
		root.add_child(kart)
		kart.set_physics_process(false)
		source.appliquer(kart, -100)
		verifier(kart.global_transform == source._transform(0), "borne initiale")
		source.appliquer(kart, source.nombre_pas() + 100)
		verifier(kart.global_transform == source._transform(source.duree_pas * Trace.TAILLE), "borne finale")
		for i in source.nombre_pas():
			if source.donnees.decode_u16(i * Trace.TAILLE + 124) & Trace.APPUI:
				source.appliquer(kart, i)
				verifier(kart.commandes.derapage_appui, "appui enregistré absent")
				source.appliquer(kart, i)
				verifier(not kart.commandes.derapage_appui, "appui répété au même pas")
				break
		kart.free()
	verifier(Trace.charger("googoo", 1000, "or") == null, "GooGoo enregistré")
	for cc in [300, 500]:
		for medaille: String in Trace.MEDAILLES:
			verifier(Trace.charger("empire", cc, medaille) == null, "Empire doit rester en physique")
	verifier(Trace.charger("../hmigo", 1000, "or") == null, "identité non canonique acceptée")
	verifier(Trace.charger("hmigo", 999, "or") == null, "cylindrée invalide acceptée")
	verifier(Trace.charger("hmigo", 1000, "inconnu") == null, "médaille inconnue acceptée")
	Engine.physics_ticks_per_second = 30
	verifier(Trace.charger("hmigo", 1000, "or") == null, "pas physique incompatible accepté")
	Engine.time_scale = 4
	Engine.physics_ticks_per_second = 240
	verifier(Trace.charger("hmigo", 1000, "or") != null, "revue accélérée refusée")
	Engine.time_scale = 1
	Engine.physics_ticks_per_second = 60
	print("VERIFIER_TRAJECTOIRES ", JSON.stringify({"ressources": nombre, "octets_bruts": poids, "controles": controles, "erreurs": erreurs, "valide": erreurs.is_empty()}))
	quit(0 if erreurs.is_empty() else 1)
