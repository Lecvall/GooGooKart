shader_type spatial;
render_mode unshaded, shadows_disabled;

// Une enveloppe alpha sans copie écran : compatible WebGL / GL Compatibility.
// Les inclusions sont projetées DANS le volume, avant les reflets de surface.
varying vec3 position_gel;
varying vec3 oeil_gel;
varying vec3 normale_face;

float segment(vec2 p, vec2 a, vec2 b) {
    vec2 axe = b - a;
    return length(p - a - axe * clamp(dot(p - a, axe) / dot(axe, axe), 0.0, 1.0));
}

float interrogation(vec2 p) {
    vec2 q = p - vec2(0.0, -0.13);
    float signe = abs(length(q) - 0.133);
    if (q.y > 0.0 && q.y > q.x * 1.23) {
        signe = min(length(q - vec2(-0.133, 0.0)), length(q - vec2(0.084, 0.103)));
    }
    signe = min(signe, segment(p, vec2(0.084, -0.027), vec2(0.0, 0.051)));
    signe = min(signe, segment(p, vec2(0.0, 0.051), vec2(0.0, 0.091)));
    signe = min(signe, length(p - vec2(0.0, 0.226)));
    // Diffusion dans la gelée, y compris au gros plan.
    float aa = max(fwidth(signe), 0.006);
    return 1.0 - smoothstep(0.050 - aa, 0.050 + aa, signe);
}

vec2 projeter(vec3 p, vec3 n) {
    if (abs(n.x) > 0.5) { return vec2(-p.z * n.x, -p.y); }
    if (abs(n.y) > 0.5) { return vec2(p.x, -p.z * n.y); }
    return vec2(p.x * n.z, -p.y);
}

// Sphères internes à plusieurs profondeurs, sans géométrie supplémentaire.
vec3 bulle(vec3 origine, vec3 rayon, vec3 centre, float taille) {
    vec3 vers_centre = centre - origine;
    float profondeur = dot(vers_centre, rayon);
    vec3 ecart = rayon * profondeur - vers_centre;
    float d = length(ecart) / taille;
    float aa = max(fwidth(d), 0.035);
    float disque = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, d);
    float couronne = smoothstep(0.68, 0.96, d) * disque;
    float reflet = 1.0 - smoothstep(0.15, 0.38, length(ecart / taille - vec3(-0.28, 0.36, 0.18)));
    float visible = step(0.0, profondeur) * (1.0 - smoothstep(0.6, 1.0, profondeur));
    return vec3(disque * 0.12, couronne * 0.48, reflet * disque) * visible;
}

void vertex() {
    normale_face = NORMAL;
    vec3 coeur = clamp(VERTEX, vec3(-0.29), vec3(0.29));
    vec3 direction = normalize(VERTEX - coeur);
    VERTEX = coeur + direction * 0.21;
    NORMAL = normalize(direction + VERTEX * 0.18);
    position_gel = VERTEX;
    float t = TIME + MODEL_MATRIX[3].x * 0.41 + MODEL_MATRIX[3].z * 0.17;
    float souffle = sin(t * 2.2);
    vec3 echelle = vec3(1.0 - souffle * 0.018, 1.0 + souffle * 0.036, 1.0 - souffle * 0.018);
    VERTEX *= echelle;
    // Cisaillement ondulant : le haut et le bas ne tremblent pas en bloc.
    float phase = t * 3.4 + position_gel.y * 5.0;
    VERTEX.x += 0.012 * sin(phase);
    VERTEX.z += 0.009 * cos(phase + 1.3);
    NORMAL = normalize(vec3(NORMAL.x, NORMAL.y - 0.06 * cos(phase) * NORMAL.x + 0.045 * sin(phase + 1.3) * NORMAL.z, NORMAL.z) / echelle);
    float angle = t * 0.65;
    mat2 rotation = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
    VERTEX.xz = rotation * VERTEX.xz;
    NORMAL.xz = rotation * NORMAL.xz;
    float hauteur = 0.15 + 0.09 * souffle;
    VERTEX.y += hauteur;
    // Rotation et échelle du modèle (dont le tween de ramassage), sans inverse 4x4.
    vec3 camera = (INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz) * mat3(MODEL_MATRIX);
    camera /= vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz));
    camera.y -= hauteur;
    camera.xz = transpose(rotation) * camera.xz;
    oeil_gel = camera / echelle;
}

