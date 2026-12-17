shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

// Le cyclorama suit la caméra sans déplacer les décors ou la lumière des karts.
// Le dernier lobe du tracé est tout entier au sud (+Z).
uniform float ouverture = 86.0;
uniform bool allege = false;
varying float nuit;
varying vec3 axe;

void vertex() {
	nuit = smoothstep(ouverture - 26.0, ouverture + 23.0, CAMERA_POSITION_WORLD.z);
	axe = VERTEX / 500.0;
	MODELVIEW_MATRIX[3].xyz = vec3(0.0);
}

void fragment() {
	float h = max(0.0, axe.y);
	float ciel = 0.0;
	if (nuit < 1.0) {
		float x = (fract(UV.x * 3.0) - 0.5) * 2.094;
		float angle = atan(x, h + 0.13);
		float rayon = smoothstep(-0.15, 0.08, cos((angle + (allege ? 0.0 : sin(TIME * 0.32) * 0.105)) * 27.0));
		float fondu = 1.0 - smoothstep(0.63, 1.03, abs(x));
		ciel = 0.91 - 0.17 * min(h, 1.0) + (rayon - 0.5) * 0.126 * fondu;
	}
	if (nuit > 0.0) {
		vec2 grille = vec2(UV.x * 40.0, h * 6.37);
		vec2 cellule = floor(grille);
		vec2 code = fract((cellule * vec2(0.1031, 0.1030) + 0.17));
		code += dot(code, code.yx + 19.19);
		vec2 centre = fract(code * code.yx + code) * 0.68 + 0.16;
		vec2 p = abs(fract(grille) - centre);
		float etoile = 1.0 - smoothstep(0.03, 0.06, min(p.x, p.y) * 3.7 + max(p.x, p.y) * centre.y);
		float scene = 0.085 + 0.135 * max(0.0, 1.0 - h * 2.0) + 0.78 * etoile;
		vec2 lune = floor((axe.zy - vec2(0.43, 0.346)) * 220.0);
		if (axe.x < 0.0 && length(lune) < 21.0) {
			scene = length(lune - vec2(8.0, 6.0)) < 18.5 ? 0.115 : 0.99;
		}
		ciel = mix(ciel, scene, nuit);
	}
	if (!allege) {
		float tic = floor(TIME * 4.0);
		vec2 p = floor(FRAGCOORD.xy * 0.45);
		float grain = fract(dot(p + tic, vec2(0.06711, 0.09050)) * 52.9829);
		float rayure = step(0.993, fract(floor(UV.x * 450.0) * 0.618 + floor(TIME * 0.8) * 0.17));
		ciel += 0.022 * (grain - 0.5) - 0.025 * rayure * smoothstep(0.03, 0.42, h);
	}
	ALBEDO = vec3(ciel);
}
