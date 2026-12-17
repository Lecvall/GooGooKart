## Rig rigide des variantes Blender. Les pivots du GLB donnent les longueurs
## au repos, en unités du modèle. La foulée et les prises sont en mètres.
extends Node3D

const PERSONNAGE := preload("res://partie/personnage_venerarbre.gd")
const PILOTES := preload("res://karts/pilotes.gd")
const FUSIL := preload("res://effets/fusil_venerarbre.gd")
# Les Head de conduite sont des repères osseux. Le corps à pied attend les
# visages détachables historiques avec leurs accessoires. GooGoo reste procédural.
const KARTS_RIGIDES := {
	&"aleatoire": preload("res://karts/visual/modele_aleatoire_rigide.tscn"),
	&"hmigo": preload("res://karts/visual/modele_hmigo_rigide.tscn"),
	&"remy": preload("res://karts/visual/modele_remy_rigide.tscn"),
	&"margeniol": preload("res://karts/visual/modele_margeniol_rigide.tscn"),
	&"vinaigre": preload("res://karts/visual/modele_vinaigre_rigide.tscn"),
	&"carbo": preload("res://karts/visual/modele_carbo_rigide.tscn"),
	&"dj_alpinus": preload("res://karts/visual/modele_dj_alpinus_rigide.tscn"),
}
const CORPS := {
	&"googoo": preload("res://assets/pilotes/googoo/marche.glb"),
	&"aleatoire": preload("res://assets/pilotes/aleatoire/marche.glb"),
	&"hmigo": preload("res://assets/pilotes/hmigo/marche.glb"),
	&"remy": preload("res://assets/pilotes/remy/marche.glb"),
	&"margeniol": preload("res://assets/pilotes/margeniol/marche.glb"),
	&"vinaigre": preload("res://assets/pilotes/vinaigre/marche.glb"),
	&"carbo": preload("res://assets/pilotes/carbo/marche.glb"),
	&"dj_alpinus": preload("res://assets/pilotes/dj_alpinus/marche.glb"),
}

class Membre:
	var haut: Node3D
	var bas: Node3D
	var bout: Node3D
	var origine: Vector3
	var longueur: float

	func _init(modele: Node3D, noms: Array, cote: String) -> void:
		haut = modele.get_node(noms[0] + cote)
		bas = modele.get_node(noms[1] + cote)
		bout = modele.get_node(noms[2] + cote)
		origine = haut.position
		longueur = origine.distance_to(bas.position)

	# Deux segments égaux. Le pôle choisit le sens du genou ou du coude.
	func poser(depart: Vector3, cible: Vector3, pole: Vector3, orientation: Basis) -> void:
		var axe := depart.direction_to(cible)
		var rayon := sqrt(maxf(0.0, longueur * longueur - depart.distance_squared_to(cible) * .25))
		# Même les pilotes aux bras courts gardent le coude légèrement fléchi.
		if pole.x != 0:
			rayon = maxf(rayon, longueur * .32)
		var pli := depart.lerp(cible, .5) + pole.slide(axe).normalized() * rayon
		_segment(haut, depart, pli)
		_segment(bas, pli, cible)
		bout.transform = Transform3D(orientation, cible)

	func _segment(piece: Node3D, a: Vector3, b: Vector3) -> void:
		var base := Basis(Quaternion(Vector3.DOWN, a.direction_to(b)))
		base.y *= a.distance_to(b) / longueur
		piece.transform = Transform3D(base, a)


var _corps := Node3D.new()
var _fusil := FUSIL.new()
var _pilote := -1
var _torse: Node3D
var _tete: Node3D
var _cou: Vector3
var _queue: Node3D
var _bras: Array[Membre] = []
var _jambes: Array[Membre] = []
var _taille := 1.0
var _bassin := 0.0
var _cheville := 0.0
var _temps := 0.0
var _pas := 0.0
var _allure := 0.0
var _direction := Vector3.FORWARD
var _hausse := 0.0
var _tangage := 0.0
var _impact := 0.0
var _choc := 0.0
var _envol := 0.0
var _en_air := false
var _pv := -1


