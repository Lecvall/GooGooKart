"""Blender 5.3, axe X vers l'est, Z vers le sud, Y vers le haut en jeu."""

from math import ceil, cos, sin, tau
from pathlib import Path
from runpy import run_path

import bpy
from mathutils import Vector

source = Path(__file__).resolve().parent
dest = source.parents[2] / "goo-goo-kart/modes/course/empire"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0

# Profil par morceaux. Les poignées des courbes sont données dans le plan du tableau.
points = []
trous = set()
reperes = {}
tremplins = []


def point(x, z, h):
    return Vector((x, h, z))


def marque(nom):
    reperes[nom] = len(points) - 1


def ligne(x, z, h):
    a, b = points[-1], point(x, z, h)
    n = ceil((b - a).length / 2.5)
    points.extend(a.lerp(b, i / n) for i in range(1, n + 1))


def courbe(b, c, d):
    a = points[-1]
    b, c, d = [point(*p) for p in (b, c, d)]
    n = ceil(((a - b).length + (b - c).length + (c - d).length) / 2.3)
    for i in range(1, n + 1):
        t = i / n
        points.append(
            a * (1 - t) ** 3
            + b * 3 * t * (1 - t) ** 2
            + c * 3 * t * t * (1 - t)
            + d * t**3
        )


def saut(signe, vide, portee):
    # La projection garde une branche haute au-dessus du croisement.
    a = points[-1]
    tremplins.append((a, signe, portee))
    bord = len(points) - 1
    ligne(a.x + signe * vide, a.z, a.y)
    trous.update(range(bord, len(points) - 1))


points.append(point(68, 0, 13))
marque("Départ")
courbe((182, 0, 13), (244, -94, 60), (244, -205, 89))
marque("1")
courbe((244, -330, 122), (166, -428, 124), (70, -428, 127))
marque("Pont")
ligne(36, -428, 128)
ligne(26, -428, 130)
saut(-1, 14, 22)
ligne(-22, -428, 131)
ligne(-33, -428, 132)
ligne(-43, -428, 134)
saut(-1, 14, 22)
ligne(-105, -428, 137)
marque("2")
courbe((-130, -428, 138), (-140, -405, 139), (-163, -425, 141))
courbe((-186, -445, 143), (-194, -423, 144), (-223, -430, 147))
marque("Versant")
courbe((-306, -450, 156), (-360, -403, 172), (-360, -341, 184))
courbe((-360, -283, 195), (-311, -261, 202), (-281, -281, 205))
courbe((-251, -301, 208), (-218, -306, 208), (-218, -269, 208))
marque("3")
courbe((-218, -234, 208), (-218, -221, 156), (-218, -180, 156))
courbe((-218, -140, 156), (-158, -140, 156), (-158, -180, 156))
marque("Montée")
courbe((-158, -208, 156), (-158, -279, 240), (-158, -307, 240))
marque("4")
courbe((-158, -326, 240), (-149, -335, 240), (-130, -335, 240))
marque("Entrée")


# Quarts de cercle de 20 m en plan. Les coudes à angle droit et les rampes
# sont indépendants pour garder les sols plats au droit des portes blindées.
def coude(x, z):
    a = points[-1]
    b = point(x, z, a.y)
    direction = a - points[-2]
    direction.y = 0
    direction.normalize()
    milieu = a + direction * 20
    courbe(
        *[
            (p.x, p.z, p.y)
            for p in (a.lerp(milieu, 0.552285), b.lerp(milieu, 0.552285), b)
        ]
    )


def rampe(x, z, h):
    a = points[-1]
    b = point(x, z, h)
    u, v = a.lerp(b, 0.28), a.lerp(b, 0.72)
    courbe((u.x, u.z, a.y), (v.x, v.z, b.y), (x, z, h))


ligne(-110, -335, 240)
coude(-90, -315)
rampe(-90, -242, 212)
coude(-70, -222)
ligne(-50, -222, 212)
coude(-30, -242)
rampe(-30, -315, 229)
coude(-10, -335)
marque("Sas")
rampe(90, -335, 210)
coude(110, -315)
marque("Descente")
rampe(110, -148, 157)
coude(90, -128)
ligne(70, -128, 157)
coude(50, -148)
marque("Retour")
rampe(50, -248, 110)
coude(30, -268)
ligne(25, -268, 110)
coude(5, -248)
ligne(5, -191, 110)
marque("Puits")
# Vide vertical. La trajectoire guide le bot, sans porte en l'air.
for j in range(1, 51):
    t = j / 50
    trous.add(len(points) - 1)
    points.append(point(5, -191 + 30 * t, 110 - 42 * t * t))
