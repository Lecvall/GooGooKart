extends SceneTree
## godot --rendering-method gl_compatibility --resolution 640x360 --fixed-fps 83 --script res://tests/essai_roulis_visuel.gd
## Réplication en temps réel : godot --max-fps 83 --script res://tests/essai_roulis_visuel.gd -- --reseau

const PISTE := preload("res://modes/course/voie_lardon/voie_lardon.tscn")
const KART := preload("res://karts/kart_reseau.tscn")

class CommandesEssai extends PlayerKartInput:
	func lire(_delta: float) -> void:
		pass


class Mesures extends Node:
	var kart: Kart
	var camera: KartCamera
	var rig: KartRig
	var image := Vector2.ZERO
	var pas_image := Vector2.ZERO
	var bases: Array[Basis] = []
	var omega: Array[Vector3] = []
	var energie := PackedFloat64Array()
	var maxima := PackedFloat64Array()
	var modele_haut := 1.0
	var nombre := 0
	var temps := 0.0
	var mesure := false

	func _ready() -> void:
		process_priority = 100
		rig = kart.get_node("KartRig")
		energie.resize(5)
		maxima.resize(5)

	func _process(delta: float) -> void:
		if not mesure:
			bases.clear()
			omega.clear()
			return
		var pose := rig.modele.get_global_transform_interpolated()
		# Normalise les mesures à une image de 360 px de haut.
		var point := camera.unproject_position(pose * Vector3(0, 0.5, 0)) * (
				360.0 / get_viewport().get_visible_rect().size.y)
		var nouvelles: Array[Basis] = [kart.global_basis,
				kart.get_global_transform_interpolated().basis, pose.basis,
				camera.global_basis]
		modele_haut = minf(modele_haut, pose.basis.y.dot(nouvelles[1].y))
		if not bases.is_empty():
			var changements: Array[Vector3] = []
			for i in nouvelles.size():
				var q := (nouvelles[i] * bases[i].inverse()).get_rotation_quaternion()
				changements.append(Vector3(q.x, q.y, q.z) * 2.0)
			var pas := point - image
			if not omega.is_empty():
				var secousse := (pas - pas_image).length()
				energie[0] += secousse * secousse
				maxima[0] = maxf(maxima[0], secousse)
				for i in changements.size():
					var angle := rad_to_deg((changements[i] - omega[i]).length())
					energie[i + 1] += angle * angle
					maxima[i + 1] = maxf(maxima[i + 1], angle)
				nombre += 1
				temps += delta
			omega = changements
			pas_image = pas
		bases = nouvelles
		image = point

	func bilan() -> String:
		var rms := PackedFloat64Array()
		for somme in energie:
			rms.append(snappedf(sqrt(somme / maxi(nombre, 1)), 0.00001))
		return "%d images à %.1f i/s | RMS [px, ° physique, échantillon, modèle, caméra] %s | max %s" % [
				nombre, nombre / maxf(temps, 0.001), rms, maxima]


var piste: Path3D
var kart: Kart
var camera: KartCamera
var commandes: KartInput
var erreurs := 0


func _initialize() -> void:
	_essayer.call_deferred()


func _essayer() -> void:
	print("Roulis visuel | %s | physique %d Hz" % [DisplayServer.get_name(), Engine.physics_ticks_per_second])
	if "--reseau" in OS.get_cmdline_user_args():
		await _essai_distant()
		quit(0 if erreurs == 0 else 1)
		return
	piste = PISTE.instantiate()
	root.add_child(piste)
	kart = KART.instantiate()
	commandes = CommandesEssai.new()
	kart.commandes = commandes
	kart.add_child(commandes)
	kart.piste_gravite = piste
	kart.en_course = true
	root.add_child(kart)
	camera = KartCamera.new()
	camera.cible = kart
	root.add_child(camera)
	camera.make_current()
	await _rouler("Virages relevés", Vector3(112, 6, 40), Vector3(107, 34, -53), 0.04)
	await _rouler("Longue vrille", Vector3(0, 36, 0), Vector3(-146, 36, 60), 0.105)
	await _rouler("Virage inversé et sortie", Vector3(-146, 36, 60), Vector3(-105, 0, -63), 0.085)
	await _essai_retour()
	quit(0 if erreurs == 0 else 1)


func _rouler(nom: String, debut: Vector3, fin: Vector3, rms_max: float) -> void:
	var courbe := piste.curve
	var depart := courbe.get_closest_offset(debut)
	var arrivee := courbe.get_closest_offset(fin)
	kart.reapparaitre(piste.repere(depart - 12.0).translated_local(Vector3.UP * 0.10))
	var mesures := Mesures.new()
	mesures.kart = kart
	mesures.camera = camera
	root.add_child(mesures)
	commandes.gaz = 1.0
	var contacts := 0
	var pas_mesures := 0
	var empreinte := 0
	var distance := depart - 12.0
	for _i in 1350:
		await physics_frame
		distance = piste.abscisse_locale(kart.global_position, distance, 2.0)
		var cible: Transform3D = piste.repere(distance + 4.0)
		var vers := (cible.origin - kart.global_position).slide(kart.global_basis.y).normalized()
		var erreur := (-kart.global_basis.z).signed_angle_to(vers, kart.global_basis.y)
		commandes.direction = clampf(-erreur * 2.6, -1.0, 1.0)
		mesures.mesure = distance >= depart
		if mesures.mesure:
			contacts += int(kart.is_on_floor())
			pas_mesures += 1
			empreinte = hash([empreinte, kart.global_transform, kart.velocity])
		if distance >= arrivee:
			break
	print("%s %.2f/%.2f m | contacts %d/%d | empreinte %08x | %s" % [
			nom, distance, arrivee, contacts, pas_mesures, empreinte, mesures.bilan()])
	_verifier(distance >= arrivee and contacts >= pas_mesures * 0.95 and mesures.nombre > 60,
			nom + " : passage avec contact réel et échantillons de rendu")
	_verifier(mesures.modele_haut > 0.999, nom + " : le modèle conserve le roulis du châssis")
	# Les seuils de régression sont établis pour une cadence de rendu fixe à 83 Hz.
	if absf(mesures.nombre / maxf(mesures.temps, 0.001) - 83.0) < 0.1:
		_verifier(sqrt(mesures.energie[0] / maxi(mesures.nombre, 1)) < rms_max,
				nom + " : tremblement du modèle à l'écran")
	mesures.queue_free()