func _init() -> void:
	_corps.name = "SkinPilote"
	add_child(_corps)
	_fusil.name = "Fusil"
	add_child(_fusil)
	_fusil.configurer(false)


func _ready() -> void:
	if _pilote == -1:
		configurer(0)


func configurer(pilote_id: int) -> void:
	var indice := pilote_id if PILOTES.valide(pilote_id) else 0
	if _pilote == indice:
		return
	_pilote = indice
	for ancien in _corps.get_children():
		ancien.free()
	var id := PILOTES.id(indice)
	var modele := (CORPS[id] as PackedScene).instantiate() as Node3D
	_torse = modele.get_node("Torse")
	_queue = modele.get_node_or_null("Queue")
	var googoo := id == &"googoo"
	var kart := preload("res://karts/visual/modele_googoo.gd").new() if googoo else (
			KARTS_RIGIDES[id] as PackedScene).instantiate()
	var pilote := kart if googoo else kart.get_node("Body/Driver")
	_tete = pilote.get_node("Head")
	if id == &"aleatoire":
		var dessin := pilote.get_node("Pilote")
		dessin.a_pied = true
		dessin.position = Vector3.ZERO
		dessin.owner = null
		pilote.remove_child(dessin)
		_tete.add_child(dessin)
		_tete.position.y = .635
	if id == &"dj_alpinus":
		var bijou := pilote.get_node("Bijou")
		bijou.owner = null
		pilote.remove_child(bijou)
		_torse.add_child(bijou)
	_tete.owner = null
	pilote.remove_child(_tete)
	modele.add_child(_tete)
	_cou = _tete.position
	kart.free()
	_bras.clear()
	_jambes.clear()
	for cote in ["D", "G"]:
		_bras.append(Membre.new(modele, ["Bras", "AvantBras", "Main"], cote))
		_jambes.append(Membre.new(modele, ["Cuisse", "Tibia", "Pied"], cote))
	var pied := _jambes[0].bout as MeshInstance3D
	_cheville = -pied.get_aabb().position.y
	_bassin = _cheville - pied.position.y - .012
	var sommet := 0.0
	for morceau: VisualInstance3D in modele.find_children("*", "VisualInstance3D", true, false):
		var repere := Transform3D.IDENTITY
		var branche: Node3D = morceau
		while branche != modele:
			repere = branche.transform * repere
			branche = branche.get_parent_node_3d()
		sommet = maxf(sommet, (repere * bornes_visuel(morceau)).end.y)
	_taille = PERSONNAGE.HAUTEUR / (sommet + _bassin)
	modele.scale = Vector3.ONE * _taille
	_corps.add_child(modele)
	_allure = 0
	_hausse = 0
	_impact = 0
	_pas = 0
	animer(0, false, 0)


static func bornes_visuel(morceau: VisualInstance3D) -> AABB:
	if morceau is Sprite3D:
		var sprite := morceau as Sprite3D
		var cadre := sprite.get_item_rect()
		return AABB(Vector3(cadre.position.x, -cadre.end.y, 0) * sprite.pixel_size,
			Vector3(cadre.size.x, cadre.size.y, 0) * sprite.pixel_size)
	return morceau.get_aabb()


