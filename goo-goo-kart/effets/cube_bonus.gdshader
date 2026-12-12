shader_type spatial;
render_mode unshaded, shadows_disabled;

// Gel opaque : profondeur et reflets simulés, sans copie écran ni réfraction.

float segment(vec2 p, vec2 a, vec2 b) {
    vec2 axe = b - a;
    return length(p - a - axe * clamp(dot(p - a, axe) / dot(axe, axe), 0.0, 1.0));
}

float bulle(vec2 p, vec2 centre, float rayon) {
    p *= 0.90;
    vec2 q = p - centre;
    float couronne = 1.0 - smoothstep(0.006, 0.016, abs(length(q) - rayon));
    float reflet = 1.0 - smoothstep(0.0, rayon * 0.35, length(q - vec2(-rayon * 0.3, -rayon * 0.4)));
    return max(couronne * 0.45, reflet);
}

void vertex() {
    // Arrondi géométrique du BoxMesh subdivisé, sans modèle ni script par cube.
    vec3 coeur = clamp(VERTEX, vec3(-0.30), vec3(0.30));
    vec3 direction = normalize(VERTEX - coeur);
    VERTEX = coeur + direction * 0.20;
    NORMAL = direction;
    float t = TIME + MODEL_MATRIX[3].x * 0.41 + MODEL_MATRIX[3].z * 0.17;
    float souffle = sin(t * 2.2);
    VERTEX *= vec3(1.0 - souffle * 0.018, 1.0 + souffle * 0.036, 1.0 - souffle * 0.018);
    float angle = t * 0.65;
    mat2 rotation = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
    VERTEX.xz = rotation * VERTEX.xz;
    NORMAL.xz = rotation * NORMAL.xz;
    VERTEX.y += 0.15 + 0.09 * sin(t * 2.2);
}

void fragment() {
    vec2 p = fract(UV * vec2(3.0, 2.0)) - 0.5;
    float face = clamp(dot(normalize(NORMAL), normalize(vec3(-0.4, 0.7, 0.6))), 0.0, 1.0);
    float fresnel = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 2.4);
    float ventre = 1.0 - smoothstep(0.23, 0.49, max(abs(p.x), abs(p.y)));
    vec3 couleur = mix(vec3(0.25, 0.58, 0.003), vec3(0.57, 0.88, 0.012), face);
    couleur = mix(couleur, vec3(0.46, 0.77, 0.006), ventre * 0.48);
    float vague = sin(p.y * 19.0 + sin(p.x * 6.0 + TIME * 0.45) * 0.8);
    couleur += vec3(0.035, 0.035, 0.003) * smoothstep(0.0, 0.3, vague);
    couleur = mix(couleur, vec3(0.75, 1.0, 0.025), fresnel * 0.85);
    // Reflets crème larges qui glissent sur la matière pendant la rotation.
    float reflet = pow(max(dot(reflect(-normalize(VIEW), normalize(NORMAL)), normalize(vec3(-0.45, 0.8, 0.35))), 0.0), 22.0);
    couleur = mix(couleur, vec3(0.96, 1.0, 0.57), smoothstep(0.28, 0.58, reflet) * 0.92);
    vec2 reflet_uv = (p - vec2(-0.24, -0.32)) / vec2(0.15, 0.045);
    float laque = 1.0 - smoothstep(0.75, 1.0, length(reflet_uv));
    couleur = mix(couleur, vec3(0.95, 1.0, 0.58), laque * 0.85);
    float filet = 1.0 - smoothstep(0.009, 0.021, abs(max(abs(p.x), abs(p.y)) - 0.435));
    couleur = mix(couleur, vec3(0.78, 1.0, 0.12), filet * 0.3);
    float bulles = max(bulle(p, vec2(-0.31, 0.24), 0.047), bulle(p, vec2(-0.24, 0.34), 0.025));
    bulles = max(bulles, max(bulle(p, vec2(0.29, -0.27), 0.052), bulle(p, vec2(0.34, -0.16), 0.023)));
    couleur = mix(couleur, vec3(0.9, 1.0, 0.36), bulles * 0.8);
    // Glyphe procédural sur chacune des six faces, indépendant des polices.
    p *= 0.90;
    vec2 q = p - vec2(0.0, -0.13);
    float signe = abs(length(q) - 0.133);
    if (q.y > 0.0 && q.y > q.x * 1.23) {
        signe = min(length(q - vec2(-0.133, 0.0)), length(q - vec2(0.084, 0.103)));
    }
    signe = min(signe, segment(p, vec2(0.084, -0.027), vec2(0.0, 0.051)));
    signe = min(signe, segment(p, vec2(0.0, 0.051), vec2(0.0, 0.091)));
    signe = min(signe, length(p - vec2(0.0, 0.226)));
    float aa = max(fwidth(signe), 0.002);
    couleur = mix(vec3(1.0, 0.98, 0.63), couleur, smoothstep(0.065 - aa, 0.065 + aa, signe));
    ALBEDO = couleur;
}
