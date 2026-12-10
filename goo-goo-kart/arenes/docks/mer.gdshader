shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 monde;
void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = monde.xz;
	float rides = sin(p.y * 3.7 + sin(p.x * 0.63 + TIME * 0.8) * 1.4 + TIME * 1.2);
	float houle = sin(p.y * 0.75 + p.x * 0.09 + sin(p.x * 0.47) + TIME * 0.55);
	float distance_vue = length(CAMERA_POSITION_WORLD.xz - p);
	float detail = 1.0 - smoothstep(65.0, 170.0, distance_vue);
	vec3 eau = mix(vec3(0.022, 0.29, 0.43), vec3(0.06, 0.52, 0.60), houle * 0.14 + 0.48);
	eau += vec3(0.10, 0.19, 0.18) * smoothstep(0.73, 1.0, rides) * detail;
	vec2 regard = normalize(p - CAMERA_POSITION_WORLD.xz);
	float reflet = smoothstep(0.96, 0.999, dot(regard, normalize(vec2(0.33, -1.0))));
	float eclat = smoothstep(0.0, 0.82, rides * 0.55 + houle * 0.5);
	eau = mix(eau, vec3(1.0, 0.73, 0.32), reflet * (0.25 + 0.74 * eclat));
	ALBEDO = eau;
}
