## Un seul maillage par sillage, sans lumière ni texture supplémentaire.
extends MeshInstance3D

static var souffle: AudioStreamWAV
var rubans := ImmediateMesh.new()
var temps := 0.0

func _ready() -> void:
	mesh = rubans
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat
	if not souffle:
		# Bruit filtré bouclé, indépendant des enregistrements des pilotes.
		var bruit := RandomNumberGenerator.new()
		bruit.seed = 713
		var donnees := PackedByteArray()
		donnees.resize(22050)
		var valeur := 0.0
		for i in 11025:
			valeur = lerpf(valeur, bruit.randf_range(-1, 1), 0.22)
			donnees.encode_s16(i * 2, int(valeur * (23000 + 7000 * sin(TAU * i / 11025.0))))
		souffle = AudioStreamWAV.new()
		souffle.mix_rate = 11025
		souffle.format = AudioStreamWAV.FORMAT_16_BITS
		souffle.loop_mode = AudioStreamWAV.LOOP_FORWARD
		souffle.loop_end = 11025
		souffle.data = donnees

func souffler() -> void:
	var vent := AudioStreamPlayer.new()
	vent.stream = souffle
	vent.bus = "Sons"
	vent.volume_db = -32
	add_child(vent)
	vent.play()
	create_tween().tween_property(vent, "volume_db", -10, 0.18)

func dessiner(depart: Vector3, arrivee: Vector3, haut: Vector3) -> void:
	global_position = depart
	var axe := arrivee - depart
	var droite := axe.normalized().cross(haut).normalized()
	temps += get_process_delta_time()
	rubans.clear_surfaces()
	rubans.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var cote := 1 if i % 2 == 0 else -1
		var t := fposmod(temps * 1.65 + i * 0.38197, 1.0)
		var couleur := Color("#6efff6") if i % 3 else Color("#e6ff77")
		var dernier: Vector3
		var bord: Vector3
		for j in 9:
			var u := j / 8.0
			var d := t * 1.52 - u * 0.48
			var vague := sin(d * 5 + temps * 4 + i * 2)
			var point := axe * (1.0 - clampf(d, 0, 1)) + haut * (0.84 + 0.57 * vague)
			point += droite * cote * (0.86 + 0.85 * d + 0.3 * cos(i + d * 6))
			if d > 1:
				point -= axe.normalized() * (d - 1) * 9
			var largeur := (haut + droite * cote * 0.45) * sin(u * PI) * 0.064
			if j:
				couleur.a = sin(t * PI) * (1.0 - u * 0.65)
				rubans.surface_set_color(couleur)
				bande(dernier - bord, dernier + bord, point - largeur, point + largeur)
			dernier = point
			bord = largeur
	# Quatre arcs pulsés encadrent la cible sans recouvrir son pseudo.
	var centre := axe + haut * 0.84
	var rayon := 1.42 + 0.09 * sin(temps * 7.0)
	rubans.surface_set_color(Color("#e6ff77"))
	for i in 4:
		var angle := i * PI * 0.5 + 0.32
		var a := droite * cos(angle) + haut * sin(angle)
		for j in 6:
			angle += 0.15
			var b := droite * cos(angle) + haut * sin(angle)
			bande(centre + a * rayon, centre + b * rayon, centre + a * (rayon + 0.08), centre + b * (rayon + 0.08))
			a = b
	rubans.surface_end()

func bande(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	rubans.surface_add_vertex(a)
	rubans.surface_add_vertex(b)
	rubans.surface_add_vertex(c)
	rubans.surface_add_vertex(c)
	rubans.surface_add_vertex(b)
	rubans.surface_add_vertex(d)