func animer(vitesse: float, vise: bool, delta: float, direction := Vector3.FORWARD,
		verticale := 0.0, tangage := 0.0, pv := 100) -> void:
	_temps += delta
	if pv < _pv:
		_choc = 1
	_pv = pv
	_choc = move_toward(_choc, 0, delta * 4.5)
	_impact = move_toward(_impact, 0, delta * 6.5)
	_hausse = move_toward(_hausse, float(vise), delta * 7.5)
	_tangage = lerpf(_tangage, tangage, 1.0 - exp(-22 * delta))
	# Les poses distantes n'ont pas is_on_floor. Conserver la suspension
	# au sommet du saut pendant le bref passage par une vitesse nulle.
	if absf(verticale) > .6:
		_en_air = true
	elif is_zero_approx(verticale):
		_en_air = false
	_envol = move_toward(_envol, float(_en_air), delta * 10)
	_allure = move_toward(_allure, minf(vitesse / 2.0, 1), delta * 9)
	if vitesse > .01:
		_direction = direction.normalized()
	var cycle := clampf(1.48 + vitesse * .18, 1.55, 3.35)
	_pas = fposmod(_pas + vitesse * delta / cycle, 1.0)
	var course := _allure * (1 - _envol)
	var souffle := sin(_temps * 2.8) * .009
	_corps.position.y = _bassin * _taille + souffle - (.046 + .031 * cos(TAU * 2 * _pas)) * course
	_corps.position.y -= .065 * _envol + .047 * _choc
	var roulis := sin(TAU * _pas) * course
	_torse.rotation = Vector3(_tangage * .23 - .09 * course + .14 * _choc + .06 * _impact,
		.07 * roulis, .043 * roulis - .2 * _choc)
	_tete.position = _torse.basis * _cou
	if PILOTES.id(_pilote) == &"dj_alpinus":
		var tic := fmod(_temps, 4.7)
		if tic < .19:
			_tete.position.x += .015 * sin(tic * TAU / .095) * (1.0 - tic / .19)
	_tete.rotation = Vector3(_tangage * .58 + .14 * _choc, 0, -.024 * roulis)
	if _queue:
		_queue.rotation = Vector3(.1 * course, .11 * sin(4 * _temps) + .22 * roulis, 0)
	for i in 2:
		var jambe := _jambes[i]
		var phase := fposmod(_pas + i * .5, 1.0)
		var appui := minf(.46, .69 / cycle)
		# En appui, le pied recule exactement de la distance parcourue.
		# Au retour, le talon se lève et le pied repasse devant le bassin.
		var retour := clampf((phase - appui) / (1 - appui), 0, 1)
		var avance := (appui * .5 - phase) * cycle
		if phase > appui:
			avance = (smoothstep(0, 1, retour) - .5) * appui * cycle
		var levee := sin(PI * retour)
		var pied := jambe.origine * _taille + _direction * avance * course
		pied.y = _cheville * _taille - _corps.position.y + .215 * levee * course
		pied += Vector3(0, .19, -.19 if i == 0 else .22) * _envol
		var angle := -.48 * levee * course - .32 * _envol
		jambe.poser(jambe.origine, pied / _taille, Vector3.FORWARD, Basis(Vector3.RIGHT, angle))
	_poser_bras()


func _poser_bras() -> void:
	var epaule := _torse.basis * _bras[0].origine * _taille
	var angle := _tangage + _impact * .12 - .18 * (1 - _hausse) + _choc * .2
	_fusil.rotation.x = angle
	_fusil.position = Vector3(.15 - .055 * _hausse, _corps.position.y + epaule.y - .12 + .14 * _hausse, -.15 - .21 * absf(sin(angle)))
	_fusil.position += _fusil.basis * Vector3(0, 0, -.245 + _impact * .06)
	for i in 2:
		var bras := _bras[i]
		var prise := Vector3.ZERO if i == 0 else Vector3(-.055, .061, -.176)
		var main := _fusil.transform * prise - _corps.position
		var pole := Vector3(1 if i == 0 else -1, -1, 0)
		bras.poser(_torse.basis * bras.origine, main / _taille, pole, _fusil.basis)


func tirer() -> void:
	_impact = 1.0
	_poser_bras()
	_fusil.tirer()


func mourir() -> void:
	# La capsule est déjà retirée du jeu. Seul le visuel achève sa chute.
	var chute := create_tween()
	chute.tween_property(self, "rotation:x", 1.48, .32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	chute.tween_property(self, "scale", Vector3.ONE * .01, .16)
	chute.tween_callback(queue_free)