func _essai_retour() -> void:
	var distance := piste.curve.get_closest_offset(Vector3(-146, 36, 60))
	var retour: Transform3D = piste.repere(distance).translated_local(Vector3.UP * 0.10)
	kart._point_retour = retour
	commandes.remettre_a_zero()
	commandes.retour_appui = true
	await physics_frame
	await physics_frame
	commandes.retour_appui = false
	await process_frame
	await process_frame
	var depuis := camera.global_position - retour.origin
	_verifier(retour.basis.y.y < -0.9 and depuis.dot(retour.basis.y) > 1.0
			and depuis.dot(retour.basis.z) > 2.0 and kart.global_position.distance_to(retour.origin) < 0.3,
			"Retour : la caméra reprend immédiatement le côté du pilote au plafond")
	Input.action_press("p1_vue_arriere")
	await process_frame
	await process_frame
	_verifier((camera.global_position - retour.origin).dot(retour.basis.z) < -2.0,
			"Vue arrière : la caméra passe devant le kart inversé")
	Input.action_release("p1_vue_arriere")
	await process_frame
	await process_frame
	_verifier((camera.global_position - retour.origin).dot(retour.basis.z) > 2.0,
			"Vue arrière : relâcher la commande rétablit la poursuite")
	print("Retour sur la piste et vue arrière inversée vérifiés")


func _essai_distant() -> void:
	var hote := ENetMultiplayerPeer.new()
	hote.set_bind_ip("127.0.0.1")
	var pair := ENetMultiplayerPeer.new()
	if hote.create_server(0, 1) != OK or pair.create_client("127.0.0.1", hote.host.get_local_port()) != OK:
		_verifier(false, "Réseau : ouverture de la boucle locale")
		return
	piste = PISTE.instantiate()
	root.add_child(piste)
	var distance := piste.curve.get_closest_offset(Vector3(-58, 36, 44))
	var depart: Transform3D = piste.repere(distance).translated_local(Vector3.UP * 0.1)
	var proprietaire := _kart_du_pair("Hote", hote, depart)
	var distant := _kart_du_pair("Client", pair, depart)
	camera = KartCamera.new()
	camera.cible = distant
	root.add_child(camera)
	camera.make_current()
	var mesures := Mesures.new()
	mesures.kart = distant
	mesures.camera = camera
	root.add_child(mesures)
	var sync := distant.get_node("Synchronisation")
	for _i in 90:
		await physics_frame
		if sync.reception > 0:
			break
	_verifier(sync.reception > 0 and not distant.is_multiplayer_authority(),
			"Réseau : réception de poses sur un kart non propriétaire")
	for i in 200:
		await physics_frame
		var pose: Transform3D = piste.repere(distance + i * 0.3)
		proprietaire.transform = pose.translated_local(Vector3.UP * 0.1)
		proprietaire.velocity = -pose.basis.z * 18.0
		proprietaire.au_sol = true
		proprietaire.vitesse_avant = 18.0
		mesures.mesure = i > 24
	_verifier(distant.global_position.distance_to(depart.origin) > 40.0
			and distant.global_basis.y.dot(depart.basis.y) < 0.65,
			"Réseau : le kart distant avance dans la vrille et reprend son roulis")
	_verifier(mesures.modele_haut > 0.999 and mesures.nombre > 60 and mesures.maxima[4] < 2.0,
			"Réseau : modèle aligné et caméra continue")
	print("Vrille du kart non propriétaire | ", mesures.bilan())

	# Même séquence que Combat.teleporter sur chaque pair.
	var retour: Transform3D = piste.repere(150.0).translated_local(Vector3.UP * 0.10)
	for kart_reseau in [proprietaire, distant]:
		kart_reseau.reapparaitre(retour)
		kart_reseau.get_node("Synchronisation").reinitialiser(retour)
	await process_frame
	await process_frame
	_verifier(distant.global_position.distance_to(retour.origin) < 0.1
			and camera.global_position.distance_to(retour.origin) < 8.0,
			"Réseau : le replacement réinitialise le tampon et la poursuite")
	hote.close()
	pair.close()


func _kart_du_pair(nom: String, pair: MultiplayerPeer, depart: Transform3D) -> Kart:
	var branche := Node3D.new()
	branche.name = nom
	root.add_child(branche)
	var api := SceneMultiplayer.new()
	set_multiplayer(api, branche.get_path())
	api.multiplayer_peer = pair
	var kart_reseau := KART.instantiate() as Kart
	kart_reseau.name = "Kart"
	kart_reseau.transform = depart
	kart_reseau.piste_gravite = piste
	branche.add_child(kart_reseau)
	kart_reseau.set_physics_process(false)
	return kart_reseau


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		printerr(message)
		erreurs += 1
