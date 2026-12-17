@tool
extends Node3D

const DOSSIER := "res://modes/course/aleatoire/decor/"
const PILOTE := "res://assets/pilotes/aleatoire/pilote.png"
const TAILLE_FENETRE := Rect2i(4, 4, 88, 59)
const NOMS_SECTEURS := ["Ville", "Lagune", "Regie"]
const LIMITE_NORD := 0.32
const LIMITE_REGIE := 0.65
const NIVEAU_ENCRE := -3.2
const LONGUEUR_LOT := 64.0
const POSITION_PORTIQUE := 0.051
const TRIANGLES := [0, 1, 2, 0, 2, 3]

# Correspond aux modes de papier.gdshader.
enum {
	ENCRE, CEL, ROULEAU, AMPOULE, LAGUNE, FAISCEAU, PUBLIC, NEON, FACADE,
	CONFETTIS, RESULTAT, GOUTTES, HALO, METAL
}

var _piste: Path3D
var _longueur: float
var _sol_y: float
var _atlas: Texture2D
var _regions: Dictionary
var _cels: Dictionary
var _pilote: Texture2D
var _matiere: ShaderMaterial
var _lots: Dictionary
var _fabrique: Node3D
var _controle_route := PackedVector3Array()
var _loges := PackedVector3Array()
var _positions_karts := PackedVector3Array()
var _public_actif := false
var _qualite := -1
var _particules := -1
var _prevu := false


func _ready() -> void:
	# Le serveur et les bancs sans rendu ne chargent même pas les planches.
	if OS.has_feature("dedicated_server") or "--serveur" in OS.get_cmdline_user_args() \
			or (DisplayServer.get_name() == "headless" and not Engine.is_editor_hint()):
		return
	_piste = get_parent() as Path3D
	if not _piste:
		return
	if Engine.is_editor_hint():
		_piste.curve_changed.connect(_planifier)
	_planifier()


func _planifier() -> void:
	if not _prevu:
		_prevu = true
		_construire.call_deferred()


func _construire() -> void:
	_prevu = false
	if _fabrique:
		_fabrique.free()
	if not _piste.curve:
		return
	_longueur = _piste.curve.get_baked_length()
	if _longueur < 50.0:
		return
	_atlas = load(DOSSIER + "atlas.webp") as Texture2D
	var index := load(DOSSIER + "atlas.gd") as Script
	_pilote = load(PILOTE) as Texture2D
	if not _atlas or not index or not _pilote:
		return
	var tables := index.get_script_constant_map()
	_regions = tables["REGIONS"]
	_cels = tables["CELS"]
	_matiere = ShaderMaterial.new()
	_matiere.shader = load(DOSSIER + "papier.gdshader") as Shader
	_matiere.set_shader_parameter("encre", _atlas)
	_matiere.set_shader_parameter("visages", _pilote)
	_fabrique = Node3D.new()
	_fabrique.name = "Planches"
	add_child(_fabrique)
	_lots.clear()
	_qualite = -1
	_particules = -1
	_loges.clear()
	_positions_karts.resize(8)
	_public_actif = false
	_controle_route.clear()
	for i in range(ceili(_longueur / 2.0)):
		_controle_route.append(_piste.curve.sample_baked(i * 2.0))
	_fond()
	_ville()
	_lagune()
	_coulisses()
	_finaliser()
	if not Engine.is_editor_hint():
		var minuterie := Timer.new()
		minuterie.wait_time = 0.4
		minuterie.autostart = true
		minuterie.timeout.connect(_reglages)
		_fabrique.add_child(minuterie)
		_reglages()
		var public := Timer.new()
		public.wait_time = 0.125
		public.autostart = true
		public.timeout.connect(_reaction_public)
		_fabrique.add_child(public)


func _repere(fraction: float) -> Transform3D:
	var d := fposmod(fraction, 1.0) * _longueur
	var courbe := _piste.curve
	var vitesse := courbe.sample_baked(fposmod(d + 0.5, _longueur)) - courbe.sample_baked(fposmod(d - 0.5, _longueur))
	vitesse.y = 0.0
	return Transform3D(Basis.looking_at(vitesse.normalized()), courbe.sample_baked(d))


