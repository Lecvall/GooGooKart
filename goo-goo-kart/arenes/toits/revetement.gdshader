shader_type spatial;
varying vec3 monde;
void vertex() {
    monde = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}
float valeur(vec2 p) {
    return fract(sin(dot(mod(p, 421.),vec2(12.9898,78.233)))*4375.8545);
}
void fragment() {
    vec2 p = monde.xz;
    vec2 plan = p / 1.65;
    vec2 t = p / vec2(4.5, 3.3);
    t.x += .5*mod(floor(t.y),2.);
    vec2 joint = min(fract(t),1.-fract(t));
    float bords = smoothstep(.001,.012,min(joint.x,joint.y));
    float grain = valeur(floor(p*22.));
    float bruit = .91+.10*valeur(floor(t))+.035*grain;
    float trace = smoothstep(.91,.99,cos(length((p-vec2(-7.,20.))*vec2(.8,1.))*2.2))*(1.-smoothstep(3.,10.,length(p-vec2(-7.,20.))));
    float huile = 1.0 - smoothstep(.3,1.0,length((p - vec2(-33.,30.)) * vec2(.18,.31)) + .09 * grain);
    vec3 teinte = mix(vec3(.21,.21,.31), mix(vec3(.36,.34,.42),vec3(.41,.38,.46),step(.58,valeur(floor(t))))*bruit,bords)*(1.-.09*trace-.21*huile);
    float haut = step(3.,monde.y);
    float bord = mix(min(abs(abs(plan.x)-38.),abs(plan.y-36.)),min(abs(abs(abs(plan.x)-25.)-17.),abs(abs(plan.y+23.)-11.)),haut);
    float rose = exp(-.28*bord) * (.8+.2*sin(p.x*1.1+p.y*.23));
    float cyan = exp(-.11*length(vec2(abs(plan.x)-17.,plan.y-5.)));
    ALBEDO = teinte + vec3(.39,.018,.24)*rose + vec3(.0,.08,.11)*cyan;
    ROUGHNESS = mix(.43,.29,huile);
}
