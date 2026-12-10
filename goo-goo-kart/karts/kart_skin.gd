## Apparence d'un kart : le modèle 3D et ses couleurs. Plusieurs skins peuvent partager
## le même modèle avec des couleurs différentes.
##
## Contrat du modèle (voir CLAUDE.md) : racine Node3D avec Body, Body/Driver, Body/Driver/Head,
## WheelFL/FR/RL/RR (chacune avec un enfant Mesh), marqueurs ExhaustL/R, SparkRL/RR.
## Les matériaux à recolorer portent un nom : Paint, Accent, Suit, Helmet, Skin, Tire, Rim...
class_name KartSkin
extends Resource

@export var nom := "Skin"
## Scène du modèle 3D (respecte le contrat ci-dessus).
@export var modele: PackedScene
@export var echelle_casque := Vector3.ONE
## Couleurs par nom de matériau, par exemple {"Paint": Color.RED}.
@export var couleurs: Dictionary[String, Color] = {}
## Matériaux complets à substituer, par nom de matériau (prioritaires sur les couleurs).
@export var materiaux: Dictionary[String, Material] = {}
## Couleurs des étincelles par palier de dérapage (bleu, orange, violet). Vide = défaut.
@export var couleurs_etincelles: PackedColorArray = PackedColorArray()


## Instancie le modèle et applique les couleurs.
func instancier() -> Node3D:
	if modele == null:
		push_error("KartSkin '%s' : aucun modèle" % nom)
		return Node3D.new()
	var racine := modele.instantiate() as Node3D
	appliquer(racine)
	var tete := racine.get_node_or_null("Body/Driver/Head") as Node3D
	if tete:
		tete.scale *= echelle_casque
	return racine


## Recolore tous les MeshInstance3D sous `racine` d'après les noms de matériaux.
func appliquer(racine: Node) -> void:
	var cache := {}
	for mi in racine.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mi as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for i in mesh_instance.mesh.get_surface_count():
			var mat := mesh_instance.get_active_material(i)
			if mat == null:
				continue
			var nom_mat := _nom_propre(mat.resource_name)
			if materiaux.has(nom_mat):
				mesh_instance.set_surface_override_material(i, materiaux[nom_mat])
			elif couleurs.has(nom_mat) and mat is BaseMaterial3D:
				if not cache.has(nom_mat):
					var copie := mat.duplicate() as BaseMaterial3D
					copie.albedo_color = couleurs[nom_mat]
					cache[nom_mat] = copie
				mesh_instance.set_surface_override_material(i, cache[nom_mat])


## Blender ou l'import peuvent suffixer les noms (« Paint.001 ») : on garde la base.
static func _nom_propre(nom_mat: String) -> String:
	var point := nom_mat.find(".")
	return nom_mat.substr(0, point) if point > 0 else nom_mat
