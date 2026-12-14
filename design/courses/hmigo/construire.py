"""Dans une copie de Hmigo.blend, définir PROJET (dossier goo-goo-kart) puis exécuter.
Les numéros désignent les groupes contigus de pièces de l'illustration validée.
Le décor et les volumes physiques utilisent les mêmes cotes en mètres, Z en haut.
"""

import bpy
from math import sin, cos, pi, atan2, hypot, radians
from mathutils import Matrix
from pathlib import Path

dest = Path(PROJET) / "modes/course/hmigo"
scene = bpy.data.scenes.new("Maison de Hmigo")
modeles = {}
blanc = "fff6db"
or_ = "ffbe45"
bleu = "193454"
noir = "17142d"
rouge = "e83d50"


def couleur(hex_):
    return tuple(
        (v / 255 / 12.92 if v < 11 else ((v / 255 + 0.055) / 1.055) ** 2.4)
        for v in bytes.fromhex(hex_)
    ) + (1,)


# Un seul matériau à couleurs de sommets. Les exemplaires partagent le maillage.
mat = bpy.data.materials.new("Gouache")
mat.use_nodes = True
nodes = mat.node_tree.nodes
attr = nodes.new("ShaderNodeVertexColor")
attr.layer_name = "Pigment"
bsdf = nodes.get("Principled BSDF")
mat.node_tree.links.new(attr.outputs[0], bsdf.inputs[0])
bsdf.inputs["Roughness"].default_value = 0.84


def debut():
    global verts, faces, pigments, lisses
    verts, faces, pigments, lisses = [], [], [], []


def ajouter(points, polys, c, smooth=False):
    base = len(verts)
    verts.extend(points)
    pigments.extend([couleur(c) if isinstance(c, str) else c] * len(points))
    for f in polys:
        faces.append(tuple(base + i for i in f))
        lisses.append(smooth)


def finir(nom):
    m = bpy.data.meshes.new(nom)
    m.from_pydata(verts, [], faces)
    m.polygons.foreach_set("use_smooth", lisses)
    m.materials.append(mat)
    layer = m.color_attributes.new(name="Pigment", type="BYTE_COLOR", domain="POINT")
    layer.data.foreach_set("color", [v for c in pigments for v in c])
    m.color_attributes.active_color = layer
    m.update()
    modeles[nom] = m
    debut()


def poser(nom, x, y, z, angle=0, s=1):
    obj = bpy.data.objects.new(nom, modeles[nom])
    scene.collection.objects.link(obj)
    obj.location = (x, y, z)
    obj.rotation_euler.z = radians(angle)
    obj.scale = (s, s, s) if isinstance(s, (float, int)) else s


def source(nom, i, j, x, y):
    debut()
    for o in objets[i:j]:
        if o.type not in ("MESH", "CURVE", "FONT"):
            continue
        if o.type == "MESH" and len(o.data.polygons) >= 72:
            simplifier = o.modifiers.new("Jeu", "DECIMATE")
            simplifier.ratio = 0.22 if len(o.data.polygons) > 300 else 0.16
        elif o.type in ("CURVE", "FONT"):
            o.data.bevel_resolution = 0
            o.data.resolution_u = 2
        else:
            for mod in o.modifiers:
                if mod.type == "BEVEL":
                    mod.show_viewport = False
        eval_obj = o.evaluated_get(bpy.context.evaluated_depsgraph_get())
        m = eval_obj.to_mesh()
        transform = Matrix.Translation((-x, -y, 0)) @ eval_obj.matrix_world
        if transform.to_3x3().determinant() < 0:
            m.flip_normals()
        ajouter(
            [transform @ v.co for v in m.vertices],
            [p.vertices[:] for p in m.polygons],
            tuple(o.active_material.diffuse_color),
            o.type == "MESH" and len(o.data.polygons) >= 72,
        )
        eval_obj.to_mesh_clear()
    finir(nom)


def collection(nom, numero):
    global objets
    bpy.context.window.scene = bpy.data.scenes[numero]
    objets = list(bpy.data.collections[nom].objects)


