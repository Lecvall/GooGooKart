shader_type canvas_item;
uniform sampler2D ecran : hint_screen_texture, repeat_disable, filter_nearest;
uniform float bloc = 10.0;
void fragment() {
	vec2 pas = SCREEN_PIXEL_SIZE * bloc;
	COLOR = texture(ecran, (floor(SCREEN_UV / pas) + 0.5) * pas);
}
