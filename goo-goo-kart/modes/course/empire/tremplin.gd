extends Area3D
## L'impulsion vise l'intérieur de la réception. Le pilote garde le braquage en vol.
@export var portee := 20.0
@export var sens := -1.0

var repere := Node3D.new()

func _ready() -> void:
	collision_mask |= Kart.CALQUE_FANTOME
	body_entered.connect(_envol)
	# AuraKart mesure une ellipse dans ce repère, à sept unités de la lèvre.
	# Le même repère place l'anneau visible au milieu de chaque vide.
	add_child(repere)
	repere.position.y = -3.5
	repere.basis = Basis.looking_at(Vector3.RIGHT * sens)
	repere.scale = Vector3(5.4, 3.8 if sens > 0 else 2.0, (12.0 if sens > 0 else 7.0) / 7.0)
	for i in 2:
		var anneau := MeshInstance3D.new()
		var tore := TorusMesh.new()
		tore.inner_radius = 2.45 + i * 0.11
		tore.outer_radius = 2.54 + i * 0.11
		tore.rings = 48
		tore.ring_segments = 6
		anneau.mesh = tore
		var couleur := StandardMaterial3D.new()
		couleur.albedo_color = Color("ffd061") if i == 0 else Color("f35534")
		couleur.emission_enabled = true
		couleur.emission = couleur.albedo_color
		anneau.material_override = couleur
		anneau.position = Vector3(0, 2.5, -7)
		anneau.rotation.x = PI/2
		repere.add_child(anneau)

func _envol(kart: Node3D) -> void:
	if not kart is Kart or not kart.simule() or kart.velocity.x * sens <= 0:
		return
	# Garantir la traversée aussi après un replacement à quelques mètres du bord.
	var elan := maxf(kart.velocity.x * sens, kart.stats.vitesse_max * 0.9)
	kart.velocity.x = elan * sens
	var duree := portee / elan
	var impulsion: float = kart.stats.gravite_chute * duree / 2.0
	if kart.aura.decoller(kart, repere):
		# La figure gère le passage dans l'anneau et la prime à la réception.
		# Seules la hauteur et la durée du saut dépendent ici de la portée.
		kart.aura.duree = duree
		kart.velocity.y = impulsion
	else:
		kart.decoller_aura(impulsion)
