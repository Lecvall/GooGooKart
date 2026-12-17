## KartRig anime Driver et Head. La vitrine anime uniquement Head.
## L'animation assise se lit à la demande, proportionnellement au roulis du pilote.
extends Node3D

const FACE := Basis(Vector3.UP, PI)
const INCLINAISON := deg_to_rad(10.0)

@onready var tete: Node3D = $Head
@onready var personnage: Node3D = $Personnage
@onready var squelette: Skeleton3D = personnage.find_child("Skeleton3D", true, false)
@onready var lecteur: AnimationPlayer = $Personnage/AnimationPlayer
@onready var _os := squelette.find_bone("Tete")

var _dernier_roulis := INF
var _dernier_regard := Basis.IDENTITY


func _ready() -> void:
	# La vitrine actualise le regard pendant son propre _process.
	process_priority = 1
	lecteur.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_process(0.0)


func _process(_delta: float) -> void:
	var roulis := clampf(rotation.z, -INCLINAISON, INCLINAISON)
	if is_equal_approx(roulis, _dernier_roulis) and tete.basis.is_equal_approx(_dernier_regard):
		return
	if not is_equal_approx(roulis, _dernier_roulis):
		_dernier_roulis = roulis
		# Le clip penche déjà le buste. Annuler cette part du roulis du parent
		# pour garder les pieds dans le kart, en laissant le surplus de la danse.
		personnage.basis = Basis(Vector3.BACK, -roulis) * FACE
		var clip := &"Conduite" if is_zero_approx(roulis) else (&"Gauche" if roulis > 0 else &"Droite")
		if lecteur.assigned_animation != clip:
			lecteur.assigned_animation = clip
		lecteur.seek(lecteur.get_animation(clip).length * absf(roulis) / INCLINAISON, true)
		tete.position = personnage.transform * squelette.get_bone_global_pose(_os).origin
	# Remplacer le regard enregistré par celui de Head, échelle de casque comprise.
	# La chapka et les bouteilles suivent le même os que le visage.
	_dernier_regard = tete.basis
	var pose := squelette.get_bone_global_pose(_os)
	pose.basis = personnage.basis.inverse() * tete.basis * FACE
	squelette.set_bone_global_pose(_os, pose)
