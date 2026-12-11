shader_type sky;
uniform sampler2D panorama : source_color, repeat_enable, filter_linear;
void sky() {
	vec3 ciel = texture(panorama, SKY_COORDS).rgb;
	vec3 soleil = normalize(vec3(0.33, 0.077, -1.0));
	float rayon = distance(EYEDIR, soleil);
	ciel = mix(ciel, vec3(1.0, 0.79, 0.34), 0.72 * exp(-rayon * 14.0));
	COLOR = mix(ciel, vec3(1.0, 0.97, 0.81), 1.0 - smoothstep(0.016, 0.019, rayon));
}
