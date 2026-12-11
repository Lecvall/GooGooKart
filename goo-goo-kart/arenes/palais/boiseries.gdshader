shader_type spatial;
render_mode cull_disabled, specular_disabled;
varying vec2 sol;
varying float marbre;
void vertex() {
	sol = VERTEX.xz;
	marbre = float(COLOR.r < .01 && COLOR.g > .98 && COLOR.b > .98);
}
vec3 dallage() {
	vec2 dalle = (sol + vec2(3.0, 1.0)) / 5.0;
	vec2 joint = min(fract(dalle), 1.0-fract(dalle));
	float pair = mod(floor(dalle.x)+floor(dalle.y),2.0);
	float veine = sin(sol.y*.61 + sol.x*.42 + 1.4*sin(sol.x*.27) + .36*sin(sol.y*1.9));
	vec3 pierre = mix(vec3(.66,.57,.45),vec3(.82,.75,.66),pair);
	pierre *= 1.0-.071*pow(abs(veine),24.0);
	pierre *= mix(.76,1.0,smoothstep(.0,.012,min(joint.x,joint.y)));
	return OUTPUT_IS_SRGB ? pierre : pow(pierre,vec3(2.2));
}
void fragment() {
	vec3 teinte = COLOR.rgb * .69;
	ALBEDO = marbre > .5 ? dallage() : (OUTPUT_IS_SRGB ? pow(teinte,vec3(1.0/2.2)) : teinte);
	ROUGHNESS = .92;
}
