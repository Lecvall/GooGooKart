extends RefCounted

const TRAJECTOIRE := preload("res://bots/trajectoire.gd")
static var montes := {}

static func circuit_requis(partie: Node) -> String:
	var course = partie.course
	if not OS.has_feature("web") or not partie.solo or not partie.fantomes or not course:
		return ""
	if course.variante or "--fantomes-physiques" in OS.get_cmdline_user_args():
		return ""
	var circuit: String = course.chemin.get_file().get_basename()
	if course.cylindree in TRAJECTOIRE.cylindrees(circuit) and course.chemin == "res://modes/course/%s/%s.tscn" % [circuit, circuit]:
		return circuit
	return ""

static func monter(circuit: String, partie: Node) -> bool:
	if montes.has(circuit):
		return true
	var adresse := JSON.stringify(circuit)
	var nom = JavaScriptBridge.eval("window.GGK_TRAJECTOIRES?.[%s] ?? ''" % adresse)
	if not nom is String or not nom.begins_with("index-") or not nom.ends_with(".pck") or nom.length() != 26:
		push_warning("Pack de trajectoires absent du manifeste : " + circuit)
		return false
	var url := str(JavaScriptBridge.eval("new URL(%s, location.href).href" % JSON.stringify(nom)))
	var requete := HTTPRequest.new()
	requete.timeout = 90
	# La fermeture de la partie détruit la requête et interrompt le téléchargement.
	partie.add_child(requete)
	if requete.request(url) != OK:
		requete.queue_free()
		return false
	var reponse: Array = await requete.request_completed
	requete.queue_free()
	var octets: PackedByteArray = reponse[3]
	if reponse[0] != HTTPRequest.RESULT_SUCCESS or reponse[1] != 200 or not monter_octets(nom, octets):
		push_warning("Échec du téléchargement des trajectoires de %s (%d, HTTP %d)." % [circuit, reponse[0], reponse[1]])
		return false
	montes[circuit] = true
	return true

static func monter_octets(nom: String, octets: PackedByteArray) -> bool:
	if TRAJECTOIRE.empreinte(octets).left(16) != nom.substr(6, 16):
		return false
	# Le pack doit rester lisible par Godot jusqu'à la fermeture de la page.
	var chemin: String = "/tmp/" + nom
	var fichier := FileAccess.open(chemin, FileAccess.WRITE)
	if not fichier:
		return false
	var ecrit := fichier.store_buffer(octets)
	fichier.close()
	if not ecrit or not ProjectSettings.load_resource_pack(chemin, false):
		DirAccess.remove_absolute(chemin)
		return false
	return true