func _fond() -> void:
	var minimum := Vector3.INF
	var maximum := -Vector3.INF
	for p in _piste.curve.get_baked_points():
		minimum = minimum.min(p)
		maximum = maximum.max(p)
	var centre := (maximum + minimum) * 0.5
	centre.y = minimum.y - 5.2
	_sol_y = centre.y
	var dimensions := maximum - minimum + Vector3(320.0, 0.0, 320.0)
	var pose := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), centre)
	_aplat(-1.0, pose, Vector3.ZERO, Vector2(dimensions.x, dimensions.z), 0.58)
	# Frise ancrée au sol, au-delà de toute la boucle. Un lot avec le fond.
	var rayon := (maximum - minimum) * 0.5 + Vector3(126.0, 0, 122.0)
	for i in range(24):
		var angle := TAU * float(i) / 24.0
		var milieu := centre + Vector3(cos(angle) * rayon.x, 0.04, sin(angle) * rayon.z)
		var tangent := Vector3(-sin(angle) * rayon.x, 0, cos(angle) * rayon.z)
		var face := Transform3D(Basis.looking_at(tangent.cross(Vector3.UP).normalized()), milieu)
		_image(-1.0, face, &"ville_loin", Vector3.ZERO, 15.0 + (i % 5) * 1.4,
			0.71, tangent.length() * 0.29, i % 2 == 0)


func _ville() -> void:
	_portique()
	var rang := 0
	for fraction: float in [0.018, 0.065, 0.108, 0.155, 0.199, 0.242, 0.284, 0.313]:
		for cote: float in [-1.0, 1.0]:
			var fond := _scene(fraction, cote * 72.0)
			fond.origin.y = _sol_y + 0.02
			_image(fraction, fond, &"ville_loin", Vector3(-5, 0, 0), 26.0, 0.81, 92.0, false, FACADE)
			var proche := _scene(fraction, cote * 43.0)
			var facade: StringName = [&"cinema", &"ateliers", &"ville_pres"][(rang + (1 if cote > 0 else 0)) % 3]
			_image(fraction, proche, facade, Vector3(0, -6.0, 0), 15.0 + rang % 3, 0.88, 43.0,
				cote < 0 and rang % 2 == 0, FACADE)
		rang += 1
		if fraction < 0.30:
			_nuage(fraction, 43.0 if fraction < 0.13 else -59.0, 25.0 + fmod(fraction * 90.0, 6.0))

	var fraction := 0.179
	var pose := _scene(fraction, -29.0, 0.050)
	_socle(fraction, pose, -0.75, Vector2(32.0, 12.0), 0.43)
	_image(fraction, pose, &"arbre", Vector3(1.0, -2.0, -4.1), 22.4, 1.0, 27.2)
	_image(fraction, pose, &"mur", Vector3(2.5, -0.9, 0), 5.0, 1.0, 17.5)
	_aplat(fraction, pose, Vector3(-12.0, 0.32, 0.53), Vector2(4.6, 2.15), 0.16)
	_boucle(fraction, pose, &"hmigo", Vector3(-5.95, 1.25, 0.65), 8.8, 6.0, 0.78)
	_boucle(fraction, pose, &"remy", Vector3(11.9, -0.75, 1.1), 9.0, 7.0, 0.34)

	_enseigne(0.113, -18.0, &"guichet", 8.2, 3.05)
	_enseigne(0.254, 21.0, &"hasard", 8.6, 3.0)
	for p: Vector2 in [Vector2(0.04, -17), Vector2(0.139, 17), Vector2(0.227, -18), Vector2(0.299, 19)]:
		var place := _scene(p.x, p.y, 0.044)
		_image(p.x, place, &"jeton", Vector3(0, -0.75, 0), 8.8)
		_guirlande(p.x, place, 9.1, 13.2)
	for t: float in [0.033, 0.126, 0.216, 0.274, 0.305]:
		var cote := -1.0 if int(t * 1000) % 2 else 1.0
		var place := _scene(t, cote * 19.0)
		_loges.append(place.origin + Vector3.UP * 2.0)
		_socle(t, place, -0.65, Vector2(12.5, 4.5), 0.44)
		_boucle(t, place, &"public", Vector3(0, -0.63, 0.12), 5.95, 8.0, t * 9.0, PUBLIC)
		_image(t, place, &"loto", Vector3(-6.5, -0.65, 0.6), 4.0, 0.95, 4.05)

	for p: Vector2 in [Vector2(0.09, -18), Vector2(0.237, 17), Vector2(0.29, -23)]:
		var placard := _scene(p.x, p.y)
		_aplat(p.x, placard, Vector3(0, -0.4, -0.01), Vector2(0.85, 6.0), 0.16)
		_aplat(p.x, placard, Vector3(0, 2.4, 0), Vector2(6.7, 4.5), 0.9)
		_aplat(p.x, placard, Vector3(0, 2.4, 0.03), Vector2(6.05, 3.9), 0.2)
		_image(p.x, placard, &"faux_visage", Vector3(0, 0.74, 0.04), 3.34)


