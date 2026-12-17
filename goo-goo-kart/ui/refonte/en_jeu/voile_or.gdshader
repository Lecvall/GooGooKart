shader_type canvas_item;
render_mode unshaded;
uniform sampler2D ecran : hint_screen_texture, repeat_disable, filter_linear_mipmap;

void fragment() {
	float niveau = clamp(log2(1.0 / (SCREEN_PIXEL_SIZE.y * 155.0)), 1.0, 3.5);
	vec3 fond = textureLod(ecran, SCREEN_UV, niveau).rgb;
	COLOR = vec4(mix(fond, COLOR.rgb, COLOR.a), 1.0);
}
