@tool
extends Node3D

const DOSSIER := "res://modes/course/aleatoire/decor/"
const PILOTE := "res://assets/pilotes/aleatoire/pilote.png"
const TAILLE_FENETRE := Rect2(4, 4, 88, 59)
const NOMS_SECTEURS := ["Ville", "Lagune", "Regie"]
const LIMITE_NORD := 0.32
const LIMITE_REGIE := 0.65
const NIVEAU_ENCRE := -3.2
const LONGUEUR_LOT := 64.0
const POSITION_PORTIQUE := 0.051
const TRIANGLES := [0, 1, 2, 0, 2, 3]

var _piste: Path3D
var _longueur: float
var _sol_y: float
var _atlas: Texture2D
var _regions: Dictionary
var _matiere: ShaderMaterial
var _lots: Dictionary
var _fabrique: Node3D
var _pellicules: Array[Sprite3D]
var _marionnettes: Array[Sprite3D]
var _positions_fixes: Array[Vector3]
var _controle_route := PackedVector3Array()
var _tic: int
var _prevu := false


func _ready() -> void:
	# Le serveur et les bancs sans rendu ne chargent même pas les planches.
	if OS.has_feature("dedicated_server") or (DisplayServer.get_name() == "headless" and not Engine.is_editor_hint()):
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
	if not _atlas or not index:
		return
	_regions = index.get_script_constant_map()["REGIONS"]
	_matiere = ShaderMaterial.new()
	_matiere.shader = load(DOSSIER + "papier.gdshader") as Shader
	_matiere.set_shader_parameter("encre", _atlas)
	_fabrique = Node3D.new()
	_fabrique.name = "Planches"
	add_child(_fabrique)
	_lots.clear()
	_pellicules.clear()
	_marionnettes.clear()
	_positions_fixes.clear()
	_tic = 0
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
		minuterie.wait_time = 0.125
		minuterie.autostart = true
		minuterie.timeout.connect(_animer)
		_fabrique.add_child(minuterie)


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
	for fraction: float in [0.018, 0.065, 0.108, 0.155, 0.199, 0.242, 0.284, 0.313]:
		for cote: float in [-1.0, 1.0]:
			var fond := _scene(fraction, cote * 72.0)
			fond.origin.y = _sol_y + 0.02
			_image(fraction, fond, &"ville_loin", Vector3(-5, 0, 0), 26.0, 0.81, 92.0)
			var proche := _scene(fraction, cote * 43.0)
			_image(fraction, proche, &"ville_pres", Vector3(0, -6.0, 0), 15.0, 0.81, 43.0)
		if fraction < 0.30:
			_nuage(fraction, 43.0 if fraction < 0.13 else -59.0, 25.0 + fmod(fraction * 90.0, 6.0))

	var fraction := 0.179
	var pose := _scene(fraction, -31.0)
	_socle(fraction, pose, -0.75, Vector2(32.0, 12.0), 0.43)
	_image(fraction, pose, &"arbre", Vector3(1.0, -2.0, -4.1), 19.0, 1.0, 26.0)
	_image(fraction, pose, &"mur", Vector3(2.5, -0.9, 0), 5.0, 1.0, 17.5)
	_aplat(fraction, pose, Vector3(-12.0, 0.32, 0.53), Vector2(4.6, 2.15), 0.16)
	_image(fraction, pose, &"hmigo", Vector3(-12.0, 1.35, 0.54), 6.25, 1.0, 4.5)
	_image(fraction, pose, &"bras", Vector3(-6.9, 2.0, 0.56), 3.1, 1.0, 8.15)
	_image(fraction, pose, &"remy", Vector3(11.9, -0.75, 1.1), 7.5, 1.0, 7.3)

	for p: Vector2 in [Vector2(0.09, -18), Vector2(0.237, 17), Vector2(0.29, -23)]:
		var placard := _scene(p.x, p.y)
		_aplat(p.x, placard, Vector3(0, -0.4, -0.01), Vector2(0.85, 6.0), 0.16)
		_aplat(p.x, placard, Vector3(0, 2.4, 0), Vector2(6.7, 4.5), 0.9)
		_aplat(p.x, placard, Vector3(0, 2.4, 0.03), Vector2(6.05, 3.9), 0.2)
		_image(p.x, placard, &"faux_visage", Vector3(0, 0.74, 0.04), 3.34)


