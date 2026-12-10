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
@export var rangees := PackedFloat32Array([0.25, 0.75]):
	set(valeur):
		rangees = valeur
		_planifier()
@export_range(1, 99) var tours := 3
@export_tool_button("Régénérer les repères") var regeneration := generer
var portes: Array[Marker3D] = []
var grille: Array[Marker3D] = []
var distances := PackedFloat32Array()
var genere: Node3D
var prevu := false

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
	var avant := curve.sample_baked(fposmod(d + 0.1, longueur)) - curve.sample_baked(fposmod(d - 0.1, longueur))
	return Transform3D(Basis.looking_at(avant.normalized()), curve.sample_baked(d))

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
	if curve and curve.point_count >= 3 and curve.get_baked_length() > 2:
		var longueur := curve.get_baked_length()
		var nombre := maxi(2, ceili(longueur / espacement))
		for i in nombre:
			var d := longueur * i / nombre
			distances.append(d)
			var point := marque("Arrivee" if i == 0 else "Checkpoint%d" % i, repere(d))
			portes.append(point)
			peindre(point, Vector3(largeur, 0.05, 0.65 if i == 0 else 0.15), Color.WHITE if i == 0 else Color.GOLD)
		for i in 8:
			var pose := repere(-2.5 - i * 2.2)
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