marque("Fond")
# La chaussée est déjà inclinée au point de contact et s'adoucit vers la sortie.
courbe((5, -121, 40), (5, -84, 2), (5, -43, 2))
tunnel = next(i for i in range(reperes["Fond"], len(points)) if points[i].z >= -124)
linteau = points[tunnel]
marque("Sortie")
ligne(5, 30, 2)
courbe((5, 73, 2), (-33, 112, 3), (-78, 112, 5))
courbe((-138, 112, 8), (-130, 47, 9), (-96, 22, 10))
courbe((-73, 5, 11), (-56, 0, 11), (-32, 0, 11))
ligne(-18, 0, 12.7)
ligne(-7, 0, 14.3)
saut(1, 24, 34)
ligne(43, 0, 13)
ligne(68, 0, 13)
points.pop()
N = len(points)
distances = [0]
for i, p in enumerate(points):
    distances.append(distances[-1] + (points[(i + 1) % N] - p).length)


def entre(i, a, b):
    return reperes[a] <= i < reperes[b]


def largeur(i):
    if entre(i, "Entrée", "Sortie"):
        return 10
    return 10 + 2 * min(
        1,
        abs(distances[i] - distances[reperes["Entrée"]]) / 24,
        abs(distances[i] - distances[reperes["Sortie"]]) / 24,
    )


def tranche(i, x=0, h=0):
    i %= N
    d = points[(i + 1) % N] - points[i - 1]
    droite = Vector((-d.z, 0, d.x)).normalized()
    return points[i] + droite * x + Vector((0, h, 0))


for nom, i in reperes.items():
    print(nom, points[i], distances[i])
print("Longueur", distances[-1])

# Couleurs de sommets, un seul matériau partagé. Les objets -col portent les collisions statiques.
m = bpy.data.materials.new("Émail")
m.use_nodes = True
bs = m.node_tree.nodes.get("Principled BSDF")
attr = m.node_tree.nodes.new("ShaderNodeVertexColor")
attr.layer_name = "Encres"
m.node_tree.links.new(attr.outputs["Color"], bs.inputs["Base Color"])
bs.inputs["Roughness"].default_value = 0.82
V, F, C = [], [], []


def face(pts, c):
    F.append(tuple(range(len(V), len(V) + len(pts))))
    V.extend((x, -z, y) for x, y, z in pts)
    C.extend([c] * len(pts))


