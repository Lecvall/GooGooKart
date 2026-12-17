extends RefCounted

static func _pont():
	return JavaScriptBridge.get_interface("GGKCartes") if OS.has_feature("web") else null

static func connue(scene: String) -> bool:
	if not OS.has_feature("web") or scene.is_empty():
		return false
	return bool(JavaScriptBridge.eval("Object.hasOwn(window.GGK_CARTES || {}, %s)" % JSON.stringify(scene)))

static func demander(scene: String) -> void:
	var pont = _pont()
	if pont and connue(scene):
		pont.prioriser(scene, true)

static func repos(actif: bool) -> void:
	var pont = _pont()
	if pont:
		pont.repos(actif)

static func liberer() -> void:
	var pont = _pont()
	if pont:
		pont.liberer()

static func attendre(scene: String, contexte: Node, progression: Callable) -> bool:
	if ResourceLoader.exists(scene, "PackedScene"):
		return true
	var pont = _pont()
	if not pont or not connue(scene):
		return false
	var fichier: JavaScriptObject = pont.prioriser(scene, true)
	while fichier.etat == "chargement":
		progression.call(float(fichier.lu) / float(fichier.taille))
		await contexte.get_tree().process_frame
		if not is_instance_valid(contexte):
			return false
	if fichier.etat != "pret":
		return false
	var octets := JavaScriptBridge.js_buffer_to_packed_byte_array(fichier.donnees)
	var monte := preload("res://core/packs_trajectoires.gd").monter_octets(str(fichier.nom), octets)
	pont.monte(scene, monte)
	progression.call(1.0)
	return monte and ResourceLoader.exists(scene, "PackedScene")
