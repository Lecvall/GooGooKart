shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform vec4 seve : source_color = vec4(0.39, 0.96, 0.74, 1.0);
uniform vec4 or_clair : source_color = vec4(1.0, 0.90, 0.57, 1.0);

void fragment() {
	float filet = smoothstep(0.7, 0.96, cos(UV.x * TAU * 6.0));
	float hauteur = 1.0 - UV.y;
	float fondu = smoothstep(0.0, 0.13, hauteur) * (1.0 - smoothstep(0.72, 1.0, hauteur));
	ALBEDO = mix(seve.rgb, or_clair.rgb, filet);
	ALPHA = (0.22 + 0.48 * filet) * fondu;
}
