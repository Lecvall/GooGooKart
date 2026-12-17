@tool
extends StaticBody3D
## Le tracé, les supports, les repères et les collisions partagent les mêmes
## sections. Aucune animation ni recherche du point le plus proche par image.

const TURBO := preload("res://modes/course/plaque_turbo.tscn")
const ASPHALTE := preload("res://modes/course/aleatoire/asphalte.gdshader")

## Signe = côté de la piste, valeur absolue = fraction du tour.
@export var ilots := PackedFloat32Array([0.369, -0.56, 0.705, 0.875]):
	set(valeur):
		ilots = valeur
		_planifier()
## Fraction du tour et décalage latéral en mètres. Laisser la file centrale
## aux rampes d'aura sur les deux premières plaques.
@export var plaques := PackedVector2Array([Vector2(0.23, -4.1), Vector2(0.457, 4.1), Vector2(0.96, 0)]):
	set(valeur):
		plaques = valeur
		_planifier()

var piste: Path3D
var longueur: float
var rive: float
var sol := PackedVector3Array()
var facettes := SurfaceTool.new()

func _ready() -> void:
	piste = get_parent()
	piste.reperes_generes.connect(_construire)

func _planifier() -> void:
	if is_node_ready():
		piste._planifier()

func _construire() -> void:
	for enfant in get_children():
		if not enfant.owner:
			enfant.free()
	if not piste.curve or piste.curve.get_baked_length() < 3.0:
		return
	longueur = piste.curve.get_baked_length()
	rive = piste.largeur * 0.5
	piste.genere.visible = Engine.is_editor_hint()
	sol.clear()
	facettes.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ruban()
	_signaler()
	for reglage in ilots:
		_ilot(longueur * absf(reglage), signf(reglage))
	for reglage in plaques:
		var plaque := TURBO.instantiate()
		plaque.transform = piste.repere(reglage.x * longueur).translated_local(Vector3(reglage.y, 0.014, 0))
		add_child(plaque)
	var forme := ConcavePolygonShape3D.new()
	forme.set_faces(sol)
	var collision := CollisionShape3D.new()
	collision.shape = forme
	collision.name = "SolEtGlissieres"
	add_child(collision)
	sol.clear()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_afficher("Balises", facettes, mat)
	facettes.clear()

func _afficher(nom: String, surface: SurfaceTool, mat: Material) -> void:
	var vue := MeshInstance3D.new()
	vue.name = nom
	vue.mesh = surface.commit()
	vue.material_override = mat
	vue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(vue)

func _asphalte() -> ShaderMaterial:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 781
	var pixels := PackedByteArray()
	pixels.resize(128 * 128)
	for i in pixels.size():
		pixels[i] = hasard.randi() % 256
	var grain := Image.create_from_data(128, 128, false, Image.FORMAT_R8, pixels)
	grain.generate_mipmaps()
	var mat := ShaderMaterial.new()
	mat.shader = ASPHALTE
	mat.set_shader_parameter("grain", ImageTexture.create_from_image(grain))
	mat.set_shader_parameter("rive", rive)
	mat.set_shader_parameter("tour", longueur)
	return mat

func _ruban() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := maxi(6, 2 * ceili(longueur / 4.8))
	var a: Transform3D = piste.repere(0)
	for i in n + 1:
		var d := longueur * i / n
		var b: Transform3D = piste.repere(d)
		var x := Vector3.RIGHT * rive
		# La bande et le sol Jolt sont fendus selon la même diagonale.
		for cote in [1, -1]:
			surface.set_uv(Vector2(cote * rive, d))
			surface.add_vertex(b * (x * cote))
		if i % 8 == 0 and i < n:
			_pile(b)
		if i > 0:
			_collision(a * -x, b * -x, b * x, a * x)
			_bordure(a, b, -1, i % 2 == 0)
			_bordure(a, b, 1, i % 2 == 0)
		a = b
	_afficher("Chaussée", surface, _asphalte())
	for i in piste.grille.size():
		var depart: Transform3D = piste.grille[i].transform.translated_local(Vector3(0, -0.134, 0.92))
		_boite(depart, Vector3(2.42, 0.01, 0.16), 0.94)
		for cote in [-1, 1]:
			_boite(depart.translated_local(Vector3(cote * 1.15, 0, -0.44)), Vector3(0.12, 0.01, 0.72), 0.94)

func _bordure(a: Transform3D, b: Transform3D, sens: int, blanc: bool) -> void:
	var p := Vector3(rive * sens, 0, 0)
	var q := p + Vector3.UP * 0.52
	var r := q + Vector3(0.075 * sens, 0.075, 0)
	var s := p + Vector3(0.7 * sens, 0.595, 0)
	var t := s + Vector3.DOWN * 0.595
	var u := t + Vector3.DOWN * 0.83
	_face(a*p, b*p, b*q, a*q, 0.77 if blanc else 0.065)
	_face(a*q, b*q, b*r, a*r, 1.0 if blanc else 0.30)
	_face(a*r, b*r, b*s, a*s, 0.97 if blanc else 0.16)
	_face(a*s, b*s, b*t, a*t, 0.67 if blanc else 0.045)
	_face(a*t, b*t, b*u, a*u, 0.22)
	_face(a*u, b*u, b.origin + Vector3.DOWN, a.origin + Vector3.DOWN, 0.095)
	if sens > 0:
		_collision(a*p, b*p, b*q, a*q)
		_collision(a*q, b*q, b*s, a*s)
	else:
		_collision(b*p, a*p, a*q, b*q)
		_collision(b*q, a*q, a*s, b*s)

