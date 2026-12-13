// Filtre de la partie : relit l’image déjà dessinée (monde 3D) sous le HUD.
shader_type canvas_item;
#include "res://core/filtre.gdshaderinc"

uniform sampler2D ecran : hint_screen_texture, filter_nearest;
uniform int mode = 0;

void fragment() {
	COLOR = vec4(filtrer(ecran, SCREEN_UV, SCREEN_PIXEL_SIZE, mode, TIME), 1.0);
}