func _portique() -> void:
	var fraction := POSITION_PORTIQUE
	var pose := _repere(fraction)
	_aplat(fraction, pose, Vector3(0, 9.15, -0.15), Vector2(22.0, 4.6), 0.105)
	_carte(fraction, pose, Vector3(0, 9.18, -0.12), Vector2(20.8, 4.0),
		&"blanc", 0.84, false, METAL)
	_image(fraction, pose, &"portique", Vector3(0, 10.77, -0.11), 5.6, 1.0, 27.1)
	_rouleaux(fraction, pose, Vector3(0, 9.14, 0.02), 1.0)
	for bord: float in [-10.7, 10.7]:
		_aplat(fraction, pose, Vector3(bord, 4.82, -0.17), Vector2(3.2, 11.6), 0.10)
		_carte(fraction, pose, Vector3(bord, 4.82, -0.13), Vector2(2.46, 11.0),
			&"blanc", 0.58, false, METAL)
		for rang in range(10):
			_ampoule(fraction, pose, Vector3(bord, 1.0 + 0.96 * rang, 0.13), 0.63, float(rang))
	for i in range(69):
		var x := -15.4 + float(i % 23) * 1.4
		var y := 16.0 + sin(float(i) * 4.79) * 1.21
		var taille := 0.19 + float(i % 5) * 0.052
		_carte(fraction, pose, Vector3(x, y, 0.9 + float(i / 23) * 3.0),
			Vector2(taille, taille * 1.38), &"blanc", 1.0, false, CONFETTIS,
			Vector4(float(i), 0, 0, 0))

	# Réplique du tirage dans l'accotement, dans le regard depuis le damier.
	var t := 0.027
	var kiosque := _scene(t, 16.8, 0.043)
	_socle(t, kiosque, -0.8, Vector2(13.3, 5.3), 0.25)
	_aplat(t, kiosque, Vector3(0, 3.2, -0.35), Vector2(13.3, 8.0), 0.095)
	_carte(t, kiosque, Vector3(0, 3.2, -0.27), Vector2(12.5, 7.35),
		&"blanc", 0.92, false, METAL)
	_rouleaux(t, kiosque, Vector3(0, 5.0, -0.12), 0.76)
	_boucle(t, kiosque, &"resultat", Vector3(0, 0.55, -0.08), 2.85, 2.0, 0.0, RESULTAT)
	for x: float in [-5.59, 5.59]:
		for i in range(8):
			_ampoule(t, kiosque, Vector3(x, 0.23 + i * 0.85, -0.06), 0.40, float(i))
	t = 0.035
	var lot := _scene(t, -15.1)
	_image(t, lot, &"loto", Vector3(0, -0.45, 0), 7.5, 1.0)


func _rouleaux(t: float, pose: Transform3D, centre: Vector3, echelle: float) -> void:
	for i in range(3):
		var cadre := centre + Vector3((i - 1) * 5.21 * echelle, 0, 0)
		_aplat(t, pose, cadre, Vector2(5.05, 3.81) * echelle, 0.115)
		_aplat(t, pose, cadre + Vector3.BACK * 0.025, Vector2(4.79, 3.57) * echelle, 0.82)
		_carte(t, pose, cadre + Vector3.BACK * 0.055, Vector2(4.51, 3.29) * echelle,
			&"visage", 1.0, false, ROULEAU, Vector4(i, 0, 0, 0))


func _ampoule(t: float, pose: Transform3D, centre: Vector3, taille: float, phase: float) -> void:
	_carte(t, pose, centre, Vector2.ONE * taille, &"blanc", 1.0, false, AMPOULE, Vector4(phase, 0, 0, 0))