func _pile(pose: Transform3D) -> void:
	var base := Transform3D(Basis.looking_at(-pose.basis.z.slide(Vector3.UP).normalized()), pose.origin)
	_boite(base.translated_local(Vector3.DOWN * 1.15), Vector3(rive * 1.7, 0.95, 2.2), 0.29)
	_boite(base.translated_local(Vector3.DOWN * 1.95), Vector3(rive, 0.68, 2.15), 0.19)
	_boite(base.translated_local(Vector3.DOWN * 19.2), Vector3(3.2, 34, 1.95), 0.39)

func _signaler() -> void:
	# La tangente suivante décide du sens et du côté extérieur. Une zone
	# presque rectiligne ne reçoit pas de panneau, même entre deux S.
	var n := maxi(1, roundi(longueur / 18.0))
	for i in n:
		var d := longueur * (i + 0.5) / n
		# Laisser une fenêtre sur le mur et le chariot de déménagement.
		var t := d / longueur
		if (t > 0.153 and t < 0.171) or (t > 0.408 and t < 0.425):
			continue
		var avant: Transform3D = piste.repere(d - 8)
		var apres: Transform3D = piste.repere(d + 8)
		var courbure := -apres.basis.z.dot(avant.basis.x)
		if absf(courbure) < 0.17:
			continue
		var sens := signf(courbure)
		var p: Transform3D = piste.repere(d)
		p.origin += p.basis.x * (-sens * (rive + 1.4))
		p.basis = Basis.looking_at(-p.basis.z.slide(Vector3.UP).normalized()).rotated(Vector3.UP, sens * 0.39)
		_boite(p, Vector3(0.28, 2.45, 0.28), 0.22)
		p.origin += Vector3.UP * 1.62
		_boite(p, Vector3(3.42, 1.52, 0.22), 0.08)
		_boite(p.translated_local(Vector3.BACK * 0.12), Vector3(3.26, 1.36, 0.04), 0.98)
		_boite(p.translated_local(Vector3.BACK * 0.15), Vector3(3.10, 1.20, 0.04), 0.035)
		for j in [-1, 0, 1]:
			var x: float = 0.89 * j - sens * 0.42
			var a := p * Vector3(x, 0.49, 0.19)
			var b := p * Vector3(x + sens * 0.44, 0, 0.19)
			var c := p * Vector3(x, -0.49, 0.19)
			var epaisseur := p.basis.x * (0.41 * sens)
			_face(a, a+epaisseur, b+epaisseur, b, 1.0)
			_face(b, b+epaisseur, c+epaisseur, c, 1.0)

func _ilot(d: float, sens: float) -> void:
	# La bordure se prolonge en musoir zébré, avec deux pans coupés
	# pour dévier les karts qui mordent sur l'intérieur du virage.
	var a: Transform3D = piste.repere(d - 8)
	var p := Vector3((rive - 0.2) * sens, -0.03, 0)
	var toit := Vector3.UP * 1.06
	var dos := Vector3((rive + 0.16) * sens, 0, 0)
	for i in 4:
		var b: Transform3D = piste.repere(d - 4 + 4 * i)
		var q := Vector3((rive - (0.2 if i == 3 else 2.15)) * sens, -0.03, 0)
		var bas_a := a*p
		var bas_b := b*q
		var haut_a := bas_a + toit
		var haut_b := bas_b + toit
		_face(bas_a, bas_b, haut_b, haut_a, 0.045)
		for bande in 3:
			var t := bande / 3.0
			var decalage := a.basis.x * (-0.016 * sens)
			_face(bas_a.lerp(bas_b, t) + decalage, bas_a.lerp(bas_b, t + 0.155) + decalage,
				haut_a.lerp(haut_b, t + 0.31) + decalage, haut_a.lerp(haut_b, t + 0.155) + decalage, 0.98)
		var arriere_a := a*dos + toit
		var arriere_b := b*dos + toit
		_face(haut_a, haut_b, arriere_b, arriere_a, 0.48)
		_face(a*dos, b*dos, arriere_b, arriere_a, 0.17)
		if i == 0:
			_face(bas_a, haut_a, arriere_a, a*dos, 0.54)
		if i == 3:
			_face(bas_b, haut_b, arriere_b, b*dos, 0.54)
		if sens > 0:
			_collision(bas_a, bas_b, haut_b, haut_a)
			_collision(haut_a, haut_b, arriere_b, arriere_a)
		else:
			_collision(bas_b, bas_a, haut_a, haut_b)
			_collision(haut_b, haut_a, arriere_a, arriere_b)
		a = b
		p = q

func _collision(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	sol.append_array([a, b, c, c, d, a])

func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, gris: float) -> void:
	facettes.set_color(Color(gris, gris, gris))
	facettes.add_vertex(a)
	facettes.add_vertex(b)
	facettes.add_vertex(c)
	facettes.add_vertex(c)
	facettes.add_vertex(d)
	facettes.add_vertex(a)

func _boite(pose: Transform3D, taille: Vector3, gris: float) -> void:
	var x := pose.basis.x * (taille.x * 0.5)
	var y := pose.basis.y * (taille.y * 0.5)
	var z := pose.basis.z * (taille.z * 0.5)
	var o := pose.origin
	for cote in [-1, 1]:
		var a: Vector3 = o + x * cote
		var b: Vector3 = o + y * cote
		var c: Vector3 = o + z * cote
		_face(a-y-z, a-y+z, a+y+z, a+y-z, gris * 0.67)
		_face(b-x-z, b-x+z, b+x+z, b+x-z, gris if cote == 1 else gris * 0.35)
		_face(c-x-y, c-x+y, c+x+y, c+x-y, gris)
