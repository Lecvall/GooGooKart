shader_type sky;

uniform sampler2D panorama : source_color, repeat_enable, filter_linear;

void sky() {
	vec3 espace = texture(panorama, SKY_COORDS).rgb;
	if (AT_CUBEMAP_PASS) {
		// Le ruban clair renvoie la lumière des deux côtés de la boucle.
		// Conserver une bande sombre à l’horizon pour détacher les reflets.
		float hauteur = abs(EYEDIR.y);
		vec3 ruban = mix(vec3(1.0, 0.98, 0.83), vec3(0.24, 0.34, 0.65), hauteur);
		COLOR = espace + ruban * smoothstep(0.11, 0.37, hauteur);
	} else {
		COLOR = espace;
	}
}
