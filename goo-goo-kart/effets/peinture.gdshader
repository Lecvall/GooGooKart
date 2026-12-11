shader_type spatial;
render_mode specular_schlick_ggx;

// Le GLB stocke les couleurs de sommets en linéaire. Compatibility éclaire en sRGB.
varying vec3 peinture;
void vertex() {
	peinture = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		peinture = mix(12.92 * peinture, 1.055 * pow(peinture, vec3(1.0 / 2.4)) - 0.055,
				step(vec3(0.0031308), peinture));
	}
}

void fragment() {
	ALBEDO = peinture;
	ROUGHNESS = 0.62;
	SPECULAR = 0.23;
}
