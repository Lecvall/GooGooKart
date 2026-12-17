## Opacité locale à la vue courante, sans masquer le nœud ni modifier sa physique.
## GeometryInstance3D.transparency est ignoré en Compatibility : les matériaux
## du fantôme sont dupliqués pour un alpha réel, aussi sur WebGL et les sprites.
extends RefCounted

const OPACITE_LOIN := 0.78
const OPACITE_PROCHE := 0.045
var opacite := OPACITE_LOIN
var opacite_loin := OPACITE_LOIN
var _surfaces: Array[Dictionary] = []
var _materiaux: Array[Dictionary] = []
var _sprites: Array[Dictionary] = []


func configurer(modele: Node3D) -> void:
	_surfaces.clear()
	_materiaux.clear()
	_sprites.clear()
	var cache := {}
	for mi: MeshInstance3D in modele.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		# L'opacité est entièrement gérée ici, y compris en Forward+.
		mi.transparency = 0.0
		var surfaces := [-1] if mi.material_override != null else range(mi.mesh.get_surface_count())
		for surface: int in surfaces:
			var original: Material = mi.material_override if surface == -1 else mi.get_active_material(surface)
			if original == null:
				continue
			if not cache.has(original):
				var copie := original.duplicate() as Material
				if copie is BaseMaterial3D:
					copie.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					copie.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
					cache[original] = copie
					_materiaux.append({"copie": copie, "alpha": original.albedo_color.a})
				elif copie is ShaderMaterial and copie.get_shader_parameter("opacite_fantome") != null:
					cache[original] = copie
					_materiaux.append({"copie": copie, "alpha": 1.0})
				else:
					# Les modèles actuels n'ont pas d'autre ShaderMaterial spatial.
					continue
			_surfaces.append({"noeud": mi, "surface": surface, "original": original})
			if surface == -1:
				mi.material_override = cache[original]
			else:
				mi.set_surface_override_material(surface, cache[original])
	for sprite: Sprite3D in modele.find_children("*", "Sprite3D", true, false):
		_sprites.append({"noeud": sprite, "original": sprite.modulate})
	_appliquer()


## Restaure les sources avant une recoloration pour ne jamais cumuler les alphas.
func restaurer() -> void:
	for e in _surfaces:
		if not is_instance_valid(e.noeud):
			continue
		if e.surface == -1:
			e.noeud.material_override = e.original
		else:
			e.noeud.set_surface_override_material(e.surface, e.original)
	for e in _sprites:
		if is_instance_valid(e.noeud):
			e.noeud.modulate = e.original


func actualiser(kart: Kart, delta: float) -> void:
	var cible := opacite_loin
	var camera := kart.get_viewport().get_camera_3d() as KartCamera
	if camera != null and is_instance_valid(camera.cible) and not camera.cible.fantome:
		var joueur := camera.cible
		var centre := kart.get_global_transform_interpolated().origin + kart.global_basis.y * 0.7
		var regard := joueur.get_global_transform_interpolated().origin + joueur.global_basis.y * 0.7
		# Même départ : faible alpha pour garder le joueur lisible sous les fantômes.
		var distance := centre.distance_to(regard)
		var proximite := smoothstep(0.8, 3.2, distance)
		cible = lerpf(OPACITE_PROCHE, opacite_loin, proximite)
		# Un fantôme derrière le joueur peut aussi couper l'axe de sa caméra.
		var axe := regard - camera.global_position
		var longueur := axe.length_squared()
		if longueur > 0.01:
			var t := (centre - camera.global_position).dot(axe) / longueur
			if t > 0.0 and t < 1.0:
				var ecart := centre.distance_to(camera.global_position + axe * t)
				cible = minf(cible, lerpf(OPACITE_PROCHE, opacite_loin, smoothstep(0.65, 1.45, ecart)))
		var distance_camera := centre.distance_to(camera.global_position)
		cible = minf(cible, lerpf(OPACITE_PROCHE, opacite_loin, smoothstep(0.7, 1.8, distance_camera)))
	# L'entrée dans l'axe est immédiate ; le retour reste doux et toujours réversible.
	var suivante := cible if cible < opacite else lerpf(opacite, cible, 1.0 - exp(-10.0 * delta))
	if absf(suivante - cible) < 0.001:
		suivante = cible
	if not is_equal_approx(opacite, suivante):
		opacite = suivante
		_appliquer()


func _appliquer() -> void:
	for e in _materiaux:
		var mat: Material = e.copie
		if mat is BaseMaterial3D:
			var teinte: Color = mat.albedo_color
			teinte.a = e.alpha * opacite
			mat.albedo_color = teinte
		else:
			mat.set_shader_parameter("opacite_fantome", opacite)
	for e in _sprites:
		if is_instance_valid(e.noeud):
			var teinte: Color = e.original
			teinte.a *= opacite
			e.noeud.modulate = teinte
