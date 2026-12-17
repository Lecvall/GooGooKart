extends Area3D
## À la rupture, régler l'élan longitudinal pour rejoindre la pente de réception.
## Le pilote conserve son déplacement latéral et peut braquer pendant la chute.
const DUREE_TURBO := 2.5
const PORTEE_TURBO := 145.0

func _ready() -> void:
	collision_mask |= Kart.CALQUE_FANTOME
	body_entered.connect(_entrer)

func _entrer(kart: Node3D) -> void:
	if not kart is Kart or not kart.simule() or kart.velocity.z <= 0:
		return
	# Deux cibles sur la même pente, à 30 et 45 m de la lèvre.
	# Entre les deux, conserver l'élan du pilote, y compris après un dérapage.
	var gravite: float = kart.stats.gravite_chute
	var minimum := 30.0 / sqrt(2.0 * 42.0 / gravite)
	var maximum := 45.0 / sqrt(2.0 * 53.0 / gravite)
	kart.velocity.z = clampf(kart.velocity.z, minimum, maximum)
	# Attendre le vrai contact avec la pente, sans consommer le turbo en vol.
	var reception := _atterrir.bind(kart)
	if not kart.atterrissage.is_connected(reception):
		kart.atterrissage.connect(reception, CONNECT_ONE_SHOT)
		kart.replace.connect(_annuler.bind(kart), CONNECT_ONE_SHOT)

func _annuler(kart: Kart) -> void:
	kart.atterrissage.disconnect(_atterrir.bind(kart))

func _atterrir(_force: float, kart: Kart) -> void:
	kart.replace.disconnect(_annuler.bind(kart))
	if not kart.simule() or kart.course_bloquee or kart.velocity.z <= 0.0:
		return
	# Écarter un petit saut qui se termine encore sur le bord supérieur.
	if kart.global_position.y < global_position.y - 30.0:
		# La pente accélère encore le kart. Garder une marge avant la boucle
		# du tank, même avec toute l’aura en 1 000 cc.
		var plafond := kart.stats.vitesse_max * kart.stats.turbo_multiplicateur
		plafond *= kart.aura.multiplicateur(kart.en_course)
		kart.turbo(minf(DUREE_TURBO, PORTEE_TURBO / plafond))