func _guirlande(t: float, pose: Transform3D, hauteur: float, largeur: float) -> void:
	for i in range(11):
		var u := float(i) / 10.0
		_ampoule(t, pose, Vector3((u - 0.5) * largeur, hauteur - sin(PI * u) * 1.6, 0.18), 0.59, u * 10.0)


func _lagune() -> void:
	var dernier := _rive(LIMITE_NORD)
	for i in range(1, 73):
		var t := lerpf(LIMITE_NORD, LIMITE_REGIE, i / 72.0)
		var rive := _rive(t)
		_quadrilatere((t + lerpf(LIMITE_NORD, LIMITE_REGIE, (i - 1) / 72.0)) * 0.5,
			[dernier[0], rive[0], rive[1], dernier[1]], &"blanc", 0.08, false, LAGUNE)
		dernier = rive
	for p: float in [0.34, 0.36, 0.384, 0.405, 0.434, 0.461, 0.485, 0.509, 0.534, 0.558, 0.585, 0.608, 0.629, 0.643]:
		for cote: float in [-1.0, 1.0]:
			# Fenêtres ouvertes sur le surfeur et sur le DJ.
			if (cote > 0.0 and p >= 0.461 and p <= 0.534) or (cote < 0.0 and p >= 0.509 and p <= 0.558):
				continue
			var crete := _scene(p, cote * (14.0 + fmod(p * 85.0, 6.0)))
			crete.origin.y = NIVEAU_ENCRE + 0.05
			var taille := clampf(_repere(p).origin.y - NIVEAU_ENCRE + 3.8, 6.0, 12.0)
			_image(p, crete, &"vague", Vector3.ZERO, taille, 0.92, 12.5, cote > 0.0)
			if int(p * 1000) % 3 == 0:
				var houle := _scene(p, 31.0 * cote)
				houle.origin.y = NIVEAU_ENCRE + 0.05
				_image(p, houle, &"vague", Vector3(0, 0, -1.5), 6.4, 0.68, 13.8, cote < 0.0)
		if int(p * 1000) % 4 == 0:
			_nuage(p, 57.0, 23.0)
		var traits := _repere(p)
		traits.origin.y = NIVEAU_ENCRE + 0.018
		for i in range(5):
			var x := -21.0 + 10.2 * i
			var pose := traits.rotated_local(Vector3.RIGHT, -PI * 0.5)
			_aplat(p, pose, Vector3(x, (i % 3 - 1) * 5.0, 0), Vector2(2.0 + i % 3, 0.17), 0.41)

	var t := 0.452
	var rive := _scene(t, -23.5, 0.051)
	rive.origin.y = NIVEAU_ENCRE + 1.65
	_socle(t, rive, 0.0, Vector2(33.0, 9.0), 0.44)
	_carte(t, rive, Vector3(0, 7.1, -3.1), Vector2(31.0, 15.0), &"blanc", 1.0, false, HALO)
	_boucle(t, rive, &"googoo", Vector3(0, 0.06, 0.86), 13.6, 5.0, 0.18)
	t = 0.507
	rive = _scene(t, 22.1, 0.055)
	rive.origin.y = NIVEAU_ENCRE + 0.88
	_carte(t, rive, Vector3(0.0, 7.0, -4.55), Vector2(36.0, 15.0), &"blanc", 0.94, false, HALO)
	_boucle(t, rive, &"carbo", Vector3(0.0, 0.31, 0.44), 13.0, 6.0, 0.8)
	t = 0.548
	rive = _scene(t, -21.0, 0.043)
	rive.origin.y = NIVEAU_ENCRE + 1.65
	_socle(t, rive, 0.0, Vector2(15.0, 8.0), 0.4)
	_boucle(t, rive, &"dj", Vector3(0, 0.05, 0.59), 11.65, 8.0, 0.19)
	_enseigne(0.381, -21.0, &"baignade", 8.3, 3.05)
	_enseigne(0.603, 22.0, &"club", 8.5, 2.9)
	for fraction: float in [0.373, 0.569, 0.633]:
		var bouees := _scene(fraction, -23.0 if fraction < 0.6 else 24.0)
		bouees.origin.y = NIVEAU_ENCRE + 0.15
		_image(fraction, bouees, &"loto", Vector3.ZERO, 4.1, 0.92)
	for p: Vector2 in [Vector2(0.354, 18), Vector2(0.401, -19), Vector2(0.482, -18),
		Vector2(0.528, 25), Vector2(0.575, -19), Vector2(0.615, 21), Vector2(0.644, -20)]:
		rive = _scene(p.x, p.y, 0.043)
		rive.origin.y = NIVEAU_ENCRE + 0.5
		_image(p.x, rive, &"gerbe", Vector3(0, -0.2, 0), 7.0 + (int(p.x * 17.0) % 4))
		_gouttes(p.x, rive)