func _portique() -> void:
	var fraction := POSITION_PORTIQUE
	var pose := _repere(fraction)
	var noir := 0.105
	_aplat(fraction, pose, Vector3(0, 8.9, -0.03), Vector2(21.3, 4.45), noir)
	_aplat(fraction, pose, Vector3(0, 8.97, 0), Vector2(20.3, 3.9), 0.31)
	for bord: float in [-10.5, 10.5]:
		_aplat(fraction, pose, Vector3(bord, 4.96, -0.1), Vector2(3.0, 11.6), noir)
		_aplat(fraction, pose, Vector3(bord, 5, 0), Vector2(2.35, 10.6), 0.45)
		for rang in range(7):
			_aplat(fraction, pose, Vector3(bord, 1.0 + 1.1 * rang, 0.02), Vector2(1.4, 0.38), 0.16)
	_image(fraction, pose, &"portique", Vector3(0, 10.55, 0.14), 5.3, 1.0, 24.7)
	var pellicule := load(PILOTE) as Texture2D
	for i in range(3):
		var x := (i - 1) * 5.1
		_aplat(fraction, pose, Vector3(x, 8.95, 0.04), Vector2(4.95, 3.48), 0.86)
		_aplat(fraction, pose, Vector3(x, 8.95, 0.05), Vector2(4.49, 3.1), noir)
		var cadre := _mobile(pellicule, TAILLE_FENETRE, pose, Vector3(x, 8.95, 0.08), 3.04, 130.0)
		var vue := TAILLE_FENETRE
		vue.position.x += i * 2 * 96
		cadre.region_rect = vue
		_pellicules.append(cadre)


func _lagune() -> void:
	var dernier := _rive(LIMITE_NORD)
	for i in range(1, 73):
		var t := lerpf(LIMITE_NORD, LIMITE_REGIE, i / 72.0)
		var rive := _rive(t)
		_quadrilatere((t + lerpf(LIMITE_NORD, LIMITE_REGIE, (i - 1) / 72.0)) * 0.5,
			[dernier[0], rive[0], rive[1], dernier[1]], &"blanc", 0.08)
		dernier = rive
	for p: float in [0.34, 0.36, 0.384, 0.405, 0.434, 0.461, 0.485, 0.509, 0.534, 0.558, 0.585, 0.608, 0.629, 0.643]:
		for cote: float in [-1.0, 1.0]:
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

	var t := 0.446
	var rive := _scene(t, -25.0)
	rive.origin.y = NIVEAU_ENCRE + 0.88
	_socle(t, rive, 0.0, Vector2(26.0, 9.0), 0.62)
	_image(t, rive, &"googoo", Vector3(-5.9, 0, 0.45), 7.8, 1.0, 13.5)
	_image(t, rive, &"chariot", Vector3(5.15, 0, 0.1), 9.1, 0.98, 9.2)
	t = 0.487
	rive = _scene(t, 19.0)
	rive.origin.y = NIVEAU_ENCRE + 0.22
	_image(t, rive, &"carbo", Vector3.ZERO, 4.45, 1.0, 11.5)
	var vague := rive.translated_local(Vector3(9.5, 0, -3.0))
	_marionnette(vague, &"vague", Vector3(0, 2, 0), 4.1, 112.0, true)
	t = 0.523
	rive = _scene(t, -23.0)
	rive.origin.y = NIVEAU_ENCRE + 0.7
	_socle(t, rive, 0.0, Vector2(10.0, 8.0), 0.45)
	_image(t, rive, &"dj", Vector3.ZERO, 7.6, 0.92, 6.4)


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
			_image(t, ombre, &"ville_loin", Vector3.ZERO, 25.0, 0.51, 57.0)
			if (t < 0.774 or t > 0.84) and (t < 0.95 or cote < 0.0):
				var planche := _scene(t, 24.0 * cote)
				_toile(t, planche, 12.0, 13.5, cote > 0.0)
	_nuage(0.73, 47.0, 27.0)
	_toile(0.77, _scene(0.77, 21.0), 13.5, 11.0, true)

	var t := 0.817
	var scene := _scene(t, -36.0)
	_socle(t, scene, -0.67, Vector2(43.0, 14.0), 0.32)
	_aplat(t, scene, Vector3(0, 11.6, -4.9), Vector2(45.0, 27.6), 0.09)
	_aplat(t, scene, Vector3(0, 25.0, -4.65), Vector2(44.0, 0.63), 0.63)
	_marionnette(scene, &"arbre", Vector3(2.5, 10.4, -4.62), 25.0, 176.0)
	_image(t, scene, &"vinaigre", Vector3(-8.5, -0.64, 1.3), 7.25, 1.0, 13.0)
	_image(t, scene, &"margeniol", Vector3(13.2, -0.64, 0.8), 8.35, 1.0, 8.4)
	_image(t, scene, &"caisse", Vector3(-15.0, -0.64, 1.35), 3.45, 1.0, 4.25)
	_image(t, scene, &"chariot", Vector3(-19.0, -0.64, -0.15), 5.3, 0.7, 4.9)
	_image(t, scene, &"rideau", Vector3(-19.8, -0.7, -0.55), 17.5, 0.88, 7.5)
	_image(t, scene, &"rideau", Vector3(20.0, -0.7, -0.65), 17.5, 0.88, 7.5, true)


