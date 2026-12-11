"""Découpe les recouvrements coplanaires avant l’export des lots de décor."""
from collections import defaultdict

from mathutils import Vector
from mathutils.geometry import normal, tessellate_polygon


def cote(a, b, point):
    return (b[0] - a[0]) * (point[1] - a[1]) - (b[1] - a[1]) * (point[0] - a[0])


def aire_double(polygone):
    return sum(cote(polygone[0], a, b) for a, b in zip(polygone[1:], polygone[2:]))


def decouper(polygone, bord):
    """Soustrait un polygone convexe orienté dans le sens trigonométrique."""
    reste, dedans = [], polygone
    for a, b in zip(bord, bord[1:] + bord[:1]):
        gauche, droite = [], []
        for p, q in zip(dedans[-1:] + dedans[:-1], dedans):
            dp, dq = cote(a, b, p), cote(a, b, q)
            if (dp >= 0) != (dq >= 0):
                t = dp / (dp - dq)
                intersection = tuple(u + (v - u) * t for u, v in zip(p, q))
                gauche.append(intersection)
                droite.append(intersection)
            (gauche if dq >= 0 else droite).append(q)
        if abs(aire_double(droite)) > 1e-8:
            reste.append(droite)
        if abs(aire_double(gauche)) <= 1e-8:
            return [polygone]
        dedans = gauche
    return reste


def convexes(points):
    if all(cote(points[i-2], points[i-1], p) >= -1e-8 for i, p in enumerate(points)):
        return [points]
    return [[points[i] for i in triangle]
            for triangle in tessellate_polygon([[Vector(point) for point in points]])]


def nettoyer(sommets, faces, teintes):
    """Conserve la dernière face sur chaque recouvrement de même orientation.

    Les faces opposées peuvent fermer un volume ou un décor à deux côtés.
    Les indices des faces conservées et les collisions restent indépendants.
    """
    plans = defaultdict(list)
    sortie = []
    for face, teinte in reversed(list(zip(faces, teintes))):
        points = [sommets[i] for i in face]
        direction = normal([Vector(p) for p in points])
        distance = direction.dot(Vector(points[0]))
        if direction.length == 0:
            continue
        if any(abs(direction.dot(Vector(p)) - distance) > 1e-5 for p in points):
            sortie.append((face, teinte))
            continue
        axe = max(range(3), key=lambda i: abs(direction[i]))
        u, v = (axe + 1) % 3, (axe + 2) % 3
        inverse = direction[axe] < 0
        projection = [(p[u], p[v]) for p in points]
        if inverse:
            projection.reverse()
        if aire_double(projection) <= 1e-8:
            continue
        x, y = zip(*projection)
        limites = min(x), min(y), max(x), max(y)
        plan = plans[tuple(round(c, 5) for c in (*direction, distance))]
        voisins = [bords for (x0, y0, x1, y1), bords in plan
                   if min(x1, limites[2]) - max(x0, limites[0]) > 1e-6
                   and min(y1, limites[3]) - max(y0, limites[1]) > 1e-6]
        bords = convexes(projection)
        plan.append((limites, bords))
        if not voisins:
            sortie.append((face, teinte))
            continue
        morceaux = bords
        for voisin in voisins:
            for bord in voisin:
                morceaux = [reste for morceau in morceaux for reste in decouper(morceau, bord)]
        if morceaux == bords:
            sortie.append((face, teinte))
            continue
        for morceau in morceaux:
            debut = len(sommets)
            for x, y in (reversed(morceau) if inverse else morceau):
                point = [0., 0., 0.]
                point[u], point[v] = x, y
                point[axe] = (distance - x * direction[u] - y * direction[v]) / direction[axe]
                sommets.append(point)
            sortie.append((tuple(range(debut, len(sommets))), teinte))
    faces[:], teintes[:] = map(list, zip(*reversed(sortie))) if sortie else ([], [])
