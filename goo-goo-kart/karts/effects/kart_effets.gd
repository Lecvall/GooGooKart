## Effets visuels d'un kart : étincelles de dérapage par palier, flammes de turbo, poussière.
## Enfant d'un Kart qui a un KartRig ; se replace sur les marqueurs du modèle (SparkRL/RR,
## ExhaustL/R) à chaque changement de skin. Chaque effet peut être remplacé par une scène.
class_name KartEffets
extends Node

## Scènes optionnelles (racine GPUParticles3D). Vides = particules par défaut.
@export var scene_etincelles: PackedScene
@export var scene_flamme: PackedScene
@export var scene_poussiere: PackedScene
## Couleurs des paliers 1, 2, 3 (remplacées par celles du skin s'il en a).
@export var couleurs_paliers := PackedColorArray([Color("4fb8ff"), Color("ff9a1f"), Color("c35cff")])
## Couleur des étincelles avant le premier palier.
@export var couleur_charge := Color(1.0, 0.95, 0.8, 0.6)
@export var couleur_poussiere_route := Color(0.85, 0.85, 0.85)
@export var couleur_poussiere_herbe := Color(0.55, 0.45, 0.3)

# Après un changement de modèle, initialiser aussi les nouveaux émetteurs.
var etat_initialise := false
var dernier_derapage := false
var dernier_palier := 0
var dernier_turbo := false
var derniere_poussiere := false
var dernier_hors_piste := false

var kart: Kart
var _etincelles: Array[GPUParticles3D] = []
var _eclats: Array[GPUParticles3D] = []
var _flammes: Array[GPUParticles3D] = []
var _poussieres: Array[GPUParticles3D] = []
var _bouffees: Array[GPUParticles3D] = []


func _ready() -> void:
	kart = get_parent() as Kart
	if kart.skin and kart.skin.couleurs_etincelles.size() >= 3:
		couleurs_paliers = kart.skin.couleurs_etincelles
	var rig := kart.get_node_or_null("KartRig") as KartRig
	if rig:
		rig.modele_change.connect(_installer)
		if rig.modele:
			_installer(rig.modele)
	kart.derapage_palier.connect(_eclat_palier)
	kart.atterrissage.connect(func(force: float):
		if force > 4.0:
			for p in _bouffees:
				p.restart())


func _installer(modele: Node3D) -> void:
	etat_initialise = false
	for liste in [_etincelles, _eclats, _flammes, _poussieres, _bouffees]:
		for p in liste:
			if is_instance_valid(p):
				p.queue_free()
		liste.clear()
	for nom in ["SparkRL", "SparkRR"]:
		var marqueur := modele.get_node_or_null(nom)
		if marqueur == null:
			continue
		_etincelles.append(_ajouter(marqueur, scene_etincelles, func(): return FabriqueEffets.etincelles()))
		# Leur couleur annonce le palier du turbo : l’option sans particules les garde.
		_etincelles[-1].set_meta("indispensable", true)
		var eclat := _ajouter(marqueur, scene_etincelles, func(): return FabriqueEffets.etincelles())
		eclat.one_shot = true
		eclat.amount = 40
		eclat.explosiveness = 0.9
		(eclat.process_material as ParticleProcessMaterial).initial_velocity_max = 9.0
		_eclats.append(eclat)
		_poussieres.append(_ajouter(marqueur, scene_poussiere, func(): return FabriqueEffets.poussiere()))
		var bouffee := _ajouter(marqueur, scene_poussiere, func(): return FabriqueEffets.poussiere())
		bouffee.one_shot = true
		bouffee.explosiveness = 0.95
		bouffee.amount = 14
		_bouffees.append(bouffee)
	for nom in ["Body/ExhaustL", "Body/ExhaustR"]:
		var marqueur := modele.get_node_or_null(nom)
		if marqueur:
			var flamme := _ajouter(marqueur, scene_flamme, func(): return FabriqueEffets.flamme())
			_orienter_vers_arriere(flamme, marqueur as Node3D, modele)
			_flammes.append(flamme)


## Les flammes partent vers l'arrière du kart (+Z) et un peu vers le haut, exprimés dans le
## repère du marqueur : peu importe comment le modèle a orienté ses marqueurs d'échappement.
func _orienter_vers_arriere(p: GPUParticles3D, marqueur: Node3D, modele: Node3D) -> void:
	var dans_modele := modele.global_transform.affine_inverse() * marqueur.global_transform
	var direction := (dans_modele.basis.orthonormalized().inverse() * Vector3(0.0, 0.15, 1.0)).normalized()
	(p.process_material as ParticleProcessMaterial).direction = direction


func _ajouter(parent: Node, scene: PackedScene, defaut: Callable) -> GPUParticles3D:
	var p: GPUParticles3D = scene.instantiate() if scene else defaut.call()
	# Matériau propre à chaque émetteur, pour pouvoir changer sa couleur.
	p.process_material = p.process_material.duplicate()
	parent.add_child(p)
	return p


func _process(_delta: float) -> void:
	if kart == null:
		return
	var en_derapage := kart.derape and kart.au_sol
	if not etat_initialise or en_derapage != dernier_derapage or kart.palier != dernier_palier:
		var couleur := couleur_charge
		if kart.palier > 0:
			couleur = couleurs_paliers[mini(kart.palier, couleurs_paliers.size() - 1)]
		for p in _etincelles:
			p.emitting = en_derapage
			p.amount_ratio = 0.35 if kart.palier == 0 else 1.0
			(p.process_material as ParticleProcessMaterial).color = couleur
		dernier_derapage = en_derapage
		dernier_palier = kart.palier

	var turbo := kart.turbo_actif()
	if not etat_initialise or turbo != dernier_turbo:
		for p in _flammes:
			p.emitting = turbo
		dernier_turbo = turbo

	var poussiere := kart.au_sol and (en_derapage or (kart.hors_piste and absf(kart.vitesse_avant) > 3.0))
	if not etat_initialise or poussiere != derniere_poussiere or kart.hors_piste != dernier_hors_piste:
		for p in _poussieres:
			p.emitting = poussiere
			(p.process_material as ParticleProcessMaterial).color = \
					couleur_poussiere_herbe if kart.hors_piste else couleur_poussiere_route
		derniere_poussiere = poussiere
		dernier_hors_piste = kart.hors_piste
	etat_initialise = true


func _eclat_palier(palier: int) -> void:
	if palier <= 0:
		return
	var couleur := couleurs_paliers[mini(palier, couleurs_paliers.size()) - 1]
	for p in _eclats:
		(p.process_material as ParticleProcessMaterial).color = couleur
		p.restart()