func _gouttes(t: float, pose: Transform3D) -> void:
	for i in range(14):
		var x := (i % 7 - 3) * 1.16
		var taille := 0.28 + i % 4 * 0.13
		_carte(t, pose, Vector3(x, 2.0 + i % 3 * 1.25, 0.32 + i % 2 * 1.90),
			Vector2(taille, taille * 1.62), &"blanc", 1.0, false, GOUTTES,
			Vector4(float(i) + t * 16.0, x * 0.28, 0, 0))


func _rive(fraction: float) -> PackedVector3Array:
	var pose := _repere(fraction)
	var avant := _repere(fraction - 0.004)
	var apres := _repere(fraction + 0.004)
	var variation := avant.basis.z.angle_to(apres.basis.z)
	var largeur := clampf(7.0 / maxf(variation, 0.07), 19.0, 39.0)
	var rive := pose.origin
	rive.y = NIVEAU_ENCRE
	return PackedVector3Array([rive - pose.basis.x * largeur, rive + pose.basis.x * largeur])


func _coulisses() -> void:
	for t: float in [0.655, 0.691, 0.724, 0.758, 0.787, 0.82, 0.858, 0.898, 0.943, 0.979]:
		for cote: float in [-1.0, 1.0]:
			var ombre := _scene(t, 66.0 * cote)
			ombre.origin.y = _sol_y + 0.02
			_image(t, ombre, &"ville_loin", Vector3.ZERO, 25.0, 0.51, 57.0, false, FACADE)
			if (t < 0.774 or t > 0.84) and (t < 0.95 or cote < 0.0):
				var planche := _scene(t, 24.0 * cote)
				_toile(t, planche, 12.0, 13.5, cote > 0.0)
	_nuage(0.73, 47.0, 27.0)
	_toile(0.77, _scene(0.77, 21.0), 13.5, 11.0, true)

	var t := 0.826
	var scene := _scene(t, -33.0, 0.057)
	_socle(t, scene, -0.67, Vector2(49.0, 14.0), 0.37)
	_aplat(t, scene, Vector3(0, 11.6, -5.15), Vector2(50.0, 29.5), 0.07)
	_carte(t, scene, Vector3(0.4, 12.1, -4.89), Vector2(47.0, 28.5), &"blanc", 1.0, false, HALO)
	_aplat(t, scene, Vector3(0, 25.0, -4.65), Vector2(44.0, 0.63), 0.63)
	_boucle(t, scene, &"arbre", Vector3(3.5, 0.15, -4.60), 29.0, 4.0, 1.28)
	_boucle(t, scene, &"margeniol", Vector3(14.1, -0.6, 1.4), 12.1, 7.0, 1.08)
	_image(t, scene, &"caisse", Vector3(-15.0, -0.64, 1.35), 3.45, 1.0, 4.25)
	_image(t, scene, &"chariot", Vector3(-19.0, -0.64, -0.15), 5.3, 0.7, 4.9)
	_image(t, scene, &"rideau", Vector3(-19.8, -0.7, -0.55), 17.5, 0.88, 7.5)
	_image(t, scene, &"rideau", Vector3(20.0, -0.7, -0.65), 17.5, 0.88, 7.5, true)

	t = 0.828
	var treteau := _scene(t, 26.0, 0.050)
	_socle(t, treteau, -0.7, Vector2(26.0, 7.4), 0.45)
	_carte(t, treteau, Vector3(0.0, 5.25, -2.57), Vector2(27.5, 12.8), &"blanc", 0.74, false, HALO)
	_boucle(t, treteau, &"vinaigre", Vector3(0.0, -0.5, 0.89), 12.8, 5.0, 0.88)
	_aplat(t, treteau, Vector3(0, -0.75, 3.85), Vector2(22.0, 0.27), 0.72)

	for p: Vector2 in [Vector2(0.686, 17), Vector2(0.754, -20), Vector2(0.888, 19), Vector2(0.972, 19)]:
		var accessoire := _scene(p.x, p.y, 0.047)
		_image(p.x, accessoire, &"clap", Vector3(0, -0.9, 0), 10.1 if p.x < 0.88 else 12.1)
	for p: Vector2 in [Vector2(0.704, -23), Vector2(0.791, 20), Vector2(0.929, -23), Vector2(0.969, -20)]:
		var accessoire := _scene(p.x, p.y, 0.049)
		_image(p.x, accessoire, &"bobines", Vector3(0, -0.95, 0), 12.1 if p.x < 0.90 else 15.7)


	for p: Vector2 in [Vector2(0.667, -22), Vector2(0.749, 21), Vector2(0.871, -22), Vector2(0.924, 24), Vector2(0.981, -19)]:
		var pose := _scene(p.x, p.y)
		_image(p.x, pose, &"echafaud", Vector3(2, -2.0, -3.2), 13.0, 0.85)
		_image(p.x, pose, &"camera", Vector3(-3.9, -1.0, 1.2), 6.5, 0.95)
		var sommet := pose * Vector3(3.2, 8.2, -3.1)
		_quadrilatere(p.x, [sommet + pose.basis.x * 0.4, sommet - pose.basis.x * 0.4,
			pose * Vector3(-14.3, -1.8, 2.4), pose * Vector3(0.9, -1.8, 2.4)],
			&"blanc", 0.8, false, FAISCEAU, Vector4(p.x * 10.0, 0, 0, 0))
		_cable(p.x, pose, Vector3(-4, 0.5, 1.0), Vector3(5, 5, -2.8))
	_enseigne(0.720, -16.0, &"silence", 11.0, 3.6, NEON)
	_enseigne(0.949, -16.1, &"cascades", 10.3, 3.4, NEON)


