extends Resource

@export var modele: PackedScene
## Le décor défile sous le kart vers +Z.
@export var decor: PackedScene
## Longueur, en mètres, au bout de laquelle le décor se répète.
@export var motif := 12.0
## Vitesse de défilement, en m/s. 0 laisse le kart à l’arrêt.
@export var vitesse := 3.0
@export var peinture := Color("#007a68")
@export var camera := Vector3(2.5, 2.3, -3.2)
@export var cible := Vector3(0, 0.6, 0)
