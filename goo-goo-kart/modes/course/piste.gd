@tool
extends Path3D

signal reperes_generes

@export_range(5, 200) var espacement := 24.0:
	set(valeur):
		espacement = valeur
		_planifier()
@export_range(4, 40) var largeur := 12.0:
	set(valeur):
		largeur = valeur
		_planifier()
## Distance supplémentaire tolérée hors chaussée, sans élargir les portes ni la grille.
@export_range(0, 10) var marge_replacement := 0.0
@export var rangees := PackedFloat32Array([0.25, 0.75]):
	set(valeur):
		rangees = valeur
		_planifier()
@export_range(1, 99) var tours := 3
@export_range(0, 40, 0.1, "suffix:m") var recul_grille := 2.5:
	set(valeur):
		recul_grille = valeur
		_planifier()
@export_range(1, 10, 0.1, "suffix:m") var pas_grille := 2.2:
	set(valeur):
		pas_grille = valeur
		_planifier()
## Ancrages facultatifs sur le tracé, après la ligne d'arrivée.
@export var ancrages_portes := PackedVector3Array():
	set(valeur):
		ancrages_portes = valeur
		_planifier()
@export var gravite_piste := false:
	set(valeur):
		gravite_piste = valeur
		_planifier()
@export_tool_button("Régénérer les repères") var regeneration := generer
@export_tool_button("Afficher / masquer les collisions") var apercu := _voir_collisions
var _volumes: Array[MeshInstance3D] = []
var portes: Array[Marker3D] = []
var grille: Array[Marker3D] = []
var distances := PackedFloat32Array()
var genere: Node3D
var prevu := false
var _points_bakes := PackedVector3Array()
var _distances_bakees := PackedFloat32Array()

func _ready() -> void:
	curve_changed.connect(_planifier)
	generer()

func _planifier() -> void:
	if is_node_ready() and not prevu:
		prevu = true
		generer.call_deferred()

func repere(distance: float) -> Transform3D:
	var longueur := curve.get_baked_length()
	var d := fposmod(distance, longueur)
	if gravite_piste and curve.up_vector_enabled:
		var tangente := curve.sample_baked(fposmod(d + 0.1, longueur), true) - curve.sample_baked(fposmod(d - 0.1, longueur), true)
		var normale := curve.sample_baked_up_vector(d, true)
		return Transform3D(Basis.looking_at(tangente.normalized(), normale), curve.sample_baked(d))
	var avant := curve.sample_baked(fposmod(d + 0.1, longueur)) - curve.sample_baked(fposmod(d - 0.1, longueur))
	return Transform3D(Basis.looking_at(avant.normalized()), curve.sample_baked(d))

func distance_depart(place: int) -> float:
	return -recul_grille - place * pas_grille

# L’aperçu est enfant de la pièce et n’est jamais enregistré.
func _voir_collisions() -> void:
	if not _volumes.is_empty():
		for volume in _volumes:
			if is_instance_valid(volume):
				volume.queue_free()
		_volumes.clear()
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(Color.GREEN_YELLOW, .55)
	for objet in find_children("*", "Node3D", true, false):
		var forme: Shape3D
		if objet is CollisionShape3D and not objet.disabled:
			forme = objet.shape
		elif objet.has_method("faces_collision"):
			var faces: PackedVector3Array = objet.faces_collision()
			if not faces.is_empty():
				forme = ConcavePolygonShape3D.new()
				forme.set_faces(faces)
		if forme:
			var volume := MeshInstance3D.new()
			volume.name = "ApercuCollisions"
			volume.mesh = forme.get_debug_mesh()
			volume.material_override = mat
			objet.add_child(volume)
			_volumes.append(volume)

## Projette sur la portion joignable depuis l'abscisse précédente, raccord compris.
func abscisse_locale(position_locale: Vector3, origine: float, rayon: float) -> float:
	var longueur := curve.get_baked_length()
	var debut := origine - rayon
	var fin := origine + rayon
	var debut_bake := fposmod(debut, longueur)
	var segment := clampi(_distances_bakees.bsearch(debut_bake) - 1, 0, _points_bakes.size() - 2)
	var depart := debut - debut_bake + _distances_bakees[segment]
	var meilleur := origine
	var ecart_min := INF
	while depart < fin:
		var a := _points_bakes[segment]
		var vecteur := _points_bakes[segment + 1] - a
		var taille := _distances_bakees[segment + 1] - _distances_bakees[segment]
		if taille > 0.0:
			var bas := clampf((debut - depart) / taille, 0.0, 1.0)
			var haut := minf((fin - depart) / taille, 1.0)
			var fraction := clampf((position_locale - a).dot(vecteur) / vecteur.length_squared(), bas, haut)
			var ecart := position_locale.distance_squared_to(a + vecteur * fraction)
			if ecart < ecart_min:
				ecart_min = ecart
				meilleur = depart + taille * fraction
		depart += taille
		segment = (segment + 1) % (_points_bakes.size() - 1)
	return fposmod(meilleur, longueur)