func _toile(t: float, pose: Transform3D, largeur: float, hauteur: float, retour := false) -> void:
	_aplat(t, pose, Vector3(0, hauteur * 0.5 - 1.4, -0.12), Vector2(largeur, hauteur), 0.14)
	_image(t, pose, &"ville_pres", Vector3(0, -1.32, -0.08), hauteur - 1.5, 0.63, largeur - 0.28, retour)
	var barre := pose.translated_local(Vector3(0, hauteur * 0.42, 0))
	barre = barre.rotated_local(Vector3.BACK, atan2(hauteur, largeur) * (-1.0 if retour else 1.0))
	_aplat(t, barre, Vector3.ZERO, Vector2(Vector2(largeur, hauteur).length() - 0.5, 0.43), 0.34)
	_aplat(t, pose, Vector3(0, hauteur - 1.45, 0.04), Vector2(largeur + 0.32, 0.24), 0.6)


func _nuage(t: float, cote: float, hauteur: float) -> void:
	var pose := _scene(t, cote)
	_image(t, pose, &"nuage", Vector3(0, hauteur, 0), 6.6, 0.89, 15.2)


func _scene(t: float, cote: float) -> Transform3D:
	var pose := _repere(t)
	pose.origin += pose.basis.x * cote
	var public := _repere(t - 0.037).origin - pose.origin
	public.y = 0.0
	pose.basis = Basis.looking_at(-public.normalized())
	return pose


func _socle(t: float, pose: Transform3D, hauteur: float, taille: Vector2, gris: float) -> void:
	var sol := pose.translated_local(Vector3(0, hauteur, 0)).rotated_local(Vector3.RIGHT, -PI * 0.5)
	_aplat(t, sol, Vector3.ZERO, taille, gris)
	_aplat(t, pose, Vector3(0, hauteur - 0.28, taille.y * 0.5), Vector2(taille.x, 0.54), gris * 0.55)


func _image(t: float, pose: Transform3D, nom: StringName, pied: Vector3, hauteur: float, gris := 1.0, largeur := 0.0, miroir := false) -> void:
	var region: Rect2i = _regions[nom]
	var x := largeur if largeur > 0.0 else hauteur * region.size.aspect()
	_carte(t, pose, pied + Vector3(0, hauteur * 0.5, 0), Vector2(x, hauteur), nom, gris, miroir)


