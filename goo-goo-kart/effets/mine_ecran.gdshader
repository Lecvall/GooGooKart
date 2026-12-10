shader_type canvas_item;

uniform sampler2D ecran : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	vec2 grille = SCREEN_PIXEL_SIZE * 5.0;
	vec2 pixel = (floor(SCREEN_UV / grille) + 0.5) * grille;
	vec2 bloc = floor(SCREEN_UV * vec2(13.0, 20.0));
	float bruit = fract(sin(dot(bloc + floor(TIME * 9.0), vec2(13.1, 74.6))) * 1511.7);
	float coupe = step(0.85, bruit);
	vec2 decalage = vec2(SCREEN_PIXEL_SIZE.x * (2.0 + 6.0 * coupe), 0.0);
	pixel.x += (bruit - 0.9) * 0.13 * coupe;
	vec3 rgb = vec3(texture(ecran, pixel + decalage).r, texture(ecran, pixel).g,
		texture(ecran, pixel - decalage).b);
	COLOR = vec4(mix(rgb, vec3(0.85, 0.25, 0.64), coupe * 0.19), 1.0);
}
