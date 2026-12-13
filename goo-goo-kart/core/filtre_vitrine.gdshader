// Filtre de l’aperçu du menu (vitrine), appliqué à l’image de sa propre vue.
shader_type canvas_item;
#include "res://core/filtre.gdshaderinc"

uniform int mode = 0;

void fragment() {
	COLOR = vec4(filtrer(TEXTURE, UV, TEXTURE_PIXEL_SIZE, mode, TIME), 1.0);
}