func _enseigne(t: float, cote: float, nom: StringName, largeur: float, hauteur: float, mode := ENCRE) -> void:
	var pose := _scene(t, cote)
	for x: float in [-1.0, 1.0]:
		_aplat(t, pose, Vector3(x * largeur * 0.36, 0.24, 0), Vector2(0.28, 4.6), 0.18)
	_image(t, pose, nom, Vector3(0, 1.45, 0.18), hauteur, 1.0, largeur, false, mode)


func _cable(t: float, pose: Transform3D, debut: Vector3, fin: Vector3) -> void:
	var a := debut
	for i in range(1, 9):
		var u := i / 8.0
		var b := debut.lerp(fin, u) - Vector3.UP * sin(u * PI) * 2.2
		_quadrilatere(t, [pose * (a + Vector3.UP * 0.13), pose * (b + Vector3.UP * 0.13),
			pose * b, pose * a], &"blanc", 0.15)
		a = b


func _toile(t: float, pose: Transform3D, largeur: float, hauteur: float, retour := false) -> void:
	_aplat(t, pose, Vector3(0, hauteur * 0.5 - 1.4, -0.12), Vector2(largeur, hauteur), 0.14)
	_image(t, pose, &"ville_pres", Vector3(0, -1.32, -0.08), hauteur - 1.5, 0.63, largeur - 0.28, retour, FACADE)
	var barre := pose.translated_local(Vector3(0, hauteur * 0.42, 0))
	barre = barre.rotated_local(Vector3.BACK, atan2(hauteur, largeur) * (-1.0 if retour else 1.0))
	_aplat(t, barre, Vector3.ZERO, Vector2(Vector2(largeur, hauteur).length() - 0.5, 0.43), 0.34)
	_aplat(t, pose, Vector3(0, hauteur - 1.45, 0.04), Vector2(largeur + 0.32, 0.24), 0.6)


func _nuage(t: float, cote: float, hauteur: float) -> void:
	var pose := _scene(t, cote)
	_image(t, pose, &"nuage", Vector3(0, hauteur, 0), 6.6, 0.89, 15.2)


