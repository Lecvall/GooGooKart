## Seuls le décor et les images transparentes du kart de route-infinie.html sont repris.
## Les textes, boutons, compte et actions sont des Control natifs dans ecrans.gd.
extends SubViewportContainer

signal prete
var chaude := false
var temps := 0.0
var decor: Texture2D
var images: Array[Texture2D] = []
var voile: GradientTexture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Commandes.filtre_change.connect(_filtrer)
	_filtrer()
	decor = load("res://ui/refonte/depart/route/decor.webp")
	for i in 48:
		images.append(load("res://ui/refonte/depart/route/kart-%02d.webp" % i))
	voile = GradientTexture2D.new()
	voile.width = 760
	voile.gradient = Gradient.new()
	voile.gradient.offsets = PackedFloat32Array([0.0, 0.58, 1.0])
	voile.gradient.colors = PackedColorArray([Color("006d5cef"), Color("006e60bd"), Color("00675b00")])
	await get_tree().process_frame
	chaude = true
	prete.emit()

func montrer(accueil: bool, _present: bool) -> void:
	visible = accueil
	set_process(accueil)

func _process(delta: float) -> void:
	temps += minf(delta, 0.08)
	queue_redraw()

func _draw() -> void:
	if decor == null or images.is_empty():
		return
	# Échelle unique : le kart ne se déforme jamais. On montre plus de décor, dans la limite
	# de ce que l'image couvre pendant tout son défilement (-268 à 1406, -30 à 848).
	var echelle := maxf(minf(size.x / 1280, size.y / 720), maxf(size.x / 1674, size.y / 878))
	var vue := size / echelle
	var coin := Vector2(1280 - vue.x, (720 - vue.y) / 2)
	coin = coin.clamp(Vector2(-268, -30), Vector2(1406, 848) - vue)
	draw_set_transform(-coin * echelle, 0, Vector2.ONE * echelle)
	var phase := fmod(temps / 3.0, 1.0) - 0.5
	var derive := 12.0 * sin(temps * TAU / 3.0)
	draw_texture(decor, Vector2(-866 + 1195.855 * phase, -286 - 511.503 * phase))
	draw_texture_rect(voile, Rect2(coin, Vector2(760, vue.y)), false)
	for cote in 2:
		for i in 9:
			var age := fmod(temps + i / 9.0 + cote * .053, 1.0)
			var point := Vector2(648 + derive + (458 if cote else 311) + (194 + 23 * sin(i * 9.0)) * age, 74 + derive * .33 + (415 if cote else 350) - (94 + 25 * cos(i * 3.0)) * age - 35 * age * age)
			var rayon := (10 + 7 * pow(sin(i * 2.7), 2)) * (1 + age * 1.6) * (1 - age * .92)
			draw_circle(point, rayon, Color(0.97, .94, .85, .88 * (1 - pow(age, 1.5))))
	draw_texture(images[int(temps * 24) % images.size()], Vector2(648 + derive, 74 + derive * .33))

func _filtrer() -> void:
	if Commandes.filtre == 0:
		material = null
		return
	if material == null:
		material = ShaderMaterial.new()
		material.shader = preload("res://core/filtre_vitrine.gdshader")
	material.set_shader_parameter("mode", Commandes.filtre)