func _aplat(t: float, pose: Transform3D, centre: Vector3, taille: Vector2, gris: float) -> void:
	_carte(t, pose, centre, taille, &"blanc", gris)


func _carte(t: float, pose: Transform3D, centre: Vector3, taille: Vector2, nom: StringName, gris: float, miroir := false) -> void:
	var demi := taille * 0.5
	var sommets := [pose * (centre + Vector3(-demi.x, demi.y, 0)), pose * (centre + Vector3(demi.x, demi.y, 0)),
		pose * (centre + Vector3(demi.x, -demi.y, 0)), pose * (centre + Vector3(-demi.x, -demi.y, 0))]
	_quadrilatere(t, sommets, nom, gris, miroir)


func _quadrilatere(t: float, sommets: Array, nom: StringName, gris: float, miroir := false) -> void:
	if t >= 0.0 and not is_equal_approx(t, POSITION_PORTIQUE) and not _hors_trajectoire(sommets):
		return
	# Un lot rassemble une courte portion de décor et partage un seul atlas.
	var lot := -1 if t < 0.0 else floori(t * _longueur / LONGUEUR_LOT)
	if not _lots.has(lot):
		var outil := SurfaceTool.new()
		outil.begin(Mesh.PRIMITIVE_TRIANGLES)
		_lots[lot] = [outil, Vector3.ZERO if lot < 0 else _repere((lot + 0.5) * LONGUEUR_LOT / _longueur).origin]
	var outil: SurfaceTool = _lots[lot][0]
	var origine: Vector3 = _lots[lot][1]
	var region: Rect2i = _regions[nom]
	var dimensions := _atlas.get_size()
	var a := (Vector2(region.position) + Vector2(0.5, 0.5)) / dimensions
	var b := (Vector2(region.end) - Vector2(0.5, 0.5)) / dimensions
	var u := [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]
	if miroir:
		u = [u[1], u[0], u[3], u[2]]
	for i in TRIANGLES:
		outil.set_uv(u[i])
		outil.set_color(Color(gris, gris, gris))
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
		planches.visibility_range_end = 198.0 if lot >= 0 else 0.0
		_fabrique.add_child(planches)
	_lots.clear()


func _mobile(texture: Texture2D, region: Rect2, pose: Transform3D, centre: Vector3, hauteur: float, distance_vue: float) -> Sprite3D:
	var carte := Sprite3D.new()
	carte.texture = texture
	carte.region_enabled = true
	carte.region_rect = region
	carte.pixel_size = hauteur / region.size.y
	carte.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	carte.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	carte.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	carte.visibility_range_end = distance_vue
	carte.transform = pose.translated_local(centre)
	_fabrique.add_child(carte)
	return carte


func _marionnette(pose: Transform3D, nom: StringName, centre: Vector3, hauteur: float, distance_vue: float, miroir := false) -> void:
	var carte := _mobile(_atlas, Rect2(_regions[nom]), pose, centre, hauteur, distance_vue)
	carte.flip_h = miroir
	_marionnettes.append(carte)
	_positions_fixes.append(carte.position)


func _animer() -> void:
	_tic = (_tic + 1) % 192
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	for i in range(_pellicules.size()):
		var carte := _pellicules[i]
		if camera.global_position.distance_squared_to(carte.global_position) < 130.0 * 130.0:
			var region := TAILLE_FENETRE
			region.position.x += ((_tic + 2 * i) % 8) * 96
			carte.region_rect = region
	for i in range(_marionnettes.size()):
		var carte := _marionnettes[i]
		if camera.global_position.distance_squared_to(carte.global_position) < 176.0 * 176.0:
			var hauteur := (0.32 if i == 0 else 1.15) * sin(TAU * _tic / (24.0 if i == 0 else 96.0))
			carte.position = _positions_fixes[i] + Vector3.UP * hauteur
