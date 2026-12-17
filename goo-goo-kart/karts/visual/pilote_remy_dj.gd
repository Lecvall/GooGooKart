## Le volant suit le roulis de KartRig. Le regard et l'échelle viennent de Head.
extends Node3D

const FACE := Basis(Vector3.UP, PI)
const INCLINAISON := deg_to_rad(10.0)

@export var spasmes := false
@onready var tete: Node3D = $Head
@onready var personnage: Node3D = $Personnage
@onready var squelette := personnage.find_child("Skeleton3D", true, false) as Skeleton3D
@onready var lecteur: AnimationPlayer = $Personnage/AnimationPlayer
@onready var _os := squelette.find_bone("Tete")

var _roulis := INF
var _regard := Basis.IDENTITY
var _pivot := Vector3.ZERO
var _phase := 0.0
var _tic := 0.0


func _ready() -> void:
	process_priority = 1
	lecteur.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_process(0.0)


func _process(delta: float) -> void:
	var decalage := 0.0
	if spasmes:
		# Même période que assets/pilotes/dj_alpinus/tic.gd, autour du cou animé.
		_phase = fmod(_phase + delta, 4.7)
		if _phase < .19:
			decalage = .015 * sin(_phase * TAU / .095) * (1.0 - _phase / .19)
	var roulis := clampf(rotation.z, -INCLINAISON, INCLINAISON)
	if not is_equal_approx(roulis, _roulis):
		_roulis = roulis
		# Le clip incline déjà le buste. Conserver uniquement l'excédent de la danse.
		personnage.basis = Basis(Vector3.BACK, -roulis) * FACE
		var clip := &"Conduite" if is_zero_approx(roulis) else (&"Gauche" if roulis > 0 else &"Droite")
		if lecteur.assigned_animation != clip:
			lecteur.assigned_animation = clip
		lecteur.seek(lecteur.get_animation(clip).length * absf(roulis) / INCLINAISON, true)
		_pivot = personnage.transform * squelette.get_bone_global_pose(_os).origin
	elif is_equal_approx(_tic, decalage) and tete.basis.is_equal_approx(_regard):
		return
	_tic = decalage
	_regard = tete.basis
	tete.position = _pivot + Vector3.RIGHT * decalage
	var pose := personnage.transform.affine_inverse() * tete.transform
	pose.basis *= FACE
	squelette.set_bone_global_pose(_os, pose)
