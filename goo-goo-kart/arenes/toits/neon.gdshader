shader_type spatial;
// Décor des toits. COLOR.a vaut 1 sur une surface mate et 0 sur un néon.
// UV.x donne la phase d'un néon, UV.y l'ampleur de sa pulsation.
// UV2 est la position par rapport à l'axe d'une pale de ventilateur (0 = fixe).
render_mode specular_disabled;
void vertex() {
	float a = TIME * 5.0;
	VERTEX.xz += mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * UV2 - UV2;
}
void fragment() {
	float neon = 1.0 - COLOR.a;
	float pulse = 1.0 - UV.y * (0.5 + 0.5 * sin(TIME * 5.0 - UV.x));
	// Le tube garde un cœur clair quand on le regarde de face.
	float coeur = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = COLOR.rgb * (1.0 - neon * 0.85);
	EMISSION = neon * pulse * mix(COLOR.rgb, vec3(1.0), 0.42 * coeur);
	ROUGHNESS = 1.0;
}
