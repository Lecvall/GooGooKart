shader_type spatial;
render_mode cull_disabled;

uniform sampler2D peinture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec2 coordonnees;

void vertex() {
	coordonnees = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz / vec2(71.6, 51.8) + 0.5;
}

void fragment() {
	ALBEDO = texture(peinture, coordonnees).rgb;
	ROUGHNESS = 0.22;
	SPECULAR = 0.66;
}
