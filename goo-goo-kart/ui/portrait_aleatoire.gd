extends RefCounted

## Une roulette partagée par la carte et le grand portrait, sans traitement par image.
static var roulette: AnimatedTexture

static func texture() -> AnimatedTexture:
	if roulette:
		return roulette
	roulette = AnimatedTexture.new()
	roulette.frames = 16
	roulette.speed_scale = 1.0
	var planche := preload("res://assets/pilotes/aleatoire/pilote.png")
	var pixels := planche.get_image()
	for angle in 8:
		for phase in 2:
			# AnimatedTexture ne propage pas la région d'un AtlasTexture au dessin agrandi.
			var tete := ImageTexture.create_from_image(pixels.get_region(
				Rect2i(angle * 96 + 20, 288 if phase else 0, 56, 40)))
			roulette.set_frame_texture(angle * 2 + phase, tete)
			roulette.set_frame_duration(angle * 2 + phase, 0.06 if phase else 0.32)
	return roulette
