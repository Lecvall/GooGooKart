## godot --headless -s tests/essai_animation_venerarbre.gd
extends SceneTree

const PILOTES := preload("res://karts/pilotes.gd")
const VISUEL := preload("res://effets/pilote_a_pied.gd")
const PAS := 1.0 / 60
var echecs := 0


func _initialize() -> void:
	_essayer.call_deferred()


func _verifier(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		echecs += 1


func _maillage(noeud: Node) -> bool:
	return noeud is MeshInstance3D and noeud.visible and noeud.mesh != null and noeud.mesh.get_surface_count() > 0


func _verifier_visage(id: StringName, tete: Node3D, modele: Node3D) -> void:
	# Un repère Head vide passe les contrôles de respiration, mais ne dessine rien.
	if id == &"aleatoire":
		var dessin := tete.get_node_or_null("Pilote")
		var avant := tete.get_node_or_null("Pilote/Avant") as Sprite3D
		_verifier(dessin != null and dessin.a_pied and dessin.get_child_count() == 8
				and avant != null and avant.texture != null and avant.region_enabled,
				"Huit vues du visage à pied d’Aléatoire")
		return
	var visible := _maillage(tete)
	for partie in tete.find_children("*", "MeshInstance3D", true, false):
		visible = visible or _maillage(partie)
	_verifier(visible, "Visage à pied de %s" % id)
	if id == &"dj_alpinus":
		_verifier(_maillage(tete), "Visage de DJ sous les lunettes")
		_verifier(_maillage(modele.get_node_or_null("Torse/Bijou")), "Bijou attaché au torse de DJ")
		_verifier(_maillage(tete.get_node_or_null("Lunettes")) and _maillage(tete.get_node_or_null("Skateboard")),
				"Lunettes et skateboard de DJ")
	if id == &"margeniol":
		_verifier(_maillage(tete) and _maillage(tete.get_node_or_null("Bouteilles")), "Crâne et bouteilles")
	if id == &"remy":
		_verifier(_maillage(modele.get_node_or_null("Queue")), "Queue de Rémy")


func _essayer() -> void:
	var partie = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	root.add_child(partie)
	var sol := StaticBody3D.new()
	var forme := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = Vector3(60, 1, 60)
	forme.shape = boite
	sol.add_child(forme)
	sol.position.y = 99.5
	partie.add_child(sol)
	await physics_frame
	await physics_frame
	partie.set_physics_process(false)
	partie.phase = "en_cours"
	var v = partie.get_node("Venerarbre")
	v.set_physics_process(false)
	partie._inscrire_kart(-101, "Essai", 0)
	var kart := partie.get_node("Karts/-101") as Kart
	kart.set_physics_process(false)
	kart.position = Vector3(0, 100.1, 0)
	for i in PILOTES.FICHES.size():
		var id := PILOTES.id(i)
		kart.set_meta("pilote", id)
		v.charges[-101] = true
		v.activer(-101)
		_verifier(v.est_actif(-101), "Activation de %s" % id)
		if not v.est_actif(-101):
			continue
		var p = v.personnages[-101]
		# En headless le serveur ne crée normalement aucun visuel.
		p.visuel.free()
		var dessin := VISUEL.new()
		dessin.configurer(i)
		p.visuel = dessin
		p.add_child(dessin)
		var modele := dessin.get_node("SkinPilote").get_child(0)
		var pied := modele.get_node("PiedD") as MeshInstance3D
		var autre := modele.get_node("PiedG") as MeshInstance3D
		var tete := modele.get_node("Head") as Node3D
		_verifier_visage(id, tete, modele)
		var repos := tete.global_position
		var hauteur := -INF
		for m: VisualInstance3D in modele.find_children("*", "VisualInstance3D", true, false):
			hauteur = maxf(hauteur, (m.global_transform * VISUEL.bornes_visuel(m)).end.y - p.global_position.y)
		_verifier(absf(hauteur - p.HAUTEUR) < .02, "Hauteur de %s" % id)
		for chaussure: MeshInstance3D in [pied, autre]:
			var bas := (chaussure.global_transform * chaussure.get_aabb()).position.y
			_verifier(absf(bas - p.global_position.y) < .002, "Semelle de %s" % id)
		v._animer(-101, Vector3.ZERO, .3)
		_verifier(tete.global_position.distance_to(repos) > .001, "Respiration de %s" % id)
		for pas in 12:
			p.avancer(Vector2.ZERO, PAS)
		_verifier(p.is_on_floor(), "Sol sous %s" % id)
		for vitesse in [6.0, 10.0]:
			var appuis := 0
			var levee := 0.0
			for pas in 60:
				var avant := pied.global_position
				p.avancer(Vector2.UP, PAS, vitesse == 10.0)
				v.actifs[-101].vitesse = p.velocity
				v._animer(-101, p.position - p.precedente_position, PAS)
				if pas > 10 and pied.global_position.distance_to(avant) < .001:
					appuis += 1
				levee = maxf(levee, absf(pied.global_position.y - autre.global_position.y))
			_verifier(appuis >= 4 and levee > .15, "Appuis de %s à %s m/s (%d)" % [id, vitesse, appuis])
		p.avancer(Vector2.ZERO, PAS, false, true)
		v.actifs[-101].vitesse = p.velocity
		p.tangage = .45
		v.actifs[-101].vise = true
		v._animer(-101, Vector3.ZERO, .2)
		_verifier(pied.global_position.y - p.position.y > .18 and dessin._fusil.rotation.x > .4, "Saut et visée de %s" % id)
		var main := modele.get_node("MainD") as Node3D
		var prise := main.global_position
		dessin.tirer()
		_verifier(main.global_position.distance_to(prise) > .03, "Recul de %s" % id)
		v.combat.etats[-101].pv = 80
		v.actifs[-101].vitesse.y = -4
		v._animer(-101, Vector3.ZERO, PAS)
		_verifier(absf(dessin._torse.rotation.z) > .1 and dessin._envol > .9, "Choc et chute de %s" % id)
		v.combat.etats[-101].pv = 0
		v.terminer(-101)
		_verifier(dessin.get_parent() == v, "Mort hors de la capsule de %s" % id)
		v.combat.etats[-101].pv = 100
		print("%s • %.3f m • animation vérifiée" % [id, hauteur])
	partie.queue_free()
	await process_frame
	print("Animation Vénérarbre : %d échec(s)" % echecs)
	quit(1 if echecs else 0)