collection("Facade_Hmigo", 0)
source("Hmigo", 8, 33, 0, 0)
source("Hublot", 33, 47, -30, 0)
source("Baie", 75, 80, -18, 0)
source("Porte", 95, 97, 0, 0)
source("Enseigne", 99, 101, 32, 0)
collection("Exterieur", 0)
source("Sapin", 73, 76, -59.32, 23.22)
source("Nuage", 37, 40, 21.35, 85)
collection("Etage_Toilettes", 2)
source("Trône", 1016, 1060, -15, 15)
source("Canard", 1324, 1334, 31, 8)
source("Tourbillon", 1394, 1410, -1, 21)
source("Fenêtre", 990, 995, -35, 40)
source("WC", 1000, 1003, -9, 40)
source("Bouée", 770, 775, -40, 4)
collection("RDC_SalleAManger", 3)
source("Rideaux", 790, 804, -36, 40)
source("Banquet", 849, 852, 0, 40)
source("Lustre", 908, 934, -24, 24)
source("Table ronde", 1016, 1121, -21, 20)
source("Chaise", 1022, 1032, -21, 24.18)
source("Tablée", 1226, 1391, 0, 14)
collection("Cave", 4)
source("Cellule", 1047, 1065, -30, 40)
source("Flambeau", 1161, 1167, -24, 17)
source("Chaîne", 1217, 1229, -24, 36)
source("Croix", 1265, 1279, -17, 21)
source("Squelette", 1307, 1346, -3, 13.7)
source("Prisonnier", 1497, 1530, -22, 22)
source("Guillotine", 1633, 1656, 2, 19)
source("Éclaboussure", 1656, 1668, 2, 13)
bpy.context.window.scene = scene


def boite(x, y, z, w, d, h, c):
    ajouter(
        [
            (x + i * w / 2, y + j * d / 2, z + k * h / 2)
            for k in (-1, 1)
            for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))
        ],
        [
            (3, 2, 1, 0),
            (4, 5, 6, 7),
            (0, 1, 5, 4),
            (1, 2, 6, 5),
            (2, 3, 7, 6),
            (3, 0, 4, 7),
        ],
        c,
    )


def dalle(x1, x2, y1, y2, z, c):
    boite((x1 + x2) / 2, (y1 + y2) / 2, z - 0.32, x2 - x1, y2 - y1, 0.48, c)


def lot(nom):
    finir(nom)
    poser(nom, 0, 0, 0)


def vec(*a):
    return "Vector3(" + ", ".join(f"{v:.5f}" for v in a) + ")"


def position(x, y, z):
    return "position = " + vec(x, z, -y) + "\n"


formes = {}
phys = []
zones = []


def solide(x, y, z, w, d, h, angle=0, pente=0, plancher=False):
    taille = vec(w, h, d)
    ident = formes.setdefault(taille, "b" + str(len(formes)))
    parent = "Planchers" if plancher else "Collisions"
    phys.append(
        f'[node name="Volume{len(phys)}" type="CollisionShape3D" parent="{parent}"]\n'
        + position(x, y, z)
        + "rotation = "
        + vec(pente, angle, 0)
        + f'\nshape = SubResource("{ident}")\n'
    )


def lumiere(x, y, z, c, energie, rayon):
    zones.append(
        f'[node name="Lampe{len(zones)}" type="OmniLight3D" parent="."]\n'
        + position(x, y, z)
        + f"light_color = Color{tuple(v / 255 for v in bytes.fromhex(c)) + (1,)}\nlight_energy = {energie}\nomni_range = {rayon}\nomni_attenuation = 0.6\n"
    )


def zone(nom, x, y, z, cap=0):
    zones.append(
        f'[node name="{nom}{len(zones)}" parent="." instance=ExtResource("{nom}")]\n'
        + position(x, y, z)
        + (f"rotation_degrees = Vector3(0, {cap}, 0)\n" if cap else "")
    )


# Chaussée. Les arcs sont échantillonnés tous les 5 degrés.
trace = []


def point(x, y, z, angle):
    trace.append((x, y, z, radians(angle)))


def arc(x, y, z, r):
    for a in range(5, 91, 5):
        t = trace[-1][3] + radians(5)
        trace.append((x + r * sin(t), y - r * cos(t), z, t))


