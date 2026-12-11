extends Node3D
## Trois toits reliés par deux passerelles, et un saut au-dessus de la rue entre les deux toits hauts.
## La scène et ses maillages sont fabriqués par outils/modeliser_toits.gd.

const MEMES := preload("res://effets/ecran_mvp.gd").MEMES
const DUREE_MEME := 5.0
# Vitesses au tremplin, vers l'avant et vers le haut : de quoi franchir 8 m, pour 6 m de vide.
const ELAN := 18.0
const ENVOL := 14.0
# Axes des passerelles et du saut, pour guider les bots.
const PASSERELLE := 25.5
const SAUT := -28.5

var temps := 0.0
var rang_meme := 0
@onready var tremplins: Array[Area3D] = [$TremplinOuest, $TremplinEst]


func _ready() -> void:
	set_process(DisplayServer.get_name() != "headless")
	if is_processing():
		rang_meme = randi() % MEMES.size()
		_changer_memes()
		_prechauffer()


func _prechauffer() -> void:
	# Dessine l'arène sous l'écran de connexion : ciel, néons, immeubles et ombres.
	var vue := SubViewport.new()
	vue.size = Vector2i(16, 16)
	vue.world_3d = get_world_3d()
	add_child(vue)
	var camera := Camera3D.new()
	vue.add_child(camera)
	camera.position = Vector3(0, 30, 60)
	camera.look_at(Vector3.ZERO)
	vue.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	vue.queue_free()


func _physics_process(_delta: float) -> void:
	for tremplin in tremplins:
		var sens := -signf(tremplin.position.x)
		for kart: Kart in tremplin.get_overlapping_bodies():
			# Chacun simule ses propres karts. On ne décolle que dans le sens du saut.
			if not kart.is_multiplayer_authority() or not kart.au_sol:
				continue
			if kart.velocity.x * sens < 3.0 or -kart.global_basis.z.x * sens < 0.5:
				continue
			kart.turbo(0.8)
			kart.propulser(Vector3(sens * ELAN, ENVOL, clampf(kart.velocity.z, -2.0, 2.0)))


func _process(delta: float) -> void:
	var avant := fmod(temps, DUREE_MEME)
	temps += delta
	var age := fmod(temps, DUREE_MEME)
	if age < avant:
		rang_meme += 1
		_changer_memes()
	var gresil := maxf(1.0 - age / 0.35, (age - DUREE_MEME + 0.25) / 0.25)
	for ecran: MeshInstance3D in [$EcranOuest, $EcranEst]:
		(ecran.material_override as ShaderMaterial).set_shader_parameter("gresil", clampf(gresil, 0.0, 1.0))
	$Dirigeable.position = Vector3(cos(temps * 0.045) * 100.0, 34.0 + sin(temps * 0.4), sin(temps * 0.045) * 100.0)
	$Dirigeable.rotation.y = -temps * 0.045
	$FaisceauOuest.rotation = Vector3(0.35 * sin(temps * 0.31), 0, 0.2 + 0.45 * sin(temps * 0.43))
	$FaisceauEst.rotation = Vector3(0.35 * sin(temps * 0.27 + 2.0), 0, -0.2 + 0.45 * sin(temps * 0.38))


func _changer_memes() -> void:
	for i in 2:
		var meme: Texture2D = MEMES[(rang_meme + i * 3) % MEMES.size()]
		var matiere := [$EcranOuest, $EcranEst][i].material_override as ShaderMaterial
		matiere.set_shader_parameter("image", meme)
		matiere.set_shader_parameter("proportion", meme.get_size().aspect())


## Prochaine étape d'un bot : en ligne droite, il foncerait dans les garde-corps.
func etape(de: Vector3, vers: Vector3) -> Vector3:
	var toit := _toit(de)
	var but := _toit(vers)
	if toit == 0:
		if but == 0:
			return vers
		var axe := PASSERELLE * but
		if absf(de.x - axe) < 3.0 and de.z < 9.0:
			return Vector3(axe, 4, -21)
		return Vector3(axe, 0, 5)
	var axe := PASSERELLE * toit
	var haut := Vector3(axe, 4, -21)
	var sur_passerelle := de.z > -18.0
	if but == toit:
		if sur_passerelle == (vers.z > -18.0) or absf(de.x - axe) < 2.5:
			return vers
		return haut
	if but == 0:
		return Vector3(axe, 0, 6) if absf(de.x - axe) < 2.5 else haut
	if sur_passerelle:
		return haut
	if absf(de.z - SAUT) < 2.5 and absf(de.x) < 19.0:
		return Vector3(-14.0 * toit, 4, SAUT)
	return Vector3(17.0 * toit, 4, SAUT)


## -1 pour le toit ouest et sa passerelle, 1 à l'est, 0 pour le grand toit.
func _toit(p: Vector3) -> int:
	return 0 if p.z > -0.5 else (-1 if p.x < 0.0 else 1)
