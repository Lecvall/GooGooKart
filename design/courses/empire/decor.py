"""Habillage d'Empire Balzamik. Coordonnées et couleurs identiques au générateur du tracé."""

from bisect import bisect_left
from contextlib import contextmanager
from itertools import pairwise
from math import cos, pi, sin, tau
from random import Random

from mathutils import Matrix, Vector


def habiller(points, distances, reperes, tranche, boite, face, finir, V):
    rng = Random(1789)
    rouge, bordeaux, or_, creme = "ed233e", "9d1230", "ffc345", "fff2ce"
    nuit, encre, acier, argent, glace = "22334b", "111d33", "52677f", "a2bbcc", "88ecff"
    neige = "f4fcff"
    vert, lime, ombre = "65ba42", "ace651", "257245"
    haut = Vector((0, 1, 0))

    def v(x, y, z):
        return Vector((x, y, z))

    def local(i):
        x, z, y = V[i]
        return v(x, y, -z)

    @contextmanager
    def pose(p, face_avant=(0, 0, 1), taille=1, roulis=0):
        # Axes locaux, face avant vers +Z. Un lot entier partage le même matériau.
        debut = len(V)
        z = Vector(face_avant).normalized()
        x = haut.cross(z).normalized()
        rot = Matrix((x, z.cross(x), z)).transposed() @ Matrix.Rotation(roulis, 3, "Z")
        yield
        for i in range(debut, len(V)):
            a, b, c = Vector(p) + rot @ (local(i) * taille)
            V[i] = (a, -c, b)

    def pivot(nom, p):
        objet = finir(nom)
        x, y, z = p
        origine = v(x, -z, y)
        objet.data.transform(Matrix.Translation(-origine))
        objet.location = origine

    def pan(a, b, c, d, teinte):
        face([Vector(i) for i in (a, b, c, d)], teinte)

    def tube(a, b, r, c, n=8, r2=None, ferme=True):
        a, b = Vector(a), Vector(b)
        axe = (b - a).normalized()
        u = axe.cross(haut if abs(axe.y) < 0.98 else v(1, 0, 0)).normalized()
        w = axe.cross(u)
        cercle = [u * cos(tau * i / n) + w * sin(tau * i / n) for i in range(n)]
        bas = [a + t * r for t in cercle]
        sommet = [b + t * (r if r2 is None else r2) for t in cercle]
        for j in range(n):
            if r2 == 0:
                face([bas[j - 1], bas[j], b], c)
            else:
                face([bas[j - 1], bas[j], sommet[j], sommet[j - 1]], c)
        if ferme:
            face(bas[::-1], c)
            if r2 != 0:
                face(sommet, c)

    def rond(p, r, c, n=9, m=5):
        x, y, z = p
        rx, ry, rz = r if isinstance(r, tuple) else (r, r, r)
        lignes = []
        for j in range(1, m):
            a = pi * j / m
            lignes.append(
                [
                    v(
                        x + rx * sin(a) * cos(tau * i / n),
                        y + ry * cos(a),
                        z + rz * sin(a) * sin(tau * i / n),
                    )
                    for i in range(n)
                ]
            )
        for i in range(n):
            face([v(x, y + ry, z), lignes[0][i], lignes[0][i - 1]], c)
            for a, b in pairwise(lignes):
                face([a[i - 1], a[i], b[i], b[i - 1]], c)
            face([lignes[-1][i - 1], lignes[-1][i], v(x, y - ry, z)], c)

    def etoile(p, r, c):
        a = Vector(p)
        b = [
            a + v(sin(i * pi / 5), cos(i * pi / 5), 0) * r * (0.46 if i % 2 else 1)
            for i in range(10)
        ]
        for i in range(10):
            face([b[i], b[i - 1], a + v(0, 0, r * 0.12)], c)

    def chevron(x, y, z, r, c, s=1):
        for k in (-1, 1):
            pan(
                (x, y, z),
                (x + s * r, y, z),
                (x, y + k * r, z),
                (x - s * r, y + k * r, z),
                c,
            )

    def direction(i):
        a = points[i - 1] - points[i + 1]
        a.y = 0
        return a.normalized()

    def station(d):
        return bisect_left(distances, d)

    def drapeau(h):
        # Fanion à double pointe, ourlet doré et étoile du pilote.
        tube((0, -2, 0), (0, h + 0.25, 0), 0.15, nuit, 6)
        rond((0, h + 0.3, 0), 0.29, or_, 6, 3)
        for j in range(6):

            def coin(k, t):
                return v(
                    k * (1 - 0.38 * t if k == 6 else 1),
                    h - 3.8 * t - 0.3 * sin(k * 0.82),
                    0.43 * sin(k * 1.35),
                )

            for t, u, c in [(0, 0.065, or_), (0.065, 0.92, rouge), (0.92, 1, bordeaux)]:
                if j < 5:
                    face([coin(j, t), coin(j + 1, t), coin(j + 1, u), coin(j, u)], c)
        for t in (0, 1):
            face([coin(4, t), v(6, h - 3.8 * t, 0), coin(4, 0.5)], rouge)
        for s in (-1, 1):
            etoile((2, h - 2.1, s * 0.49), 1.25, creme)

    def sapin(p, r):
        x, y, z = p
        tube((x, y - 2, z), (x, y + r * 0.5, z), r * 0.05, "58414a", 5)
        for i in range(3):
            a = v(x, y + r * (0.14 + i * 0.22), z)
            b = a + haut * r * (0.51 - 0.05 * i)
            rayon = r * (0.255 - 0.041 * i)
            tube(a, b, rayon, ["245168", "2e6d76", "458583"][i], 6, 0)
            tube(
                a + haut * r * 0.057,
                b + haut * r * 0.06,
                rayon * 0.93,
                neige,
                6,
                0,
                False,
            )

    def bloc(p, r, froid=True):
        # Blocs de granit à facettes, coiffés d'une plaque de neige.
        a = Vector(p)
        couronne = []
        for i in range(7):
            t = tau * i / 7
            couronne.append(
                v(cos(t) * r, 0, sin(t) * r * 0.82) * rng.uniform(0.8, 1.12)
            )
        for j in range(7):
            b, c = couronne[j - 1], couronne[j]
            teinte = rng.choice(["435675", "586887", "70889d", "8394ab"])
            face(
                [
                    a + b - haut * r * 0.6,
                    a + c - haut * r * 0.6,
                    a + c * 0.78 + haut * r * 0.48,
                    a + b * 0.78 + haut * r * 0.48,
                ],
                teinte,
            )
            face(
                [
                    a + b * 0.78 + haut * r * 0.48,
                    a + c * 0.78 + haut * r * 0.48,
                    a + c * 0.5 + haut * r * 0.87,
                    a + b * 0.5 + haut * r * 0.87,
                ],
                neige if froid else acier,
            )
            face(
                [
                    a + b * 0.5 + haut * r * 0.87,
                    a + c * 0.5 + haut * r * 0.87,
                    a + haut * r,
                ],
                neige if froid else "7991a7",
            )

    # Ligne de crêtes et banquise. Les vues techniques masquent cet arrière-plan.
    centre = v(-48, -34, -180)
    for i in range(38):
        a = tau * i / 38
        p = centre + v(cos(a), 0, sin(a)) * rng.uniform(610, 825)
        r = rng.uniform(130, 245)
        h = rng.uniform(125, 310)
        pic = p + v(rng.uniform(-50, 50), h, rng.uniform(-50, 50))
        bords = []
        for j in range(9):
            t = tau * j / 9
            bas = p + v(cos(t), 0, sin(t)) * r * rng.uniform(0.85, 1.2)
            bords.append(
                (bas, bas.lerp(pic, rng.uniform(0.44, 0.67)), bas.lerp(pic, 0.88))
            )
        for j, (b, n, q) in enumerate(bords):
            a, m, w = bords[j - 1]
            face([a, b, n, m], rng.choice(["81a5c9", "779ac4", "7291b6", "9bb7d5"]))
            face([m, n, q, w], rng.choice(["c1ddf3", "d1e8f7", "eff8ff"]))
            face([w, q, pic], neige)
    tube(centre - haut * 4, centre, 1100, "70b3d2", 40)
    for i in range(140):
        a = tau * i / 140
        p = centre + v(cos(a), 0, sin(a)) * rng.uniform(355, 595)
        tube(p - haut, p + haut * 2, rng.uniform(4, 26), "c2e9fa", 6)
    # Bancs de nuages étagés au-dessus de la ligne des crêtes.
    for i in range(19):
        a = tau * i / 19
        origine = v(-48, 285 + 80 * sin(i * 1.73), -180) + v(cos(a), 0, sin(a)) * 690
        for j in range(4):
            p = origine + v(-sin(a), 0, cos(a)) * j * 33
            rond(p, (54, 12 + 16 * sin(pi * j / 4), 45), "ebf9ff", 8, 4)
    finir("Horizon")

    # Strates, congères et bosquets. Préserver la vue sur le vide entre les deux ponts.
    for debut, fin in [(32, 586), (950, 1250)]:
        for d in range(debut, fin, 10):
            i = station(d)
            bloc(tranche(i, -18, rng.uniform(0.4, 4)), rng.uniform(2.7, 5.1))
            if d % 30 < 10:
                sapin(tranche(i, -16.2, 2), rng.uniform(7, 15))
            if d % 50 < 12:
                for j in range(3):
                    sapin(
                        tranche(i + j * 2, 18 + j * 1.7, -9 - j * 1.9),
                        rng.uniform(10, 21),
                    )
        for d in range(debut + 8, fin, 29):
            i = station(d)
            p = tranche(i, -22, 13)
            for j in range(4):
                q = p + direction(i) * j * 1.6
                tube(
                    q + haut * rng.uniform(0, 4),
                    q - haut * rng.uniform(2, 7),
                    0.8,
                    "c4f6ff",
                    5,
                    0,
                )
    for d in range(1350, 1660, 14):
        i = station(d)
        if 1425 < d < 1540:
            continue
        sapin(tranche(i, 15, -5), rng.uniform(7, 15))
    for i in range(55):
        a = tau * i / 55
        p = v(-55 + 394 * cos(a), -12, -157 + 332 * sin(a))
        for j in range(3):
            sapin(p + v(j * 6, -1, j * 4), rng.uniform(11, 26))
    finir("Forêts")
    with pose((10, 409, -246), taille=6):
        drapeau(10)
    finir("DrapeauSommet")
    with pose((-278, 308, -353), taille=3.0):
        drapeau(9)
    finir("Fanion")
    # Matérialiser le relief sur les faces dégagées.
    for d in [
        18,
        67,
        109,
        155,
        204,
        253,
        301,
        344,
        391,
        436,
        493,
        545,
        604,
        659,
        708,
        765,
        816,
        876,
        928,
        977,
        1034,
        1090,
        1162,
        1220,
        1282,
        1342,
        1401,
        1471,
        1542,
        1610,
        1661,
        2958,
        3010,
        3062,
        3120,
        3173,
        3233,
        3280,
    ]:
        i = station(d)
        s = 1 if d < 1315 or d > 2940 else -1
        with pose(tranche(i, s * 12.7, -0.3), direction(i), 1.05):
            drapeau(9)
            boite((0, 1, 0), (0.68, 3, 0.68), nuit)
            boite((0, 2.4, 0), (0.76, 0.42, 0.76), or_)
    finir("Pavoisement")

    # Panneaux fléchés sur l'extérieur des virages et balises de nuit.
    for d in [
        89,
        173,
        271,
        389,
        477,
        535,
        826,
        958,
        1010,
        1087,
        1145,
        1244,
        1310,
        1450,
        1481,
        1510,
        1667,
        2944,
        3000,
        3040,
        3083,
        3129,
        3184,
        3240,
        3280,
    ]:
        i = station(d)
        virage = (points[i + 8] + points[i - 8] - points[i] * 2).dot(
            tranche(i, 1) - points[i]
        )
        s = 1 if virage < 0 else -1
        with pose(
            tranche(i, s * 13.8, 3.8),
            direction(i) - s * (tranche(i, 1) - points[i]) * 0.89,
        ):
            for x in (-2, 2):
                boite((x, -2.8, 0), (0.3, 5, 0.3), acier)
            boite((0, 0, 0), (6.6, 3.3, 0.44), creme)
            boite((0, 0, 0.24), (6.3, 3, 0.1), bordeaux)
            for x in (-1.9, 0, 1.9):
                chevron(x, 0, 0.32, 1.18, creme, -s)
    finir("Lacets")

    def tortue(casque=True, bras=True, jambes=True, sport=False):
        # Carapace à écailles, plastron, bec et casque à visière.
        if jambes:
            for s in (-1, 1):
                tube((s * 0.44, 0.34, 0), (s * 0.39, 1.08, -0.05), 0.28, vert, 7)
                rond((s * 0.51, 0.32, 0.13), (0.44, 0.34, 0.57), "683733", 7, 4)
                boite((s * 0.51, 0.12, 0.13), (0.77, 0.21, 0.9), encre)
        rond((0, 1.53, -0.42), (1.05, 1.18, 0.72), ombre)
        rond((0, 1.54, -0.22), (1.08, 1.19, 0.48), creme)
        rond((0, 1.51, 0.1), (0.91, 1.06, 0.7), "ffce60")
        for h in (1.21, 1.61):
            tube((-0.58, h, 0.61), (0.58, h, 0.61), 0.051, "da8d3c", 6)
        if bras:
            for s in (-1, 1):
                tube((0.76 * s, 2, 0.19), (1.09 * s, 1.36, 0.63), 0.28, vert, 7)
                rond((s * 1.08, 1.32, 0.65), 0.34, lime, 7, 4)
        with (
            pose((0, 2.1, 0), (0, 0, 1))
            if not sport
            else pose((0, 2.1, 0.12), (0, 0.86, 0.51))
        ):
            rond((0, 0.67, 0.24), (0.89, 0.84, 0.82), vert)
            rond((0, 0.43, 0.84), (0.83, 0.46, 0.59), lime)
            for s in (-1, 1):
                rond((s * 0.36, 0.90, 0.9), (0.33, 0.46, 0.22), neige, 8, 4)
                rond((s * 0.32, 0.90, 1.09), (0.15, 0.26, 0.09), encre, 7, 4)
                rond((s * 0.32 - 0.04, 1.00, 1.17), 0.052, neige, 5, 3)
                rond((s * 0.21, 0.57, 1.39), 0.057, ombre, 5, 3)
            tube((-0.38, 0.27, 1.33), (0.38, 0.27, 1.33), 0.044, "433349", 5)
            couleur = or_ if casque else "49566a"
            rond((0, 1.38, 0.2), (1.04, 0.71, 1), couleur, 10, 5)
            tube((0, 1.17, 0.3), (0, 1.37, 0.3), 1.16, couleur, 12)
            tube((0, 1.18, 0.3), (0, 1.23, 0.3), 1.17, "ad6322" if casque else nuit, 12)
            boite((0, 1.76, 0.22), (0.19, 0.62, 1.5), couleur)
            etoile((0, 1.57, 1.17), 0.29, rouge if casque else or_)

    # Carrières, consoles de chantier et pioches sur le Petit Pic.
    for j, d in enumerate([864, 1002, 1138], 1):
        i = station(d)
        p = tranche(i, -15, 6)
        n = (points[i] - p).normalized()
        n.y = 0
        n = (n + direction(i) * 0.83).normalized()
        with pose(p, n):
            boite((0, -0.55, 0), (10, 1.1, 6), acier)
            boite((0, -0.38, 3), (10, 0.65, 0.25), or_)
            for k in range(-4, 5, 2):
                with pose((k, -0.38, 3.16), roulis=0.48):
                    boite((0, 0, 0), (0.73, 0.73, 0.11), encre)
            for k in (-4, 4):
                tube((k, -0.85, 1.8), (k, -11, 0), 0.35, nuit, 7)
            with pose((0, 0, 0), taille=1.56):
                tortue(True, False)
            bloc((3, 0.7, 0.8), 1.5, False)
        finir("Ouvrier" + str(j))
        main = p + 2.64 * haut + n * 1.63
        with pose(main, n):
            tube((-1.62, -0.65, 0), (3.3, 1.32, 0), 0.17, "ac5933")
            for s in (-1, 1):
                tube((s * 0.88, 0.1, -1.23), (s * 0.96, 0.39 * s, -0.09), 0.42, vert)
                rond((s * 0.96, 0.39 * s, 0), 0.51, lime, 7, 4)
            with pose((3.3, 1.32, 0), roulis=0.39):
                boite((0, 0, 0), (0.68, 0.75, 0.49), argent)
                for s in (-1, 1):
                    tube((0, 0, 0), (0, 1.62 * s, 0), 0.35, nuit, 5, 0)
        pivot("Pioche" + str(j), main)

    # Bastion circulaire du garde entre les bras du U.
    for y, h, r, c in [
        (205, 3, 15, nuit),
        (208, 1, 14, rouge),
        (209, 14, 10, acier),
        (223, 1, 13, encre),
        (224, 0.6, 13, or_),
        (224.6, 1, 12, nuit),
    ]:
        tube((-60, y, -275), (-60, y + h, -275), r, c, 16)
    for j in range(12):
        a = tau * j / 12
        with pose((-60 + 10 * cos(a), 211, -275 + 10 * sin(a)), (cos(a), 0, sin(a))):
            boite((0, 5, 0), (2, 13, 1.5), nuit)
            boite((0, 5, 0.82), (0.61, 10, 0.16), glace)
            tube((0, 14.4, 0), (0, 17, 0), 0.19, argent, 6)
            tube((0, 17, 0), (5, 17, -1.34), 0.18, rouge, 6)
    finir("Bastion")
    with pose((-60, 225.6, -275), taille=3.7):
        tortue(False, False)
        tube((-0.84, 1.92, 0.1), (-1.23, 1.3, 0.73), 0.31, vert)
        rond((-1.23, 1.3, 0.73), 0.38, lime)

        for s in (-1, 1):
            boite((s * 0.36, 2.52, 1.42), (0.74, 0.24, 0.14), "452c32")
    pivot("Garde", (-60, 225.6, -275))
    with pose((-60, 225.6, -275), taille=3.7):
        tube((0.8, 1.89, 0.1), (1.4, 2.79, 0.16), 0.32, vert)
        rond((1.4, 2.79, 0.16), 0.39, lime)
    pivot("BrasGarde", (-57.04, 232.593, -274.63))

    # Caserne de sport. Les équipements se voient depuis le dernier couloir.
    boite((21, 110.11, -220), (9, 0.22, 41), "245665")
    for z in range(-240, -200, 5):
        boite((21, 110.24, z), (9, 0.03, 0.12), creme)
    for h in (110.6, 120.8):
        boite((25.32, h, -220), (0.4, 1.1, 41), rouge)
    for z in range(-239, -198, 4):
        boite((25.21, 115.5, z), (0.6, 9, 0.27), acier)
    for z in [-236, -228]:
        boite((21, 110.35, z), (4, 0.13, 6), "ed7148")
    finir("Dojo")
    for z in [-236, -228]:
        with pose((21, 110.43, z), (-0.22, 0, 1), taille=1.05):
            with pose((0, 0.84, -1.7), (0, -0.936, 0.352)):
                tortue(True, False, True, True)
            for s in (-1, 1):
                rond((s * 1.12, 0.2, 0.3), 0.27, lime, 7, 3)
                tube((s * 1.12, 0.24, 0.3), (s * 0.86, 1.35, 0.17), 0.24, vert)
        pivot("Pompes" + str(-z), (21, 110.22, z - 2))
    boite((21, 111, -216), (2.6, 0.6, 6), bordeaux)
    for s in (-1, 1):
        boite((21, 110.5, -216 + s * 2), (2, 0.9, 0.4), nuit)
        boite((21 + s * 2.15, 112.3, -215), (0.28, 4, 0.25), argent)
    with pose((21, 112.4, -218), (0, 0.99, -0.1)):
        tortue(True, False)
    finir("ZoneSport")
    tube((17.4, 114, -215), (24.6, 114, -215), 0.14, argent)
    for s in (-1, 1):
        tube((21 + s * 2.48, 114, -215), (21 + s * 3.25, 114, -215), 1.16, encre, 12)
        tube((21 + s * 2.95, 114, -215), (21 + s * 3.31, 114, -215), 0.91, rouge, 12)
        tube((21 + s * 0.8, 112.7, -215.7), (21 + s * 1.24, 114, -215), 0.28, vert)
        rond((21 + s * 1.24, 114, -215), 0.36, lime)
    pivot("Haltères", (21, 112.7, -215))
    # Roue d'entraînement verticale vue de côté.
    for s in (-1, 1):
        tube((19, 114.56, -205), (19, 110.1, -205 + s * 3), 0.24, acier)
    finir("Trépied")
    for i in range(16):
        t, u = tau * i / 16, tau * (i + 1) / 16
        a = v(21, 114.56 + 4 * cos(t), -205 + 4 * sin(t))
        b = v(21, 114.56 + 4 * cos(u), -205 + 4 * sin(u))
        tube(a - v(1.7, 0, 0), a + v(1.7, 0, 0), 0.11, argent, 5)
        for s in (-1, 1):
            tube(a + v(s * 1.7, 0, 0), b + v(s * 1.7, 0, 0), 0.22, or_, 6)
        if i % 4 == 0:
            tube((22.7, 114.56, -205), a + v(1.7, 0, 0), 0.13, rouge, 5)
    pivot("Roue", (21, 114.56, -205))
    with pose((21, 110.72, -205), (-0.49, 0, -1), taille=1.08):
        tortue(True, True, False)
    pivot("Coureur", (21, 110.72, -205))
    for s in (-1, 1):
        with pose((21, 110.72, -205), (-0.49, 0, -1), taille=1.08):
            tube((s * 0.44, 0.34, 0), (s * 0.39, 1.08, -0.05), 0.28, vert, 7)
            rond((s * 0.51, 0.32, 0.13), (0.44, 0.34, 0.57), "683733", 7, 4)
            boite((s * 0.51, 0.12, 0.13), (0.77, 0.21, 0.9), encre)
        pivot("PiedDroit" if s > 0 else "PiedGauche", (21, 111.86, -205))

    # Char de la place d'armes. Chenilles à patins, barbotins, blindage en biseau.
    base = v(-59, 0, 57)
    with pose(base):
        for h, r, c in [
            (-14, 28, acier),
            (-1, 29, nuit),
            (0.1, 27, rouge),
            (0.7, 26, "657f91"),
        ]:
            tube((0, h - 2, 0), (0, h + 1, 0), r, c, 24)
        tube((0, -14, 0), (0, -1, 0), 27, acier, 24)
        for i in range(20):
            a = tau * i / 20
            with pose((23 * sin(a), 1.73, 23 * cos(a)), (sin(a), 0, cos(a))):
                boite((0, 0, 0), (4, 0.06, 2.1), creme)
        for s in (-1, 1):
            x = s * 10
            boite((x, 5.3, 0), (5, 7, 28), encre)
            for z in range(-12, 13, 4):
                for r, d, c in [
                    (2.32, 2.74, nuit),
                    (1.85, 3.1, "658071"),
                    (1, 3.25, "293d42"),
                    (0.55, 3.44, or_),
                ]:
                    tube((x, 5.24, z), (x + d * s, 5.24, z), r, c, 10)
            for z in range(-14, 15, 2):
                for h in (2, 8.7):
                    boite((x, h, z), (5.4, 0.95, 1.62), "415267")
            for t in (-1, 1):
                for j in range(4):
                    boite((x, 3.1 + j * 1.55, t * 14.2), (5.35, 1.27, 1), acier)
            boite((x, 9.33, 0), (6, 0.8, 31), "748679")
            boite((x, 9.76, 0), (6.1, 0.19, 30), argent)
            for z in (-11, 9):
                boite((s * 8.6, 10.8, z), (4, 2, 4.7), "39524a")
                boite((s * 8.6, 10.9, z), (4.1, 0.3, 4.78), or_)
        boite((0, 6.45, 0), (16, 6.9, 27), "50685c")
        boite((0, 9.25, 0), (17, 3.2, 29), "7a9067")
        for s in (-1, 1):
            for t in (-1, 1):
                tube((s * 5.7, 9, t * 14.4), (s * 5.7, 9, t * 15.3), 1.18, nuit, 10)
                tube((s * 5.7, 9, t * 15.28), (s * 5.7, 9, t * 15.5), 0.85, creme, 10)
        tube((0, 10.85, 0), (0, 12, 0), 9.2, encre, 16)
        tube((0, 11.3, 0), (0, 12, 0), 9.4, rouge, 16)
        etoile((0, 7.7, 14.56), 2.82, rouge)
        with pose((-10, 10, -10), taille=1.35):
            drapeau(14)
    finir("Tank")
    with pose(base):
        tube((0, 12, 0), (0, 18, 0), 9.4, "70855e", 10, 7.1)
        tube((0, 16.3, 0), (0, 17.35, 0), 8.05, rouge, 10, 7.65)
        tube((0, 18, 0), (0, 18.55, 0), 7.3, "9da678", 10)
        tube((0, 18.55, 0), (0, 20, 0), 4.3, encre, 12)
        with pose((0, 16.5, 0), taille=2.34):
            tortue(False, True, False)
        for s in (-1, 1):
            with pose((s * 7.9, 15, 0), (s, 0, 0)):
                etoile((0, 0, 0.61), 2.44, creme)
        for a, b, r, c in [
            (6, 10, 3, nuit),
            (10, 22, 1.38, "425653"),
            (13, 14, 1.52, or_),
            (19, 24, 1.93, "354451"),
            (22.5, 24.3, 2, rouge),
            (24.3, 24.45, 1.35, encre),
        ]:
            tube((0, 15, a), (0, 15, b), r, c, 12)
    pivot("Tourelle", base)

    def fanion_mural(x, y, z, r):
        with pose((x, y, z), taille=r):
            boite((0, 0, 0), (4, 7, 0.21), bordeaux)
            boite((0, 0.24, 0.14), (3.75, 6.6, 0.15), rouge)
            for s in (-1, 1):
                boite((s * 1.72, 0.24, 0.25), (0.1, 6.6, 0.1), or_)
            etoile((0, 0.72, 0.26), 1.58, creme)
            for k in (-1.65, -2.36):
                chevron(0, k, 0.29, 0.45, or_, 1)
            tube((-2.52, 3.54, 0.12), (2.52, 3.54, 0.12), 0.18, or_)

    # Portique à damier. Les faces pleines portent les inscriptions dans Godot.
    with pose((68, 13, 0), (-1, 0, 0)):
        for s in (-1, 1):
            for y, w, h, d, c in [
                (4.7, 2.1, 14, 3.5, nuit),
                (1, 3.4, 4, 4.4, acier),
                (3.1, 3, 0.54, 4, rouge),
                (11, 3.9, 5.1, 4, rouge),
                (14, 4.2, 1.1, 4.4, encre),
                (14.6, 4.3, 0.25, 4.5, neige),
            ]:
                boite((13.5 * s, y, 0), (w, h, d), c)
            for z in (-1, 1):
                boite((s * 13.5, 6.1, z * 1.8), (0.55, 5, 0.3), glace)
            with pose((13.5 * s, 14.4, 0), taille=0.9):
                drapeau(8)
            for t in (-1, 1):
                with pose((s * 13.45, 11.06, t * 2), (0, 0, t)):
                    boite((0, 0, 0.12), (4.55, 4.55, 0.18), or_)
                    boite((0, 0, 0.23), (4.24, 4.24, 0.17), nuit)
        boite((0, 11.98, 0), (24, 5.4, 2.7), encre)
        boite((0, 14.75, 0), (24.5, 0.51, 3.1), neige)
        for s in (-1, 1):
            boite((0, 12.85, 1.39 * s), (23.9, 3.08, 0.21), rouge)
            boite((0, 11.27, 1.4 * s), (23.9, 0.13, 0.28), or_)
            for i in range(-18, 18):
                for j in (0, 1):
                    boite(
                        ((i + 0.5) * 0.64, 9.52 + 0.63 * j, 1.41 * s),
                        (0.64, 0.64, 0.19),
                        creme if (i + j) % 2 else encre,
                    )
            for j in range(-2, 3):
                tube((j * 1.2, 8.92, 1.01 * s), (j * 1.2, 8.92, 1.54 * s), 0.49, nuit)
                tube(
                    (j * 1.2, 8.92, 1.56 * s), (j * 1.2, 8.92, 1.63 * s), 0.34, "84ffad"
                )
        for x in range(-10, 10):
            for j in range(2):
                boite(
                    (x + 0.5, 0.054, j - 0.5),
                    (1, 0.024, 1),
                    creme if (x + j) % 2 else encre,
                )
    finir("Arrivée")
    # La forteresse est encastrée dans la roche des deux côtés du massif.
    for haut_portail in (True, False):
        centre = v(-133.4, 240, -335) if haut_portail else v(5, 2, -40)
        axe = (-1, 0, 0) if haut_portail else (0, 0, 1)
        with pose(centre, axe):
            for s in (-1, 1):
                x = s * 16
                for y, w, h, d, c in [
                    (6, 11, 26, 10, acier),
                    (14, 10.5, 3.4, 11, nuit),
                    (16, 11, 1, 11, rouge),
                    (17, 11.3, 0.55, 11.35, neige),
                ]:
                    boite((x, y, -3), (w, h, d), c)
                for y in range(1, 14, 3):
                    boite((x, y, 2.04), (10.9, 0.12, 0.15), nuit)
                    for k in (-4, 4):
                        tube(
                            (x + k, y + 0.48, 2.02),
                            (x + k, y + 0.48, 2.23),
                            0.19,
                            argent,
                            6,
                        )
                fanion_mural(x, 7, 2.32, 1.45)
                for y in (1, 9.3):
                    boite((s * 10.74, y, 2.12), (1.2, 2.1, 0.4), nuit)
                    boite((s * 10.74, y, 2.37), (0.56, 1.77, 0.2), glace)
                if haut_portail:
                    with pose((s * 17, 17, -1), taille=1.36):
                        drapeau(11)
            boite((0, 15, -2), (24, 6, 7), nuit)
            boite((0, 15, 1.52), (21, 4.9, 0.32), bordeaux)
            boite((0, 13, 1.71), (21, 0.38, 0.26), or_)
            boite((0, 18.3, -1), (27, 0.77, 7), neige)
            for i in range(-8, 9):
                with pose((i * 1.13, 12.3, 1.67), roulis=0.48):
                    boite((0, 0, 0), (0.57, 1.05, 0.12), or_)
            if haut_portail:
                for y, w, h, d, c in [
                    (20, 27, 4, 12, acier),
                    (24, 23, 4, 10, "225977"),
                    (26, 28, 2, 12, nuit),
                    (27.5, 29, 1, 13, neige),
                ]:
                    boite((0, y, -5), (w, h, d), c)
                for x in range(-11, 12, 2):
                    boite((x, 24, 0.34), (0.25, 4, 0.72), nuit)
                for h in (22.5, 25):
                    boite((0, h, 0.02), (22, 0.15, 0.12), glace)
                for x in (-9, 7):
                    tube((x, 27, -4), (x, 43 + x * 0.39, -4), 0.38, acier, 8, 0.12)
                    rond((x, 43 + x * 0.39, -4), 0.43, rouge, 6, 3)
                tube((0, 19, 1), (0, 19, 2.2), 3.22, encre, 12)
                tube((0, 19, 2.21), (0, 19, 2.42), 2.93, rouge, 12)
                etoile((0, 19, 2.46), 2.63, or_)
    finir("Forteresse")

    # Écran de contrôle, supports des tableaux et poutres à treillis de la salle centrale.
    def tableau(p, n, r):
        with pose(p, n, r):
            boite((0, 0, 0), (1.2, 1.2, 0.09), nuit)
            boite((0, 0, 0.054), (1.13, 1.13, 0.052), or_)
            boite((0, 0, 0.086), (1.065, 1.065, 0.024), bordeaux)
            boite((0, 0.68, 0.13), (0.92, 0.08, 0.23), acier)
            boite((0, 0.63, 0.18), (0.73, 0.04, 0.13), creme)

    for x in (-92, -72, -52, -32):
        tableau((x, 246, -345.9), (0, 0, 1), 8.5)
    for z in (-302, -273, -246):
        i = min(
            range(reperes["Entrée"], reperes["Sas"]),
            key=lambda i: (points[i] - v(-90, 230, z)).length,
        )
        h = points[i].y + 7.5
        tableau((-100.94, h, z), (1, 0, 0), 8.5)
    for x in (-90, -30):
        tableau((x, 221, -211.2), (0, 0, -1), 10)
    for x in (-77, -59, -42):
        with pose((x, 226, -211.6), (0, 0, -1)):
            fanion_mural(0, 0, 0, 2.5)
    for z in [-309, -261, -231]:
        for x in range(-99, -16, 8):
            for y in (248, 253):
                tube((x, y, z), (x + 8, y, z), 0.42, acier, 5)
            for s in (0, 1):
                tube((x + s * 8, 248, z), (x + (1 - s) * 8, 253, z), 0.27, "a05542", 5)
        for x in [-73, -46]:
            with pose((x, 244, z), (0, 0, 1 if x == -46 else -1)):
                fanion_mural(0, 0, 0, 1.1)
    for z in (-303, -274, -246):
        with pose((-12, 240, z), (-1, 0, 0)):
            fanion_mural(0, 0, 0, 2.4)
    finir("Tribune")

    # Trois quartiers identifiables aux couleurs de leurs gaines et aux numéros.
    for depart, fin, axe, c in [
        ("Sas", v(90, 210, -335), v(1, 0, 0), or_),
        ("Descente", v(110, 157, -148), v(0, 0, 1), glace),
        ("Retour", v(50, 110, -248), v(0, 0, -1), rouge),
    ]:
        a = points[reperes[depart]]
        longueur = int((fin - a).dot(axe))
        with pose(a, -axe):

            def niveau(d, denivele=fin.y - a.y, distance=longueur):
                return d * denivele / distance

            for s in (-1, 1):
                for x, y, r, color in [
                    (10.42, 11.33, 0.58, c),
                    (9.26, 12.4, 0.42, argent),
                    (8.3, 13.43, 0.41, encre),
                ]:
                    tube(
                        (s * x, y, 0),
                        (s * x, niveau(longueur) + y, -longueur),
                        r,
                        color,
                        8,
                    )
                for d in range(6, longueur - 5, 12):
                    h = niveau(d)
                    with pose((11.48 * s, h, -d), (-s, 0, 0)):
                        boite((0, 6.2, 0), (8.9, 5.3, 0.25), nuit)
                        boite((0, 6.23, 0.14), (8.2, 4.65, 0.17), encre)
                        for j in range(5):
                            boite((0, 4.74 + j * 0.71, 0.26), (7.7, 0.4, 0.36), acier)
                        for x in (-4.65, 4.65):
                            boite((x, 6.2, 0), (0.38, 6, 0.63), c)
                        for k in range(3):
                            boite((-2.6 + k, 8.21, 0.41), (0.56, 0.28, 0.14), c)
                    for x, y in [(10.42, 11.33), (9.26, 12.4)]:
                        tube((s * x, h + y, -d), (s * x, h + y, -d - 0.48), 0.75, acier)
            for d in range(18, longueur - 10, 36):
                h = niveau(d)
                boite((0, h + 13.8, -d), (12.3, 3.72, 0.85), encre)
                boite((0, h + 12.02, -d), (12.4, 0.33, 1), c)
                for s in (-1, 1):
                    tube((s * 5, h + 15, -d), (s * 5, h + 17, -d), 0.38, argent)
        finir("Conduites" + depart)
    # Alerte rouge au bord du puits, flèches et volets de ventilation.
    for s in (-1, 1):
        for z in (-199, -193):
            x = 5 + s * 10.14
            boite((x, 118, z), (1.38, 3, 1.53), encre)
            tube((x, 119.5, z), (x, 119.94, z), 1.05, argent)
            tube((x, 120, z), (x, 121.3, z), 0.82, rouge, 10, 0.64)
        for h in (63, 84, 105):
            for z in (-179, -155, -134):
                x = 5 + s * 9.94
                boite((x, h, z), (0.14, 9, 13), encre)
                for j in range(6):
                    boite((x - s * 0.13, h - 3 + j * 1.27, z), (0.25, 0.55, 12), acier)
    boite((5, 123, -193), (19, 3.8, 1), encre)
    boite((5, 121, -193), (19, 0.44, 1), rouge)
    boite((17, 120, -220), (1, 3.5, 32), bordeaux)
    boite((17, 118.25, -220), (1.1, 0.23, 32), or_)
    finir("Alarmes")

    # Éclairage et montants triangulés du viaduc, barrières des zones exposées.
    for d in [
        630,
        655,
        733,
        777,
        834,
        933,
        1301,
        1372,
        1420,
        1531,
        1595,
        1650,
        2934,
        2972,
        3042,
        3114,
        3195,
        3252,
    ]:
        i = station(d)
        for s in (-1, 1):
            with pose(tranche(i, 12.42 * s, 0), direction(i)):
                boite((0, 2.4, 0), (0.38, 6, 0.47), encre)
                boite((0, 1.4, 0), (0.56, 2.8, 0.58), argent)
                boite((0, 4.87, 0), (0.79, 1.42, 0.81), nuit)
                boite((0, 4.87, 0.42), (0.57, 1.14, 0.12), or_)
                boite((0, 5.67, 0), (0.94, 0.24, 0.89), neige)
    for d in (562, 598, 642, 706, 761, 804, 861, 910):
        i = station(d)
        milieu = points[i] - v(0, 14, 0)
        for s in (-1, 1):
            tube(milieu, tranche(i, s * 10, -1.16), 0.63, nuit, 6)
        with pose(milieu, direction(i)):
            boite((0, 10, 0), (19, 1, 1.8), bordeaux)
            boite((0, 1, 0), (7, 4, 7), nuit)
            boite((0, 1, 0), (7.2, 0.77, 7.2), rouge)
    finir("Viaduc")

    # Points d'ancrage et pictogrammes de chute de pierres.
    for d in [42, 184, 329, 474, 823, 960, 1100]:
        i = station(d)
        with pose(
            tranche(i, 13.38, 4.3), direction(i) + (points[i] - tranche(i, 1)) * 0.35
        ):
            tube((0, -5, 0), (0, 0, 0), 0.19, acier, 6)
            with pose((0, 0, 0), roulis=pi / 4):
                boite((0, 0, 0), (3.86, 3.86, 0.34), encre)
                boite((0, 0, 0.18), (3.46, 3.46, 0.12), or_)
            face([v(-1.3, -1, 0.27), v(-0.8, 1, 0.27), v(0.2, -1, 0.27)], encre)
            for x, y, r in [(-0.1, 1, 0.43), (0.64, 0.22, 0.38), (1.2, -0.63, 0.32)]:
                tube((x, y, 0.27), (x, y, 0.34), r, encre, 6)
    finir("Signalisation")