void fragment() {
    vec3 vue = normalize(oeil_gel - position_gel);
    vec3 n = normalize(NORMAL);
    float incidence = max(dot(n, normalize(VIEW)), 0.0);
    float fresnel = pow(1.0 - incidence, 2.4);
    vec2 surface = projeter(position_gel, normale_face);
    float epaisseur = smoothstep(0.19, 0.50, max(abs(surface.x), abs(surface.y)));
    float densite = max(epaisseur * 0.65, fresnel);
    vec3 normale_monde = normalize(mat3(INV_VIEW_MATRIX) * n);
    float lumiere = dot(normale_monde, normalize(vec3(-0.45, 0.8, 0.35))) * 0.5 + 0.5;
    // Cœur lumineux, épaisseur verte plus dense, transmission teintée au contre-jour.
    vec3 couleur = mix(vec3(0.67, 1.0, 0.006), vec3(0.10, 0.43, 0.002), densite * 0.88);
    couleur *= 0.72 + 0.28 * lumiere;
    couleur += vec3(0.12, 0.15, 0.003) * pow(1.0 - incidence, 0.7) * (1.0 - fresnel);
    float caustique = sin(position_gel.y * 13.0 + sin(position_gel.x * 6.0 + TIME * 0.35));
    couleur += vec3(0.025, 0.035, 0.0) * caustique;

    // Intersection du rayon avec une couche reculée de 17 cm sous chaque face.
    float profondeur = max(dot(position_gel, normale_face) - 0.33, 0.0) / max(dot(vue, normale_face), 0.18);
    vec2 interne = projeter(position_gel - vue * profondeur, normale_face);
    float signe = interrogation(interne * 1.12);
    signe *= 1.0 - smoothstep(0.34, 0.43, max(abs(interne.x), abs(interne.y)));
    signe *= smoothstep(0.15, 0.42, dot(vue, normale_face));
    // La couche interne reste citron, adoucie par l'enveloppe qui la recouvre.
    couleur = mix(couleur, vec3(0.98, 1.0, 0.50), signe * (0.94 - 0.22 * densite));

    float t = TIME * 0.45;
    vec3 bulles = bulle(position_gel, -vue, vec3(-0.29, -0.22 + 0.018 * sin(t), 0.24), 0.063);
    bulles += bulle(position_gel, -vue, vec3(-0.19, -0.30 + 0.012 * cos(t), 0.02), 0.032);
    bulles += bulle(position_gel, -vue, vec3(0.26, 0.23 + 0.016 * sin(t + 2.0), 0.19), 0.066);
    bulles += bulle(position_gel, -vue, vec3(0.29, 0.08 + 0.014 * cos(t), -0.13), 0.032);
    bulles += bulle(position_gel, -vue, vec3(-0.23, 0.27 + 0.015 * sin(t + 1.0), -0.23), 0.046);
    couleur *= 1.0 - bulles.x;
    couleur = mix(couleur, vec3(0.80, 1.0, 0.16), clamp(bulles.y, 0.0, 1.0));
    couleur = mix(couleur, vec3(0.97, 1.0, 0.73), clamp(bulles.z, 0.0, 1.0));

    // Deux grandes sources réfléchies dans les normales arrondies, jamais dans les UV.
    vec3 reflechi = mat3(INV_VIEW_MATRIX) * reflect(-normalize(VIEW), n);
    vec3 source = normalize(vec3(-0.45, 0.70, 0.55));
    vec3 droite = normalize(cross(source, vec3(0.0, 1.0, 0.0)));
    vec3 haut = cross(droite, source);
    vec2 tache = vec2(dot(reflechi, droite), dot(reflechi, haut)) / vec2(0.72, 0.25);
    float laque = (1.0 - smoothstep(0.75, 1.0, length(tache))) * step(0.0, dot(reflechi, source));
    float reflet_second = pow(max(dot(reflechi, normalize(vec3(0.65, 0.5, -0.55))), 0.0), 18.0);
    laque = max(laque, smoothstep(0.18, 0.55, reflet_second) * 0.94);
    couleur = mix(couleur, vec3(1.0, 1.0, 0.90), laque);
    float lisere = smoothstep(0.72, 0.98, fresnel);
    couleur = mix(couleur, vec3(0.77, 1.0, 0.06), lisere * 0.70);
    ALBEDO = couleur;
    ALPHA = clamp(0.66 + densite * 0.23 + signe * 0.26 + laque * 0.42 + bulles.y * 0.15, 0.0, 0.98);
}