func _scene(t: float, cote: float, avance := 0.037) -> Transform3D:
	var pose := _repere(t)
	pose.origin += pose.basis.x * cote
	var public := _repere(t - avance).origin - pose.origin
	public.y = 0.0
	pose.basis = Basis.looking_at(-public.normalized())
	return pose


func _socle(t: float, pose: Transform3D, hauteur: float, taille: Vector2, gris: float) -> void:
	var sol := pose.translated_local(Vector3(0, hauteur, 0)).rotated_local(Vector3.RIGHT, -PI * 0.5)
	_aplat(t, sol, Vector3.ZERO, taille, gris)
	_aplat(t, pose, Vector3(0, hauteur - 0.28, taille.y * 0.5), Vector2(taille.x, 0.54), gris * 0.55)


func _image(t: float, pose: Transform3D, nom: StringName, pied: Vector3, hauteur: float,
		gris := 1.0, largeur := 0.0, miroir := false, mode := ENCRE) -> void:
	var region: Rect2i = _regions[nom]
	var x := largeur if largeur > 0.0 else hauteur * region.size.aspect()
	_carte(t, pose, pied + Vector3(0, hauteur * 0.5, 0), Vector2(x, hauteur), nom, gris, miroir, mode)


func _boucle(t: float, pose: Transform3D, nom: StringName, pied: Vector3, hauteur: float,
		cadence: float, phase: float, mode := CEL) -> void:
	var region: Rect2i = _cels[nom]
	var pas := Vector2(region.size + Vector2i(4, 4)) / _atlas.get_size()
	_carte(t, pose, pied + Vector3.UP * hauteur * 0.5, Vector2(hauteur * region.size.aspect(), hauteur),
		nom, 1.0, false, mode, Vector4(pas.x, pas.y, cadence, phase))


func _aplat(t: float, pose: Transform3D, centre: Vector3, taille: Vector2, gris: float) -> void:
	_carte(t, pose, centre, taille, &"blanc", gris)


func _carte(t: float, pose: Transform3D, centre: Vector3, taille: Vector2, nom: StringName,
		gris: float, miroir := false, mode := ENCRE, animation := Vector4.ZERO) -> void:
	var demi := taille * 0.5
	var sommets := [pose * (centre + Vector3(-demi.x, demi.y, 0)), pose * (centre + Vector3(demi.x, demi.y, 0)),
		pose * (centre + Vector3(demi.x, -demi.y, 0)), pose * (centre + Vector3(-demi.x, -demi.y, 0))]
	_quadrilatere(t, sommets, nom, gris, miroir, mode, animation)


func _quadrilatere(t: float, sommets: Array, nom: StringName, gris: float, miroir := false,
		mode := ENCRE, animation := Vector4.ZERO) -> void:
	if t >= 0.0 and not is_equal_approx(t, POSITION_PORTIQUE) and not _hors_trajectoire(sommets):
		return
	# Un lot rassemble une courte portion de décor et partage un seul matériau.
	var lot := -1 if t < 0.0 else floori(t * _longueur / LONGUEUR_LOT)
	if not _lots.has(lot):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
		surface.set_custom_format(1, SurfaceTool.CUSTOM_RGB_FLOAT)
		_lots[lot] = [surface, Vector3.ZERO if lot < 0 else _repere((lot + 0.5) * LONGUEUR_LOT / _longueur).origin]
	var outil: SurfaceTool = _lots[lot][0]
	var origine: Vector3 = _lots[lot][1]
	var region: Rect2i
	var dimensions: Vector2
	if mode == ROULEAU:
		region = TAILLE_FENETRE
		dimensions = _pilote.get_size()
	elif mode == CEL or mode == PUBLIC or mode == RESULTAT:
		region = _cels[nom]
		dimensions = _atlas.get_size()
	else:
		region = _regions[nom]
		dimensions = _atlas.get_size()
	var a := (Vector2(region.position) + Vector2(0.5, 0.5)) / dimensions
	var b := (Vector2(region.end) - Vector2(0.5, 0.5)) / dimensions
	var u := [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]
	var coins := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	var centre: Vector3 = (sommets[0] + sommets[2]) * 0.5 - origine
	if miroir:
		u = [u[1], u[0], u[3], u[2]]
	for i in TRIANGLES:
		outil.set_uv(u[i])
		outil.set_uv2(coins[i])
		outil.set_color(Color(gris, float(mode) / 16.0, 0.0))
		outil.set_custom(0, Color(animation.x, animation.y, animation.z, animation.w))
		outil.set_custom(1, Color(centre.x, centre.y, centre.z))
		outil.add_vertex(sommets[i] - origine)