point(0, -78, 0, 0)
point(32, -78, 0, 0)
arc(32, -53, 0, 25)
point(57, 0, 12, 90)
point(57, 89, 12, 90)
arc(32, 89, 12, 25)
point(-32, 114, 12, 180)
arc(-32, 89, 12, 25)
point(-57, 38, 0, 270)
arc(-35, 38, 0, 22)
point(35, 16, 0, 0)
arc(35, 38, 0, 22)
point(57, 89, -12, 90)
arc(32, 89, -12, 25)
point(-32, 114, -12, 180)
arc(-32, 89, -12, 25)
point(-57, 0, -12, 270)
point(-57, -53, 0, 270)
arc(-32, -53, 0, 25)
# Les angles de raccord sont déroulés localement dans la boucle.


def offset(p, l, h):
    x, y, z, t = p
    return (x - sin(t) * l, y + cos(t) * l, z + h)


def ruban(a, b, l, r, h, c):
    ajouter(
        [offset(a, l, h), offset(b, l, h), offset(b, r, h), offset(a, r, h)],
        [(0, 1, 2, 3)],
        c,
    )


def interpolation(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


for i, a in enumerate(trace):
    b = trace[(i + 1) % len(trace)]
    if b[3] < a[3] - pi:
        b = (*b[:3], b[3] + 2 * pi)
    x, y, z, t = interpolation(a, b, 0.5)
    long = hypot(a[0] - b[0], a[1] - b[1])
    pente = atan2(b[2] - a[2], long)
    esc = pente < 0
    if y < 0:
        sol, bord = "465779", rouge
    elif esc:
        sol, bord = "584765", or_
    elif z == 12:
        sol, bord = "207bb1", "31e6ed"
    elif z == 0:
        sol, bord = "a02146", or_
    else:
        sol, bord = "312343", "ee745a"
    ruban(a, b, -12, 12, 0, sol)
    for l in (-11.6, -11.05, 10.94, 11.49):
        ruban(a, b, l, l + 0.11, 0.012, blanc)
    if pente:
        # Prolonger seulement le pied de la rampe sous la dalle basse.
        # Au sommet, un dépassement formerait une marche en sens inverse.
        sens = 1 if pente > 0 else -1
        solide(
            x,
            y + (0.3 * sin(pente) - sens * 0.05 * cos(pente)) * sin(t),
            z - 0.3 * cos(pente) - 0.05 * abs(sin(pente)),
            24,
            hypot(long, b[2] - a[2]) + 0.10,
            0.6,
            t - pi / 2,
            pente,
            plancher=True,
        )
    n = max(1, round(long / (1.7 if esc else 3)))
    for j in range(n):
        p, q = interpolation(a, b, j / n), interpolation(a, b, (j + 1) / n)
        if esc:
            ruban(p, interpolation(p, q, 0.07), -12, 12, 0.013, "c09c93")
        for s in (-1, 1):
            u, v = offset(p, 12 * s, 0), offset(q, 12 * s, 0)
            h = 1.15 if y < 0 or esc else 0.48
            ajouter(
                [u, v, offset(q, 12 * s, h), offset(p, 12 * s, h)],
                [(0, 1, 2, 3) if s == 1 else (3, 2, 1, 0)],
                bord if (i + j) % 2 else blanc,
            )
            ruban(p, q, min(12 * s, 12.58 * s), max(12 * s, 12.58 * s), h, bord)
            if esc:
                boite(
                    u[0] + s * (-sin(t)) * 1.36,
                    (u[1] + v[1]) / 2,
                    u[2] - 0.26,
                    1.52,
                    abs(v[1] - u[1]),
                    0.5,
                    bord,
                )
    for s in (-1, 1):
        u, v = offset(a, 12.3 * s, 0), offset(b, 12.3 * s, 0)
        solide(
            (u[0] + v[0]) / 2,
            (u[1] + v[1]) / 2,
            z + 2,
            0.6,
            hypot(u[0] - v[0], u[1] - v[1]) + 0.20,
            6 + abs(a[2] - b[2]),
            t - pi / 2,
        )
    if long > 20:
        for j in range(8 if i != 0 else 24, int(long) - 3, 16):
            if y > 0 and not pente:
                continue
            for k in (0, 2):
                for s in (-1, 1):
                    pts = []
                    for d, l in [(0, 0), (-2, 3), (-0.95, 3), (1.05, 0)]:
                        pts.append(
                            offset(
                                interpolation(a, b, (j + k + d) / long), s * l, 0.023
                            )
                        )
                    ajouter(
                        pts,
                        [(3, 2, 1, 0) if s == 1 else (0, 1, 2, 3)],
                        or_ if pente else blanc,
                    )
lot("Circuit")

# Planchers et trémies
solide(0, -72.5, -0.35, 146, 39, 0.7, plancher=True)
for z in (12, 0, -12):
    palette = {
        12: ("7ed7d3", "daf6ef"),
        0: ("a65c31", "ce8954"),
        -12: ("534062", "433250"),
    }[z]
    for x1, x2, y1, y2 in [
        (-76, 76, 0, 38),
        (-44, 44, 38, 89),
        (-76, 76, 89, 134),
        *([(44, 76, 38, 89)] if z == 12 else [(-76, -44, 38, 89)] if z == -12 else []),
    ]:
        solide((x1 + x2) / 2, (y1 + y2) / 2, z - 0.38, x2 - x1 + 0.1, y2 - y1, 0.76, plancher=True)
        dalle(x1, x2, y1, y2, z, palette[0])
        for x in range(x1, x2, 4):
            for y in range(y1, y2, 4):
                if (x // 4 + y // 4) % 2:
                    d = min(4, y2 - y)
                    ajouter(
                        [
                            (x, y, z - 0.07),
                            (x + 4, y, z - 0.07),
                            (x + 4, y + d, z - 0.07),
                            (x, y + d, z - 0.07),
                        ],
                        [(0, 1, 2, 3)],
                        palette[1],
                    )
    mur = {12: "97e1e6", 0: "80332c", -12: "402950"}[z]
    haut = 18 if z == 12 else 12
    boite(0, 134, z + haut / 2, 152, 0.5, haut, mur)
    for s in (-1, 1):
        boite(s * 76, 67, z + haut / 2, 0.5, 134, haut, mur)
        for h in (1, 9, 10):
            boite(s * 75.65, 67, z + h, 0.28, 134, 0.28, palette[1])
    for h in (1, 9, 10):
        boite(0, 133.65, z + h, 152, 0.28, 0.28, palette[1])
    lot({12: "Faïence", 0: "Parquet", -12: "Donjon"}[z])

# Deux cages d'escalier avec limons, rampes et appliques.
for x, h, s in [(-57, 0, -1), (57, -12, 1)]:
    for side in (-1, 1):
        boite(x + side * 14.5, 63.5, h + 11.5, 0.65, 51, 23, "553b5c")
        for j in range(10):
            y = 40.5 + j * 5.1
            base = h + 12 * ((y - 38) / 51 if s < 0 else (89 - y) / 51)
            boite(x + side * 14, y, base + 3, 0.6, 0.54, 6, or_)
            boite(x + side * 13.9, y, base + 6, 0.9, 0.9, 0.95, blanc)
    for j in range(5):
        y = 43 + 10 * j
        boite(x, y, h + 21, 28, 0.48, 0.6, or_)
    lumiere(x, 63, h + 12, "ffb869", 1.8, 28)
lot("Escaliers")
# Jardin et façade. L'ouverture de gauche est sous le niveau du gazon.
dalle(-260, 260, -250, -53, 0, "73b84a")
dalle(-260, -70, -53, 0, 0, "73b84a")
dalle(-44, 260, -53, 0, 0, "73b84a")
boite(0, 67, 30, 156, 136, 1.3, "52984f")
boite(0, 67, 29.3, 152, 134, 0.08, "a9d8e6")
# Faux plafonds assortis aux pièces du dessous
boite(0, 19, 11.38, 152, 38, 0.06, "713640")
boite(0, 111.5, -0.62, 152, 45, 0.06, "34223f")
boite(-57, 63.5, -0.62, 30, 51, 0.06, "34223f")
boite(0, 19, -0.62, 152, 38, 0.06, "34223f")
# Chants décoratifs aux débouchés et plafonds des rampes.
for x, h in [(-57, 0), (57, -12)]:
    for j in range(17):
        y = 39.5 + 3 * j
        base = h + 12 * ((y - 38) / 51 if x < 0 else (89 - y) / 51)
        boite(x, y, base + 10.5, 28, 3, 0.72, "443652")
        if j % 3 == 0:
            boite(x, y, base + 10.08, 19, 0.4, 0.14, "ffdf89")
for x in range(-65, 75, 13):
    boite(x, 19, 11.14, 0.42, 38, 0.4, or_)
    boite(x, 111.5, -0.9, 0.7, 45, 0.48, "53335b")
for y in range(10, 130, 12):
    boite(0, y, 29.15, 152, 0.64, 0.2, "619abb")
for x, w in [(-16, 120), (73, 6)]:
    boite(x, 0.1, 15, w, 0.6, 30, "5fae50")
    for h in (1, 10, 11, 26, 28):
        boite(x, -0.45, h, w, 0.7, 0.5, or_ if h == 11 else "285749")
boite(57, 0.1, 5.68, 26, 0.6, 11.36, "5fae50")
boite(57, 0.1, 27.5, 26, 0.6, 5, "5fae50")
for x in (44, 70):
    boite(x, -0.6, 18.5, 1.3, 1.5, 14, bleu)
    boite(x, -1.4, 18.5, 0.4, 0.25, 13, blanc)
poser("Enseigne", 57, 0, -12, 0, 2)
poser("Hmigo", 0, 0, 0, 0, 0.73)
poser("Porte", 0, -0.55, 0, 0, 0.78)
for x in (-62, -39, -23, 22, 36):
    poser("Hublot", x, -0.55, 0, 0, 1.32)
    poser("Baie", x, -0.55, 0, 0, 1.25)
for s in (-1, 1):
    for j in range(18):
        poser(
            "Sapin", s * (83 + 6 * sin(j * 12)), 6 - 7 * j, 0, 0, 1.3 + 0.5 * cos(j * 4)
        )
    for j in range(6):
        poser("Sapin", s * (23 + j * 3.6), -31 - 4 * cos(j), 0, 0, 0.65 + 0.21 * sin(j))
    for j in range(7):
        poser("Nuage", s * (15 + j * 17), -110 + 24 * j, -8 + sin(j) * 9)
for j in range(17):
    poser("Sapin", -80 + j * 10, -108 + sin(j) * 5, 0, 0, 1.5 + 0.6 * sin(j))
for j in range(24):
    for k in (-2, -1, 0, 1):
        boite(k + 0.5, -89.5 + j, 0.009, 1, 1, 0.012, noir if (j + k) % 2 else blanc)
for y in (-91, -65):
    boite(0, y, 5, 1, 1, 10, bleu)
    for h in (1, 2, 7, 8):
        boite(0, y, h, 1.1, 1.1, 0.42, rouge)
boite(0, -78, 10, 1, 27, 1.8, bleu)
for j in range(26):
    for k in (0, 1):
        boite(
            -0.51,
            -90.5 + j,
            9.55 + k * 0.9,
            0.05,
            1,
            0.9,
            blanc if (j + k) % 2 else noir,
        )
for x in (45, 69):
    ajouter([(x, -53, -0.1), (x, 0, -0.1), (x, 0, 12)], [(0, 1, 2)], bleu)
lot("Parvis")

# Garage
for x, w in [(-73, 6), (16, 120)]:
    boite(x, 0, -6, w, 0.6, 12, "3a3651")
for x in (-70, -44):
    boite(x, -26.5, -6, 1, 53, 12, "374762")
    for j in range(9):
        y = -3 - j * 5.7
        h = -12 - y * 12 / 53
        boite(x, -3 - j * 5.7, h + 2, 1.25, 1.4, 5, or_)
        boite(x, y, h + 2, 1.38, 1.46, 2, noir)
for j in range(5):
    y = -2 - j * 6
    h = -12 - y * 12 / 53 + 9
    boite(-57, y, h, 26, 1, 0.8, bleu)
    boite(-57, y, h - 0.45, 17, 0.6, 0.18, blanc)
boite(-57, -10, -0.3, 26, 20, 0.45, "475875")
lumiere(-57, -16, -4, "61ccff", 2, 19)
lot("Garage")


# Ombres de contact peintes, sans carte d'ombres dynamique sur le web.
def ombre(x, y, z, r, c):
    pts = [
        (x + r * cos(a * pi / 10), y + r * sin(a * pi / 10), z + 0.009)
        for a in range(20)
    ]
    ajouter(pts, [tuple(range(20))], c)


# Les obstacles restent décalés par rapport à la trajectoire des pilotes.
for x in range(-65, 66, 13):
    poser("WC" if abs(x) == 39 else "Fenêtre", x, 133.5, 12, 0, 1.24)
for y in range(12, 120, 14):
    poser("Bouée", 75.4, y, 12, 180)
    poser("Trône", 38, y, 12, 90, 0.63)
for x in (-40, -21, 18, 37):
    poser("Trône", x, 95, 12, 135, 0.68)
poser("Trône", 0, 104.5, 12, 115, 0.95)
solide(0, 104.5, 17, 10, 10, 10)
for x, y, a in [
    (50, 21, 0),
    (64, 44, 60),
    (50, 67, 15),
    (64, 88, 45),
    (26, 121, 70),
    (-27, 107, 140),
    (-62, 102, 190),
]:
    poser("Canard", x, y, 12, a, 1.32)
    ombre(x, y, 12, 2.52, "135992")
    solide(x, y, 13.7, 4.2, 4.2, 3.4)
for x, y in [(62, 29), (52, 47), (63, 70), (44, 109), (-19, 120)]:
    poser("Tourbillon", x, y, 11.91, 0, 1.38)
    zone("Siphon", x, y, 12.6)
for x, y in [(57, 24), (57, 76), (33, 114), (-30, 114)]:
    lumiere(x, y, 23, "a3ecff", 1.45, 34)
    for j in (-1, 1):
        boite(x + j * 5, y, 28.85, 1, 14, 0.32, blanc)
lot("Néons")

for x in range(-63, 64, 9):
    if abs(x) < 42:
        poser("Banquet" if x == 0 else "Rideaux", x, 39, 0)
    poser("Rideaux", x, 0.9, 0, 180)
boite(0, 39.2, 5.6, 86, 0.5, 11.2, "632638")
for x in (-57, -36, -13, 13, 36, 57):
    poser("Lustre", x, 18, 0)
    lumiere(x, 18, 7, "ffac60", 1.7, 19)
for x, y in [(-29, 26), (0, 7), (29, 26)]:
    poser("Table ronde", x, y, 0)
    ombre(x, y, 0, 5, "651731")
    solide(x, y, 1.65, 9.7, 9.7, 3.3)
for x, y in [(-12, 33), (12, 33), (-68, 10), (68, 10)]:
    poser("Tablée", x, y, 0, 90, 0.89)
    solide(x, y, 1.65, 11, 8, 3.3)
for x, y, a in [(-15, 8, 27), (15, 8, -33), (-16, 26, 142), (16, 26, 202)]:
    poser("Chaise", x, y, 0, a)
    ombre(x, y, 0, 1.41, "651731")
    solide(x, y, 1.7, 2, 2, 3.4, radians(a))

for x in range(-66, 67, 12):
    poser("Cellule", x, 133.4, -12)
    poser("Chaîne", x + 5, 131, -14)
for y in range(12, 119, 12):
    poser("Cellule", -75.5, y, -12, 90)
    poser("Chaîne", -72, y, -14)
poser("Guillotine", 0, 104.5, -12, 115)
solide(0, 104.5, -7, 9, 9, 10)
for x, y, a in [
    (-37, 18, 270),
    (-37, 54, 270),
    (-37, 92, 225),
    (22, 97, 135),
    (-21, 97, 225),
    (71, 98, 45),
]:
    poser("Prisonnier", x, y, -12, a)
    poser("Croix", x, y - 9, -12, a, 0.9)
for x, y in [(37, 110), (16, 106), (-14, 106), (-42, 104), (-50, 65), (-62, 25)]:
    poser("Éclaboussure", x, y, -12.07)
for x, y, a in [
    (10, 99, 135),
    (-10, 99, 145),
    (-39, 38, 260),
    (-43, 80, 265),
    (32, 98, 165),
    (-30, 98, 190),
]:
    poser("Squelette", x, y, -12, a, 1.33)
for x, y in [
    (71, 99),
    (42, 99),
    (21, 128),
    (8, 100),
    (-8, 100),
    (-29, 128),
    (-43, 98),
    (-71, 74),
    (-42, 54),
    (-71, 32),
    (-42, 14),
]:
    poser("Flambeau", x, y, -12)
    lumiere(x, y, -7, "ff5029", 3.7, 17)
for x, y in [(51, 113), (0, 115), (-47, 112), (-57, 60), (-57, 13)]:
    lumiere(x, y, -4, "aa61ff", 2.45, 29)

ombre(0, 104.5, -12, 5.6, "160f29")
ombre(0, 104.5, 12, 5.55, "145387")
lot("Ombres")
zone("Chute", 0, 20, -19)
zone("Turbo", 17, -78, 0, cap=-90)
zone("Turbo", -57, 42, -12, cap=180)

# Ligne suivie par l'IA et portes de Course. Légers déports dans le slalom.
axe = []
for i, (x, y, z, t) in enumerate(trace):
    axe.append((x, z, -y))
    if round(x, 3) == 32 and round(y, 3) == 114:
        axe.extend([(16, z, -116), (0, z, -117), (-16, z, -116)])
    if round(x, 3) == -35 and round(y, 3) == 16:
        axe.extend(
            [
                (-26, 0, -13.7),
                (-14, 0, -16),
                (0, 0, -19.5),
                (14, 0, -16),
                (26, 0, -13.7),
            ]
        )


def liste(a):
    return ", ".join(f"{v:.5f}" for v in a)


points = []
for p in axe:
    # Tronçons rectilignes et raccords de pente exacts.
    points.extend([0] * 6)
    points.extend(p)
env = """[sub_resource type="ProceduralSkyMaterial" id="SkyMaterial_maison"]
sky_top_color = Color(0.11, 0.42, 0.76, 1)
sky_horizon_color = Color(0.64, 0.83, 0.98, 1)
ground_bottom_color = Color(0.16, 0.24, 0.23, 1)
ground_horizon_color = Color(0.64, 0.83, 0.98, 1)
sky_curve = 0.28
sun_angle_max = 16.0

[sub_resource type="Sky" id="Sky_maison"]
sky_material = SubResource("SkyMaterial_maison")

[sub_resource type="Environment" id="Environment_maison"]
background_mode = 2
sky = SubResource("Sky_maison")
ambient_light_source = 2
ambient_light_sky_contribution = 0.0
ambient_light_color = Color(0.73, 0.84, 0.95, 1)
ambient_light_energy = 0.75
reflected_light_source = 2"""
texte = f"""[gd_scene format=3]

[ext_resource type="Script" path="res://modes/course/piste.gd" id="1"]
[ext_resource type="PackedScene" path="res://modes/course/hmigo/maison.glb" id="2"]
[ext_resource type="PackedScene" path="res://modes/course/hmigo/siphon.tscn" id="Siphon"]
[ext_resource type="PackedScene" path="res://modes/course/zone_chute.tscn" id="Chute"]
[ext_resource type="PackedScene" path="res://modes/course/plaque_turbo.tscn" id="Turbo"]

{env}
[sub_resource type="Curve3D" id="Trace"]
bake_interval = 0.35
closed = true
_data = {{
"points": PackedVector3Array({liste(points)}),
"tilts": PackedFloat32Array({liste([0] * len(axe))})
}}
point_count = {len(axe)}

"""
for taille, ident in formes.items():
    texte += f'[sub_resource type="BoxShape3D" id="{ident}"]\nsize = {taille}\n\n'
texte += """[node name="MaisonDeHmigo" type="Path3D"]
curve = SubResource("Trace")
script = ExtResource("1")
largeur = 20.0
espacement = 25.0
rangees = PackedFloat32Array(0.06, 0.20, 0.36, 0.50, 0.68, 0.85)
metadata/nom = "Maison de Hmigo"

[node name="Environnement" type="WorldEnvironment" parent="."]
environment = SubResource("Environment_maison")

[node name="Soleil" type="DirectionalLight3D" parent="."]
rotation = Vector3(-0.88, -0.5, 0)
light_energy = 0.78

[node name="Maison" parent="." instance=ExtResource("2")]

[node name="Collisions" type="StaticBody3D" parent="."]

[node name="Planchers" type="StaticBody3D" parent="."]

"""
texte += "\n".join(phys + zones)
texte = texte.replace(
    "position = Vector3(0.00000, -19.00000, -20.00000)",
    "position = Vector3(0, -19, -20)\nscale = Vector3(60, 2, 70)",
)
(dest / "hmigo.tscn").write_text(texte)
bpy.ops.export_scene.gltf(
    filepath=str(dest / "maison.glb"),
    export_format="GLB",
    use_active_scene=True,
    export_cameras=False,
    export_lights=False,
    export_vertex_color="ACTIVE",
    export_yup=True,
)
result = {
    "instances": len(scene.objects),
    "triangles": sum(
        sum(len(p.vertices) - 2 for p in o.data.polygons) for o in scene.objects
    ),
}
