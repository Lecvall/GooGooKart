shader_type spatial;
render_mode cull_disabled, specular_disabled;
varying vec2 sol;
varying float marbre;
varying float rampe;
varying float niveau;
void vertex() {
	sol = VERTEX.xz;
	bool juge = COLOR.r > .98 && COLOR.g < .01 && COLOR.b > .98;
	bool jury = COLOR.r < .01 && COLOR.g > .98 && COLOR.b < .01;
	rampe = juge ? 1.0 : (jury ? 2.0 : 0.0);
	niveau = VERTEX.y / (juge ? 3.0 : 2.0);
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
	if (rampe > .5) {
		vec3 tapis = rampe < 1.5 ? vec3(.57,.11,.21) : vec3(.10,.36,.29);
		float bord = min(abs(niveau-.12), abs(niveau-.88));
		float aa = max(.001, fwidth(niveau));
		float galon = 1.0 - smoothstep(.003, .003 + aa, bord);
		vec3 tissu = mix(tapis, vec3(.91,.70,.38), galon);
		ALBEDO = OUTPUT_IS_SRGB ? tissu : pow(tissu, vec3(2.2));
	}
	ROUGHNESS = .92;
}
