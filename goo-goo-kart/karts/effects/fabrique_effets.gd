## Particules par défaut des karts, construites en code. Pour un style différent, donner
## une scène (racine GPUParticles3D) dans les exports de KartEffets : elle remplace celle-ci.
class_name FabriqueEffets

# Les dégradés, courbes et quads restent identiques pour tous les karts.
# _ajouter duplique le matériau de simulation avant les réglages individuels.
static var _ressources := {}


static func etincelles() -> GPUParticles3D:
	var p := _particules(28, 0.32, false)
	if _ressources.has("etincelles"):
		p.process_material = _ressources["etincelles"][0]
		p.draw_pass_1 = _ressources["etincelles"][1]
		return p
	var m := ParticleProcessMaterial.new()
	p.process_material = m
	m.direction = Vector3(0, 1, 1.2)
	m.spread = 40.0
	m.initial_velocity_min = 3.0
	m.initial_velocity_max = 6.5
	m.gravity = Vector3(0, -14, 0)
	m.scale_min = 0.5
	m.scale_max = 1.0
	m.color_ramp = _degrade([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)], [0.0, 0.6, 1.0])
	m.scale_curve = _courbe([Vector2(0, 1), Vector2(1, 0.2)])
	p.draw_pass_1 = _quad(0.12, false)
	_ressources["etincelles"] = [m, p.draw_pass_1]
	return p


static func flamme() -> GPUParticles3D:
	var p := _particules(22, 0.2, true)
	if _ressources.has("flamme"):
		p.process_material = _ressources["flamme"][0]
		p.draw_pass_1 = _ressources["flamme"][1]
		return p
	var m := ParticleProcessMaterial.new()
	p.process_material = m
	m.direction = Vector3(0, 0.15, 1)
	m.spread = 10.0
	m.initial_velocity_min = 4.0
	m.initial_velocity_max = 7.0
	m.gravity = Vector3.ZERO
	m.scale_min = 0.8
	m.scale_max = 1.3
	m.color_ramp = _degrade([Color("fff6b0"), Color("ffae2b"), Color("ff3d1f", 0.8), Color("ff3d1f", 0.0)],
			[0.0, 0.3, 0.7, 1.0])
	m.scale_curve = _courbe([Vector2(0, 1), Vector2(1, 0.15)])
	p.draw_pass_1 = _quad(0.38, true)
	_ressources["flamme"] = [m, p.draw_pass_1]
	return p


static func poussiere() -> GPUParticles3D:
	var p := _particules(36, 0.7, false)
	if _ressources.has("poussiere"):
		p.process_material = _ressources["poussiere"][0]
		p.draw_pass_1 = _ressources["poussiere"][1]
		return p
	var m := ParticleProcessMaterial.new()
	p.process_material = m
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.12
	m.direction = Vector3(0, 1, 0.6)
	m.spread = 45.0
	m.initial_velocity_min = 0.6
	m.initial_velocity_max = 1.8
	m.gravity = Vector3(0, 0.6, 0)
	m.damping_min = 1.0
	m.damping_max = 2.0
	m.scale_min = 0.6
	m.scale_max = 1.1
	m.color = Color(0.85, 0.85, 0.85)
	m.color_ramp = _degrade([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)], [0.0, 1.0])
	m.scale_curve = _courbe([Vector2(0, 0.4), Vector2(1, 1.4)])
	p.draw_pass_1 = _quad(0.45, false)
	_ressources["poussiere"] = [m, p.draw_pass_1]
	return p


static func _particules(nombre: int, duree: float, local: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = nombre
	p.lifetime = duree
	p.local_coords = local
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 6, 8))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func _quad(taille: float, additif: bool) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(taille, taille)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additif:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = _rond()
	q.material = mat
	return q


static func _rond() -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 32
	t.height = 32
	t.gradient = _degrade([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)], [0.0, 0.5, 1.0]).gradient
	return t


static func _degrade(couleurs: Array[Color], positions: Array[float]) -> GradientTexture1D:
	var g := Gradient.new()
	g.colors = PackedColorArray(couleurs)
	g.offsets = PackedFloat32Array(positions)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


static func _courbe(points: Array[Vector2]) -> CurveTexture:
	var c := Curve.new()
	for pt in points:
		c.add_point(pt)
	var t := CurveTexture.new()
	t.curve = c
	return t