func _hors_trajectoire(sommets: Array) -> bool:
	var haut: Vector3 = sommets[0]
	var bas: Vector3 = sommets[3]
	# Les nappes et sols horizontaux sont sous la route.
	if absf(haut.y - bas.y) < 0.04:
		return true
	var droite: Vector3 = sommets[1]
	var a := Vector2(haut.x, haut.z)
	var b := Vector2(droite.x, droite.z)
	var centre := a.lerp(b, 0.5)
	var marge := 9.55
	var rayon := a.distance_to(centre) + marge
	for route in _controle_route:
		if route.y - 0.3 > maxf(haut.y, bas.y) or route.y + 6.5 < minf(haut.y, bas.y):
			continue
		var point := Vector2(route.x, route.z)
		if point.distance_squared_to(centre) > rayon * rayon:
			continue
		if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, a, b)) < marge * marge:
			return false
	return true


func _finaliser() -> void:
	for lot: int in _lots:
		var outil: SurfaceTool = _lots[lot][0]
		outil.index()
		var planches := MeshInstance3D.new()
		var fraction := lot * LONGUEUR_LOT / _longueur
		var secteur := 0 if fraction < LIMITE_NORD else (1 if fraction < LIMITE_REGIE else 2)
		planches.name = "Fond" if lot < 0 else "%s_%02d" % [NOMS_SECTEURS[secteur], lot]
		planches.mesh = outil.commit()
		planches.material_override = _matiere
		planches.position = _lots[lot][1]
		planches.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# La découpe du shader atteint zéro avant le seuil de culling du lot.
		planches.visibility_range_end = 385.0 if lot >= 0 else 0.0
		planches.extra_cull_margin = 5.0 if lot >= 0 else 0.0
		_fabrique.add_child(planches)
	_lots.clear()



func _reglages() -> void:
	var commandes := get_node_or_null("/root/Commandes")
	if not commandes:
		return
	var qualite: int = commandes.qualite
	var adaptation := _piste.get_parent().get_node_or_null("Qualite")
	if adaptation:
		qualite = adaptation.niveau
	if qualite == _qualite and commandes.particules == _particules:
		return
	_qualite = qualite
	_particules = commandes.particules
	_matiere.set_shader_parameter("allege", _qualite >= 2)
	_matiere.set_shader_parameter("particules", _particules)
	var ciel := _piste.get_node_or_null("Cyclorama") as MeshInstance3D
	if ciel:
		var mat := ciel.get_surface_override_material(0) as ShaderMaterial
		if not mat:
			mat = ciel.mesh.surface_get_material(0).duplicate() as ShaderMaterial
			ciel.set_surface_override_material(0, mat)
		mat.set_shader_parameter("allege", _qualite >= 2 or _particules >= 2)
	var route := _piste.get_node_or_null("Viaduc/Chaussée") as MeshInstance3D
	if route:
		(route.material_override as ShaderMaterial).set_shader_parameter("allege", _qualite >= 2)


func _reaction_public() -> void:
	var camera := get_viewport().get_camera_3d()
	var karts := _piste.get_parent().get_node_or_null("Karts")
	var visible := false
	if _qualite < 2 and camera and karts:
		for loge in _loges:
			var point := to_global(loge)
			if camera.global_position.distance_squared_to(point) < 70.0 * 70.0 and camera.is_position_in_frustum(point):
				visible = true
				break
	if not visible:
		if _public_actif:
			_matiere.set_shader_parameter("nombre_karts", 0)
			_public_actif = false
		return
	var nombre := 0
	for kart in karts.get_children():
		if kart is Kart and not kart.fantome and kart.is_visible_in_tree() and nombre < _positions_karts.size():
			_positions_karts[nombre] = kart.global_position
			nombre += 1
	_matiere.set_shader_parameter("positions_karts", _positions_karts)
	_matiere.set_shader_parameter("nombre_karts", nombre)
	_public_actif = nombre > 0
