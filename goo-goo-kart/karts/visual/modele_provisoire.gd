## Modèle provisoire en formes simples, qui respecte le contrat des modèles de kart.
## Sert tant que le vrai modèle n'est pas prêt, et de référence pour les noms de nœuds.
extends Node3D

func _init() -> void:
	name = "KartVisual"
	var mats := {}
	for nom in ["Paint", "Accent", "Suit", "Helmet", "Skin", "Tire", "Rim", "Metal", "Seat"]:
		var m := StandardMaterial3D.new()
		m.resource_name = nom
		m.roughness = 0.6
		mats[nom] = m
	(mats["Paint"] as StandardMaterial3D).albedo_color = Color("e23b3b")
	(mats["Accent"] as StandardMaterial3D).albedo_color = Color("ffd23f")
	(mats["Suit"] as StandardMaterial3D).albedo_color = Color("3a6ee8")
	(mats["Helmet"] as StandardMaterial3D).albedo_color = Color("ffffff")
	(mats["Skin"] as StandardMaterial3D).albedo_color = Color("f2c29b")
	(mats["Tire"] as StandardMaterial3D).albedo_color = Color("222222")
	(mats["Rim"] as StandardMaterial3D).albedo_color = Color("d9d9d9")
	(mats["Metal"] as StandardMaterial3D).albedo_color = Color("8a8f99")
	(mats["Seat"] as StandardMaterial3D).albedo_color = Color("2b2b2b")

	var corps := _noeud("Body", self, Vector3.ZERO)
	_boite(corps, Vector3(0.9, 0.22, 1.45), Vector3(0, 0.3, 0), mats["Paint"])
	_boite(corps, Vector3(0.7, 0.12, 0.35), Vector3(0, 0.42, -0.56), mats["Accent"])
	_boite(corps, Vector3(1.05, 0.12, 0.2), Vector3(0, 0.25, -0.8), mats["Accent"])
	_boite(corps, Vector3(0.5, 0.35, 0.12), Vector3(0, 0.55, 0.32), mats["Seat"])
	for x in [-0.18, 0.18]:
		var pot := _cylindre(corps, 0.06, 0.25, Vector3(x, 0.35, 0.78), mats["Metal"])
		pot.rotation.x = PI / 2
	var volant := _cylindre(corps, 0.13, 0.04, Vector3(0, 0.62, -0.2), mats["Seat"])
	volant.rotation.x = deg_to_rad(60)

	var pilote := _noeud("Driver", corps, Vector3(0, 0.45, 0.12))
	var tete := _noeud("Head", pilote, Vector3(0, 0.42, 0))
	_habiller_pilote(pilote, tete, mats)

	for nom in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		var avant: bool = nom[5] == "F"
		var gauche: bool = nom[6] == "L"
		var rayon := 0.22 if avant else 0.27
		var pivot := _noeud(nom, self, Vector3(-0.55 if gauche else 0.55, rayon, -0.55 if avant else 0.5))
		var mesh := _noeud("Mesh", pivot, Vector3.ZERO)
		var pneu := _cylindre(mesh, rayon, 0.24 if avant else 0.3, Vector3.ZERO, mats["Tire"])
		pneu.rotation.z = PI / 2
		var jante := _boite(mesh, Vector3(0.26 if avant else 0.32, rayon * 0.9, 0.08), Vector3.ZERO, mats["Rim"])
		jante.name = "Rayon"

	for donnees in [["ExhaustL", corps, Vector3(-0.18, 0.35, 0.92)], ["ExhaustR", corps, Vector3(0.18, 0.35, 0.92)],
			["SteeringWheel", corps, Vector3(0, 0.62, -0.2)],
			["SparkRL", self, Vector3(-0.55, 0.02, 0.72)], ["SparkRR", self, Vector3(0.55, 0.02, 0.72)]]:
		var marqueur := Marker3D.new()
		marqueur.name = donnees[0]
		marqueur.position = donnees[2]
		(donnees[1] as Node).add_child(marqueur)


## À redéfinir pour donner une silhouette propre à un pilote (voir modele_hmigo.gd).
func _habiller_pilote(pilote: Node3D, tete: Node3D, mats: Dictionary) -> void:
	_boite(pilote, Vector3(0.38, 0.4, 0.3), Vector3(0, 0.2, 0), mats["Suit"])
	_sphere(tete, 0.24, Vector3(0, 0.2, 0), mats["Helmet"])
	_boite(tete, Vector3(0.3, 0.12, 0.1), Vector3(0, 0.2, -0.2), mats["Skin"])


func _noeud(nom: String, parent: Node, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = nom
	n.position = pos
	parent.add_child(n)
	return n


func _instance(parent: Node, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	(mesh as PrimitiveMesh).material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


func _boite(parent: Node, taille: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = taille
	return _instance(parent, m, pos, mat)


func _cylindre(parent: Node, rayon: float, hauteur: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = rayon
	m.bottom_radius = rayon
	m.height = hauteur
	m.radial_segments = 16
	return _instance(parent, m, pos, mat)


func _sphere(parent: Node, rayon: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = rayon
	m.height = rayon * 2.0
	return _instance(parent, m, pos, mat)
