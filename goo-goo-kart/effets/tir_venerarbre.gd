## Traçante, impact et claquement locaux. Aucun calcul de dégâts ici.
extends Node3D

static var claquement: AudioStreamWAV
var trace: MeshInstance3D
var eclat: MeshInstance3D
var age := 0.0

static func matiere(couleur: Color) -> StandardMaterial3D:
	var resultat := StandardMaterial3D.new()
	resultat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	resultat.albedo_color = couleur
	return resultat

func configurer(origine: Vector3, fin: Vector3, impact: bool) -> void:
	global_position = origine
	var trajet := fin - origine
	if trajet.length() > 0.01:
		trace = MeshInstance3D.new()
		var cylindre := CylinderMesh.new()
		cylindre.top_radius = .012
		cylindre.bottom_radius = .025
		cylindre.height = trajet.length()
		cylindre.radial_segments = 5
		cylindre.rings = 1
		cylindre.material = matiere(Color("#ffe69a"))
		trace.mesh = cylindre
		trace.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(trace)
		trace.position = trajet * .5
		trace.quaternion = Quaternion(Vector3.UP, trajet.normalized())
	if impact:
		eclat = MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = .12
		sphere.height = .24
		sphere.radial_segments = 6
		sphere.rings = 3
		sphere.material = matiere(Color("#ffd766"))
		eclat.mesh = sphere
		eclat.position = trajet
		eclat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(eclat)
	if not claquement:
		claquement = creer_claquement()
	var son := AudioStreamPlayer3D.new()
	son.stream = claquement
	son.bus = "Sons"
	son.unit_size = 12
	son.max_distance = 90
	son.volume_db = -12
	add_child(son)
	son.play()

static func creer_claquement() -> AudioStreamWAV:
	var resultat := AudioStreamWAV.new()
	resultat.format = AudioStreamWAV.FORMAT_16_BITS
	resultat.mix_rate = 22050
	var donnees := PackedByteArray()
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 1664
	var taille := 2205
	donnees.resize(taille * 2)
	for i in taille:
		var t := i / 22050.0
		var enveloppe := exp(-t * 70) * minf(1, t * 5000)
		var valeur := (hasard.randf_range(-1, 1) * .75 + sin(TAU * 140 * t) * .25) * enveloppe
		donnees.encode_s16(i * 2, int(valeur * 26000))
	resultat.data = donnees
	return resultat

func _process(delta: float) -> void:
	age += delta
	if trace and age > .055:
		trace.hide()
	if eclat:
		eclat.scale = Vector3.ONE * maxf(.01, 1.0 - age / .18)
	if age > .22:
		queue_free()