func marque(nom: String, pose: Transform3D, groupe := "") -> Marker3D:
	var point := Marker3D.new()
	point.name = nom
	point.transform = pose
	genere.add_child(point)
	if groupe:
		point.add_to_group(groupe)
	return point

func generer() -> void:
	prevu = false
	if genere:
		genere.free()
	genere = Node3D.new()
	genere.name = "Reperes"
	add_child(genere)
	portes.clear()
	grille.clear()
	distances.clear()
	_points_bakes.clear()
	_distances_bakees.clear()
	if curve and curve.point_count >= 3 and curve.get_baked_length() > 2:
		if gravite_piste:
			_points_bakes = curve.get_baked_points()
			_distances_bakees.resize(_points_bakes.size())
			var cumul := 0.0
			for i in range(1, _points_bakes.size()):
				cumul += _points_bakes[i - 1].distance_to(_points_bakes[i])
				_distances_bakees[i] = cumul
		var longueur := curve.get_baked_length()
		var nombre := ancrages_portes.size() + 1 if not ancrages_portes.is_empty() else maxi(2, ceili(longueur / espacement))
		for i in nombre:
			var d := longueur * i / nombre
			if i > 0 and not ancrages_portes.is_empty():
				d = curve.get_closest_offset(ancrages_portes[i - 1])
			distances.append(d)
			var point := marque("Arrivee" if i == 0 else "Checkpoint%d" % i, repere(d))
			portes.append(point)
			peindre(point, Vector3(largeur, 0.05, 0.65 if i == 0 else 0.15), Color.WHITE if i == 0 else Color.GOLD)
		for i in 8:
			var pose := repere(distance_depart(i))
			pose = pose.translated_local(Vector3((-1 if i % 2 == 0 else 1) * largeur * 0.23, 0.15, 0))
			var place := marque("Depart%d" % i, pose, "points_reapparition")
			grille.append(place)
			peindre(place, Vector3(2.0,0.04,0.18),Color.LIGHT_GRAY,Vector3(0,-0.14,0.9))
		for i in rangees.size():
			for j in 3:
				marque("Cube%d_%d" % [i,j], repere(longueur * rangees[i]).translated_local(
					Vector3((j-1)*largeur*0.25,0.5,0)), "points_cubes")
	reperes_generes.emit()
	update_configuration_warnings()

func peindre(point: Marker3D, taille: Vector3, teinte: Color, decalage := Vector3.ZERO) -> void:
	var ligne := MeshInstance3D.new()
	var boite := BoxMesh.new()
	boite.size = taille
	var couleur := StandardMaterial3D.new()
	couleur.albedo_color = teinte
	boite.material = couleur
	ligne.mesh = boite
	ligne.position = decalage
	point.add_child(ligne)

func _get_configuration_warnings() -> PackedStringArray:
	var erreurs := PackedStringArray()
	if not curve or not curve.closed or curve.point_count < 3:
		erreurs.append("Fermez le tracé et placez au moins trois points.")
	if gravite_piste and curve and not curve.up_vector_enabled:
		erreurs.append("Activez les vecteurs verticaux de la courbe pour la gravité de piste.")
	if not curve or portes.is_empty() or portes[0].name != &"Arrivee" or not portes[0].position.is_equal_approx(curve.sample_baked(0)):
		erreurs.append("La ligne d’arrivée manque.")
	if grille.size() != 8:
		erreurs.append("Huit places de départ sont nécessaires.")
	for i in range(1, portes.size()):
		if (not curve or distances[i] <= distances[i-1] or portes[i].name != StringName("Checkpoint%d" % i)
				or not portes[i].position.is_equal_approx(curve.sample_baked(distances[i]))):
			erreurs.append("Vérifiez l’ordre des checkpoints.")
			break
	return erreurs