def finir(nom):
    mesh = bpy.data.meshes.new(nom)
    mesh.from_pydata(V, [], F)
    col = mesh.color_attributes.new(name="Encres", type="BYTE_COLOR", domain="POINT")
    palette = {
        h: [int(h[i : i + 2], 16) / 255 for i in (0, 2, 4)] + [1] for h in set(C)
    }
    col.data.foreach_set("color_srgb", [v for h in C for v in palette[h]])
    obj = bpy.data.objects.new(nom, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(m)
    V.clear()
    F.clear()
    C.clear()
    return obj


def boite(p, d, c):
    a, b, h = [v / 2 for v in d]
    v = [
        Vector(p) + Vector((i * a, j * b, k * h))
        for j in (-1, 1)
        for i, k in ((-1, -1), (-1, 1), (1, 1), (1, -1))
    ]
    face(v[:4][::-1], c)
    face(v[4:], c)
    for i in range(4):
        face([v[(i - 1) % 4], v[i], v[4 + i], v[4 + (i - 1) % 4]], c)


rouge = "eb243e"
blanc = "fff8ed"
acier = "64768a"
nuit = "263952"
or_ = "ffb544"


def ruban(i, x, y, h, k, c, inverser=False):
    # x, y sont des fractions de demi-largeur, h et k des hauteurs.
    a, b = largeur(i), largeur((i + 1) % N)
    face(
        [
            tranche(i, x * a, h),
            tranche(i, y * a, k),
            tranche(i + 1, y * b, k),
            tranche(i + 1, x * b, h),
        ][:: -1 if inverser else 1],
        c,
    )


for i in range(N):
    if i not in trous:
        ruban(i, -1, 1, 0, 0, "53616b" if entre(i, "Entrée", "Sortie") else "597598")
# Prolonger la tangente de réception sous les pilotes les plus lents.
fond = reperes["Fond"]
pente = (points[fond + 1].y - points[fond].y) / (points[fond + 1].z - points[fond].z)
a, b = tranche(fond, -10), tranche(fond, 10)
amont = Vector((0, -30 * pente, -30))
face([a + amont, b + amont, b, a], "536374")
finir("Route-col")
for i in range(N):
    if i in trous:
        continue
    ruban(i, 1, -1, -1, -1, nuit)
    for s in [-1, 1]:
        ruban(i, s, s, 0, -1, acier)
        if entre(i, "Entrée", "Sortie"):
            ruban(i, s * 0.83, s * 0.86, 0.024, 0.024, or_)
            ruban(
                i,
                s * 0.86,
                s,
                0.02,
                0.02,
                "192736" if int(distances[i] / 2) % 2 else or_,
            )
        else:
            ruban(i, s * 0.83, s * 0.86, 0.024, 0.024, blanc)
            ruban(
                i,
                s * 0.86,
                s,
                0.02,
                0.02,
                rouge if int(distances[i] / 5) % 2 else blanc,
            )
    if int(distances[i] / 5) % 2 == 0:
        ruban(i, -0.009, 0.009, 0.025, 0.025, "c4d2da")
for i in range(N):
    if (i - 1 in trous) != (i in trous):
        demi = largeur(i)
        face(
            [
                tranche(i, x, h)
                for x, h in [(-demi, 0), (demi, 0), (demi, -1), (-demi, -1)]
            ],
            rouge,
        )
finir("Rives")
for i in range(N):
    if i in trous:
        continue
    for s in [-1, 1]:
        ruban(i, s, s, 1.1, 0, nuit, s > 0)
        ruban(i, s, s, 1.35, 1.1, rouge, s > 0)
        ruban(i, s, s * 1.04, 1.35, 1.35, blanc, s < 0)
        ruban(i, s * 1.04, s * 1.04, 0, 1.35, acier, s > 0)
finir("Glissières")
# Seule la face intérieure arrête les karts. La peinture et le chaperon
# n'ont pas besoin de triangles de collision dans le navigateur.
for i in range(N):
    if i not in trous:
        for s in (-1, 1):
            ruban(i, s, s, 1.35, 0, nuit, s > 0)
garde_corps = finir("Bords-colonly")
for a, s, _ in tremplins:
    for x in (-7, 0, 7):
        for j in (3, 7):
            p = a + Vector((-j * s, 0.07 - j * (0.20 if s < 0 else 1.6 / 11), x))
            face(
                [
                    p + Vector((dx * s, dx * (0.20 if s < 0 else 1.6 / 11), z))
                    for dx, z in [(-1, -2), (1, 0), (-1, 2)]
                ],
                or_,
            )
finir("Tremplins")
for i in range(N):
    if (
        entre(i, "Entrée", "Sortie")
        or i in trous
        or entre(i, "Versant", "Entrée")
        or (i < reperes["Pont"] and distances[i] > 40)
        or int(distances[i] / 34) == int(distances[i - 1] / 34)
    ):
        continue
    x, h, z = points[i]
    if abs(x - 5) < 20 and abs(z) < 20:
        continue
    boite((x, (h - 12) / 2 - 1, z), (5, h + 12, 5), acier)
    boite((x, h - 2, z), (8, 2, 8), nuit)
finir("Pilotis")


# Les trois travées de descente sont fermées par des cloisons métalliques.
# Leurs plafonds suivent la pente moyenne, avec du dégagement pour les sauts.
def travée(debut, fin, axe):
    a = points[reperes[debut]]
    b = point(*fin)
    # Repère horizontal du couloir. Parois inclinées seulement en élévation.
    sens = Vector(axe)
    droite = Vector((-sens.z, 0, sens.x))
    longueur = (b - a).dot(sens)

    def p(x, y, d):
        return (
            a + droite * x + Vector((0, y + (b.y - a.y) * d / longueur, 0)) + sens * d
        )

    def pan(x1, y1, x2, y2, d1, d2, c):
        face([p(x1, y1, d1), p(x2, y2, d1), p(x2, y2, d2), p(x1, y1, d2)], c)

    for s in (-1, 1):
        pan(
            12 * s,
            17,
            12 * s,
            -10,
            0 if s < 0 else longueur,
            longueur if s < 0 else 0,
            acier,
        )
    finir("Cloisons" + debut + "-col")
    pan(12, 17, -12, 17, 0, longueur, nuit)
    finir("Toit" + debut + "-col")
    for s in (-1, 1):
        pan(11.9 * s, -9, 11.9 * s, 3, 0, longueur, "283745")
        pan(11.8 * s, 3, 11.8 * s, 3.55, 0, longueur, rouge)
        pan(11.9 * s, 12, 7 * s, 16.9, 0, longueur, "394955")
        pan(11.8 * s, 9, 11.8 * s, 9.3, 0, longueur, "b4ced5")
        for d in range(1, int(longueur) - 2, 12):
            pan(11.75 * s, -9, 11.75 * s, 12, d, d + 1, "3c4d5b")
            pan(11.7 * s, 4, 11.7 * s, 8, d, d + 0.45, blanc)
            pan(11.75 * s, 12, 7 * s, 16.8, d, d + 1, "26303a")
            pan(s * 7, 16.8, s * 0.01, 16.8, d, d + 1, "26303a")
            pan(s * 5, 16.65, s * 0.01, 16.65, d + 1, d + 2.5, "faffff")
    finir("Armatures" + debut)


travée("Sas", (90, -335, 210), (1, 0, 0))
travée("Descente", (110, -148, 157), (0, 0, 1))
travée("Retour", (50, -248, 110), (0, 0, -1))


# Salle du garde, locaux blindés des trois changements de cap et accès au puits.
def mur(x1, z1, x2, z2, bas, haut, c=acier):
    boite(
        ((x1 + x2) / 2, (bas + haut) / 2, (z1 + z2) / 2),
        (max(1, x2 - x1), haut - bas, max(1, z2 - z1)),
        c,
    )


def raccord(x, z, rx, rz, bas, sol, haut):
    # Le rayon des coudes vaut 20 m. Laisser au moins 1,10 m entre le
    # chaperon (rayon de 9,60 m) et le mur, y compris au milieu du virage.
    # Les faces rejoignent les cloisons des galeries à 8 m du centre et
    # la face extérieure des murs épais à 8,50 m.
    def bord(t, h):
        return point(x + rx * cos(t * tau / 4), z + rz * sin(t * tau / 4), h)

    for k in range(8):
        for h1, h2, c in [
            (bas, sol + 2, nuit),
            (sol + 2, sol + 2.35, rouge),
            (sol + 2.35, sol + 2.46, blanc),
            (sol + 2.46, sol + 8, acier if k not in (1, 6) else nuit),
            (sol + 8, sol + 8.3, nuit),
            (sol + 8.3, haut, acier),
        ]:
            pan = [
                bord(k / 8, h1),
                bord((k + 1) / 8, h1),
                bord((k + 1) / 8, h2),
                bord(k / 8, h2),
            ]
            face(pan[::-1] if rx * rz > 0 else pan, c)


mur(-130, -347, -10, -347, 205, 257)
mur(-130, -323, -110, -323, 205, 257)
raccord(-110, -315, 8.5, -8.5, 205, 240, 257)
mur(-102, -315, -102, -210, 205, 257)
mur(-110, -323, -102, -315, 204, 205, nuit)
mur(-102, -210, -10, -210, 205, 257)
mur(-10, -323, -10, -210, 205, 257)
mur(-102, -347, -10, -210, 204, 205, nuit)
# Les angles extérieurs sont carrés. Le virage de la route s'inscrit dans la salle.
mur(90, -347, 122, -347, 201, 227)
mur(122, -347, 122, -315, 201, 227)
raccord(90, -315, 8, -8, 201, 210, 227)
mur(38, -116, 122, -116, 147, 174)
mur(38, -148, 38, -116, 147, 174)
mur(122, -148, 122, -116, 147, 174)
raccord(90, -148, 8, 8.5, 147, 157, 174)
mur(70, -140, 90, -140, 147, 174)
raccord(70, -148, -8, 8.5, 147, 157, 174)
mur(-7, -280, 62, -280, 100, 127)
mur(62, -280, 62, -248, 100, 127)
mur(-7, -280, -7, -191, 100, 127)
mur(17, -248, 17, -241, 100, 127)
mur(17, -241, 26, -241, 100, 127)
mur(26, -241, 26, -199, 100, 127)
mur(17, -199, 26, -199, 100, 127)
mur(17, -199, 17, -191, 100, 127)
mur(17, -241, 26, -199, 109, 110, nuit)
raccord(30, -248, 8, -8.5, 100, 110, 127)
mur(25, -256, 30, -256, 100, 127)
raccord(25, -248, -8.5, -8.5, 100, 110, 127)
mur(-7, -191, -5, -191, 100, 127)
mur(15, -191, 17, -191, 100, 127)
for s in [-1, 1]:
    mur(5 + s * 10.5, -191, 5 + s * 10.5, linteau.z, linteau.y - 2, 127)
    for i in range(tunnel, reperes["Sortie"]):
        ruban(i, s, s, 12, -1, acier, s > 0)
boite((5, 88, -192), (20, 42, 2), acier)
mur(-5, linteau.z, 15, linteau.z + 1, linteau.y + 10, 128)
finir("Parois-col")
mur(-102, -347, -10, -210, 257, 258, nuit)
mur(-130, -347, -102, -323, 257, 258, nuit)
mur(-110, -323, -102, -315, 257, 258, nuit)
mur(-10, -347, -10, -323, 246, 257, acier)
mur(90, -347, 122, -315, 227, 228, nuit)
mur(38, -148, 122, -116, 174, 175, nuit)
mur(-7, -280, 62, -248, 127, 128, nuit)
mur(-7, -248, 26, -191, 127, 128, nuit)
mur(-6, -191, 16, linteau.z + 1, 127, 128, nuit)
for i in range(tunnel, reperes["Sortie"]):
    ruban(i, 1, -1, 10, 10, nuit)
finir("Plafonds-col")

# Cadres de sas, linteaux massifs et balisage des couloirs.
for x, h, z in [
    (-131, 240, -335),
    (-113, 240, -335),
    (-10, 229, -335),
    (88, 210, -335),
]:
    for s in [-1, 1]:
        boite((x, h + 5, z + 11 * s), (3, 16, 2), nuit)
        boite((x - 1.6, h + 5, z + 11 * s), (0.3, 12, 1.2), rouge)
    boite((x, h + 14, z), (3, 5, 24), nuit)
    boite((x - 1.6, h + 12, z), (0.3, 0.7, 21), rouge)
    for j in range(-4, 5):
        boite((x - 1.61, h + 14, z + j * 2), (0.35, 1.4, 1), or_)
for x in range(-95, -12, 14):
    boite((x, 256, -278), (1.6, 2, 135), "354251")
    for z in range(-330, -210, 23):
        boite((x, 254.9, z), (1.3, 0.3, 14), blanc)
for x in (-101, -11):
    for z in range(-318, -210, 12):
        boite((x, 231, z), (1.5, 51, 2), nuit)
        boite((x, 231, z), (1.8, 1, 2.1), rouge)
# Chaque série pointe dans la direction de la prochaine ligne droite.
for x, z, h, dx, dz in [
    (121, -335, 210, 0, 1),
    (110, -117, 157, -1, 0),
    (39, -128, 157, 0, -1),
    (50, -279, 110, -1, 0),
    (-6, -268, 110, 0, 1),
]:
    sens = Vector((dx, 0, dz))
    for j in (-6, 0, 6):
        a = Vector((x, h + 5, z)) + sens * j
        for t in [-1, 1]:
            u = -3 * sens + Vector((0, 3 * t, 0))
            v = -1.7 * sens
            face([a, a + u, a + u + v, a + v], or_)
for s in [-1, 1]:
    if s < 0:
        boite((5 + s * 11.2, 113, -220), (1, 1, 56), rouge)
        boite((5 + s * 11.2, 121, -220), (1, 0.5, 56), blanc)
    boite((5 + s * 10.5, 7, -43), (1.5, 12, 3), rouge)
    boite((5 + s * 10.55, 112, -192), (1, 5, 2), rouge)
    for h in range(72, 124, 10):
        boite(
            (5 + s * 9.9, h, (linteau.z - 191) / 2), (0.3, 0.75, linteau.z + 191), blanc
        )
    for i in range(tunnel, reperes["Sortie"]):
        for h, couleur in [(3, rouge), (7, blanc)]:
            ruban(i, s * 0.99, s * 0.99, h + 0.25, h - 0.25, couleur, s > 0)
    boite((5 + s * 9.9, 94, linteau.z - 0.3), (0.5, 64, 0.5), rouge)
boite((5, 13, -43), (22, 2, 3), rouge)

for h in range(70, 121, 10):
    for s in (-1, 1):
        a = Vector((5, h, linteau.z - 0.2))
        u = Vector((s * 7, 4, 0))
        v = Vector((0, 2, 0))
        face([a, a + u, a + u + v, a + v], or_)
finir("Portiques")


# Chaque profil horizontal part du pied du massif, suit la chaussée à 80 cm
# sous le tablier, puis remonte contre la rive intérieure jusqu'à la neige.
def corniche(i, petit=False):
    p = points[i]
    ondulation = sin(distances[i] * 0.062)
    cap = point(-278, -353, 226) if petit else point(22, -245, 238)
    rebord = tranche(i, -15, 2)
    haut = rebord.lerp(cap, 0.41 if petit else 0.17)
    haut.y = 224 if petit else 238
    if not petit:
        haut.x = min(haut.x, 174)
        haut.z = max(haut.z, -384)
    return [
        tranche(i, 43 + 10 * ondulation, -p.y - 12),
        tranche(i, 24 + 5 * ondulation, -p.y * 0.56),
        tranche(i, 16 + 3 * ondulation, -8),
        tranche(i, 14 + 2 * ondulation, -0.8),
        tranche(i, -13.6, -0.8),
        rebord,
        tranche(i, -20 + ondulation * 2, 12 + 6 * ondulation),
        haut,
        haut.lerp(cap, 0.13) + Vector((0, 20 if not petit else 14, 0)),
    ]


def profils(debut, fin, petit=False):
    # Espacement limité dans les courbes pour ne pas mordre sur la piste.
    return [corniche(i, petit) for i in range(debut, fin, 5)]


def flanc(x, z, tx, tz):
    # Les deux baies occupent chacune une face entre deux anneaux.
    return [
        point(x + (tx - x) * t, z + (tz - z) * t, h)
        for t, h in [
            (0, -12),
            (0, 1),
            (0, 14),
            (0.12, 40),
            (0.2, 75),
            (0.4, 130),
            (0.72, 190),
            (1, 238),
            (1, 258),
        ]
    ]


def montagne(colonnes, nom, sommet, ouvertures=()):
    petit = nom == "PetitPic"
    # Épaules arrondies, limite des neiges irrégulière, deux couronnes de neige.
    for i, c in enumerate(colonnes):
        for t, hauteur, amplitude in [
            (0.22, 0.29, 0.12),
            (0.59, 0.73, 0.045),
            (0.88, 0.96, 0.01),
        ]:
            v = c[8].lerp(sommet, t)
            v.y = c[8].y + (sommet.y - c[8].y) * (
                hauteur + amplitude * (sin(i * 0.83) + sin(i * 0.37) * 0.65)
            )
            c.append(v)
        c.append(sommet)
    roches = ["90b0cb", "9fbed6", "a8c6dc", "9dbad5", "8fadc9"]
    neiges = ["e4f6ff", "f7fdff", "d3edff", "effaff"]
    for i, c in enumerate(colonnes):
        prec = colonnes[i - 1]
        for j in range(len(c) - 1):
            if (i, j) in ouvertures:
                continue
            neige = j >= 9 or (
                j in (2, 3, 4) and (petit or 13 <= i < len(colonnes) - 5)
            )
            palette = neiges if neige else roches
            teinte = palette[(i // 2 + j + int(2 * sin(i * 0.27))) % len(palette)]
            pts = [prec[j], c[j], c[j + 1]]
            if j < len(c) - 2:
                pts.append(prec[j + 1])
            face(pts, teinte)
    finir(nom)


grand = [
    flanc(*v)
    for v in [
        (-140, -350, -130, -348),
        (-140, -321, -130, -322),
        (-140, -261, -127, -265),
        (-140, -203, -120, -212),
        (-131, -149, -108, -166),
        (-115, -104, -94, -144),
        (-87, -67, -72, -124),
        (-54, -50, -44, -115),
        (-29, -44, -26, -108),
        (-5, -43, -5, -102),
        (15, -43, 15, -97),
        (35, -41, 32, -91),
    ]
]
# Le talus rejoint la grille par dessous, sans couper les caméras de départ.
grand.append(
    [
        point(46, z, h)
        for z, h in [
            (12, -12),
            (2, 3),
            (-7, 8),
            (-12, 10),
            (-19, 12),
            (-28, 17),
            (-42, 29),
            (-87, 238),
            (-107, 258),
        ]
    ]
)
grand += profils(0, reperes["Pont"])
grand += [
    flanc(*v)
    for v in [
        (54, -402, 52, -376),
        (4, -401, 4, -375),
        (-52, -401, -48, -374),
        (-93, -395, -92, -369),
        (-132, -375, -120, -361),
    ]
]
montagne(grand, "GrandPic", point(10, -246, 409), [(1, 7), (10, 1)])

petit = profils(reperes["Versant"], reperes["3"] - 24, True)
for x, z in [(-235, -310), (-220, -338), (-214, -370), (-216, -395)]:
    petit.append(
        [
            point(-278 + (x + 278) * r, -353 + (z + 353) * r, h)
            for h, r in [
                (-12, 1.35),
                (65, 1.2),
                (106, 1.08),
                (145, 1),
                (162, 0.98),
                (182, 0.93),
                (205, 0.86),
                (224, 0.75),
                (238, 0.64),
            ]
        ]
    )
montagne(petit, "PetitPic", point(-278, -353, 308))


# L'éperon entre les deux sommets porte l'épingle du col.
def epaule(i):
    y = points[i].y
    t = min(1, (reperes["Entrée"] - i) / 22)
    return [
        tranche(i, x * t, h)
        for x, h in [
            (-25, -y - 12),
            (-16, -42),
            (-14, -4),
            (-13, -0.85),
            (14, -0.85),
            (18, -6),
            (25, -42),
            (30, -y - 12),
        ]
    ]


for i in range(reperes["3"] - 24, reperes["Entrée"]):
    a, b = epaule(i), epaule(i + 1)
    for j, c in enumerate(
        ["83a4bc", "a5c1dc", "c6deea", "eff9ff", "ccdfee", "9bb5ce", "86a9c5"]
    ):
        face([a[j], a[j + 1], b[j + 1], b[j]], c)
finir("Col")


# Un socle continu et des épaulements arrondis lient les deux pics.
def contrefort(x, z, profils):
    def sommet(rang, i):
        rx, rz, h = profils[rang]
        angle = i * tau / 44
        r = 1 + 0.026 * sin(angle * 5) + 0.026 * cos(angle * 8)
        return point(x + rx * cos(angle) * r, z + rz * sin(angle) * r, h)

    for k in range(len(profils) - 1):
        for i in range(44):
            face(
                [
                    sommet(k, i),
                    sommet(k, i + 1),
                    sommet(k + 1, i + 1),
                    sommet(k + 1, i),
                ],
                ["92aec7", "b2cfdf", "c9dfe9", "dbeef6", "edf8fe"][min(4, k)],
            )


contrefort(
    -190,
    -258,
    [
        (184, 204, -12),
        (166, 190, 20),
        (146, 174, 48),
        (117, 145, 86),
        (87, 124, 122),
        (60, 101, 143),
        (0, 0, 151),
    ],
)
contrefort(
    -55,
    -157,
    [
        (454, 382, -32),
        (436, 363, -22),
        (410, 351, -14),
        (400, 336, -11),
        (389, 326, -10),
        (0, 0, -10),
    ],
)
finir("Socle")


# Charger le décor sans installer de module dans Blender.
habiller = run_path(str(source / "decor.py"))["habiller"]
habiller(points, distances, reperes, tranche, boite, face, finir, V)

bpy.ops.export_scene.gltf(
    filepath=str(dest / "massif.glb"), export_animations=False, export_apply=True
)
garde_corps.hide_set(True)
garde_corps.hide_render = True
bpy.ops.wm.save_as_mainfile(filepath=str(source / "Empire.blend"), compress=True)


def vec(p):
    return ",".join(f"{v:.4f}" for v in p)


data = ",".join("0,0,0,0,0,0," + vec(p) for p in points)
(dest / "trace.tres").write_text(f"""[gd_resource type="Curve3D" format=3]

[resource]
closed = true
bake_interval = 0.6
_data = {{
"points": PackedVector3Array({data}),
"tilts": PackedFloat32Array({",".join("0" for p in points)})
}}
point_count = {N}
""")
# Aucune porte sur une rupture, y compris au début de la zone de réception.
portes = []
derniere = 0
for i, d in enumerate(distances[:-1]):
    if d - derniere < 23 or distances[-1] - d < 18:
        continue
    if any(j in trous for j in range(i - 6, i + 5)):
        continue
    portes.append(vec(points[i]))
    derniere = d
scene = f"""[gd_scene format=3]

[ext_resource type="PackedScene" path="res://modes/course/piste_base.tscn" id="1"]
[ext_resource type="Curve3D" path="res://modes/course/empire/trace.tres" id="2"]
[ext_resource type="PackedScene" path="res://modes/course/empire/massif.glb" id="3"]
[ext_resource type="Script" path="res://modes/course/empire/tremplin.gd" id="4"]
[ext_resource type="Script" path="res://modes/course/empire/poursuite.gd" id="5"]

[ext_resource type="Script" path="res://modes/course/empire/puits.gd" id="6"]
[ext_resource type="PackedScene" path="res://modes/course/plaque_turbo.tscn" id="7"]

[ext_resource type="Script" path="res://modes/course/empire/sauts.gd" id="8"]

[ext_resource type="Script" path="res://modes/course/empire/animation.gd" id="9"]

[sub_resource type="BoxShape3D" id="Seuil"]
size = Vector3(24, 8, 3)

[sub_resource type="BoxShape3D" id="Bord"]
size = Vector3(1, 5, 24)

[sub_resource type="ProceduralSkyMaterial" id="Ciel"]
sky_top_color = Color(0.065, 0.29, 0.61, 1)
sky_horizon_color = Color(0.78, 0.90, 0.99, 1)
ground_bottom_color = Color(0.46, 0.66, 0.83, 1)
ground_horizon_color = Color(0.78, 0.90, 0.99, 1)
sun_angle_max = 0.0

[sub_resource type="Sky" id="Reflets"]
sky_material = SubResource("Ciel")

[sub_resource type="Environment" id="Hiver"]
background_mode = 2
sky = SubResource("Reflets")
ambient_light_source = 2
ambient_light_color = Color(0.84, 0.91, 1, 1)
ambient_light_sky_contribution = 0.0
ambient_light_energy = 0.76
reflected_light_source = 2
fog_enabled = true
fog_density = 0.00072
fog_light_color = Color(0.69, 0.84, 0.98, 1)
fog_light_energy = 1.0

[node name="EmpireBalzamik" instance=ExtResource("1")]
curve = ExtResource("2")
largeur = 20.0
rangees = PackedFloat32Array(0.06, 0.29, 0.45, 0.595, 0.69, 0.87)
tours = 2
ancrages_portes = PackedVector3Array({",".join(portes)})
metadata/nom = "Empire Balzamik"

[node name="Poursuite" type="Node" parent="."]
script = ExtResource("5")

[node name="Sauts" type="Node" parent="."]
script = ExtResource("8")

[node name="Puits" type="Area3D" parent="."]
position = Vector3(5, 111, -189)
collision_layer = 0
collision_mask = 2
script = ExtResource("6")

[node name="Volume" type="CollisionShape3D" parent="Puits"]
shape = SubResource("Seuil")

[node name="Massif" parent="." instance=ExtResource("3")]

[node name="Garnison" type="Node3D" parent="."]
script = ExtResource("9")

[node name="Hiver" type="WorldEnvironment" parent="."]
environment = SubResource("Hiver")

[node name="Soleil" type="DirectionalLight3D" parent="."]
rotation = Vector3(-0.88, -0.5, 0)
light_energy = 0.83
light_color = Color(1, 0.94, 0.87, 1)
"""


# Même plaque de turbo sur les deux montées. Son repère suit le virage
# et la pente locale pour conserver les flèches dans le sens de la course.
def turbo(nom, i, decalage, nombre):
    avant = (points[i + 1] - points[i - 1]).normalized()
    droite = Vector((-avant.z, 0, avant.x)).normalized()
    haut = droite.cross(avant)
    # Godot écrit la matrice ligne par ligne dans le fichier .tscn.
    axes = ",".join(vec(ligne) for ligne in zip(droite, haut, -avant))
    groupe = ""
    for j in range(nombre):
        x = decalage + 4 * (j - (nombre - 1) / 2)
        groupe += f"""
[node name="Turbo{nom}_{j}" parent="." instance=ExtResource("7")]
transform = Transform3D({axes},{vec(tranche(i, x, 0.07))})
"""
    return groupe


# Une série décalée laisse au moins une voie libre pour esquiver les rochers.
for d, x in [
    (32, 0),
    (100, -3),
    (172, 3),
    (244, -3),
    (316, 3),
    (388, -3),
    (460, 3),
    (532, 0),
]:
    i = min(range(reperes["Pont"]), key=lambda i: abs(distances[i] - d))
    scene += turbo(f"Corniche{d}", i, x, 3)
for z in (-192, -222, -252):
    i = min(range(reperes["Montée"], reperes["4"]), key=lambda i: abs(points[i].z - z))
    scene += turbo(-z, i, 0, 5)
for i, (a, s, portee) in enumerate(tremplins):
    scene += f"""
[node name="Tremplin{i}" type="Area3D" parent="."]
position = Vector3({vec(a + Vector((0, 1.5, 0)))})
collision_layer = 0
collision_mask = 2
script = ExtResource("4")
sens = {s}.0
portee = {portee}.0

[node name="Volume" type="CollisionShape3D" parent="Tremplin{i}"]
shape = SubResource("Bord")
"""
(dest / "empire.tscn").write_text(scene)
