"""Volumes du tribunal, en coordonnées Godot (x est, z sud, y altitude)."""
from math import cos, hypot, pi, sin

CONTOUR = [(-41, -39), (41, -39), (48, -32), (48, 32),
           (41, 39), (-41, 39), (-48, 32), (-48, -32)]


def rectangle(x0, x1, z0, z1, pan=0):
    if pan:
        return [(x0+pan,z0), (x1-pan,z0), (x1,z0+pan), (x1,z1-pan),
                (x1-pan,z1), (x0+pan,z1), (x0,z1-pan), (x0,z0+pan)]
    return [(x0,z0), (x1,z0), (x1,z1), (x0,z1)]


def volumes():
    """Chaque polygone convexe a un dessus plan ou incliné et un dessous enterré."""
    yield "Dallage", CONTOUR, 0
    for i, (x,z) in enumerate(CONTOUR):
        u,v = CONTOUR[(i+1) % len(CONTOUR)]
        longueur = hypot(u-x, v-z)
        dx,dz = 1.4*(v-z)/longueur, 1.4*(x-u)/longueur
        yield f"Lambris{i+1}", [(x,z),(u,v),(u+dx,v+dz),(x+dx,z+dz)], 4.8
    yield "Estrade", rectangle(-22,22,-39,-27), 3
    for signe, nom in [(-1, "Ouest"),(1, "Est")]:
        yield "Rampe"+nom, rectangle(*sorted((22*signe,39*signe)),-39,-27), lambda x,z: (39-abs(x))*3/17
    # Joues inclinées de part et d'autre du saut. Un bot peut remonter par l'avant.
    for a,b,nom in [(-22,-7,"Gauche"), (7,22,"Droite")]:
        yield "Descente"+nom, rectangle(a,b,-27,-16), lambda x,z: (-16-z)*3/11
    yield "Tribune", rectangle(38,48,-8,14), 2
    yield "RampeJuryNord", rectangle(38,48,-20,-8), lambda x,z: (z+20)/6
    yield "RampeJurySud", rectangle(38,48,14,26), lambda x,z: (26-z)/6
    # Une entrée latérale permet de sortir par le milieu et de couper vers le cube.
    yield "AccesJury", rectangle(29,38,-3,9), lambda x,z: (x-29)*2/9
    for nom, x0, x1, z in [
        ("NordOuest", -27.5, -11.5, 16), ("NordEst", 11.5, 26.5, 16),
        ("SudOuest", -24, -8, 27), ("SudEst", 12, 30, 27),
    ]:
        yield "Banc"+nom, rectangle(x0, x1, z-1.1, z+1.1, .9), 1.6
    # Façade arrondie vers le public et tablette droite du côté du témoin.
    pupitre = [(-3.2, 8.6), (3.2, 8.6)]
    for i in range(13):
        angle = pi*i/12
        pupitre.append((3.5*cos(angle), 9+2.7*sin(angle)))
    yield "Pupitre", pupitre, 1.65
    yield "TableDefense", rectangle(-25,-22,-6,1,.85), 1.6


def sommets(polygone, hauteur):
    return [(x,-.35,z) for x,z in polygone] + [
        (x,hauteur(x,z) if callable(hauteur) else hauteur,z) for x,z in polygone]


def ecrire_collisions(chemin):
    formes, noeuds = [], []
    for nom, poly, hauteur in volumes():
        valeurs = ", ".join(f"{v:.5f}".rstrip("0").rstrip(".")
                            for point in sommets(poly, hauteur) for v in point)
        formes.append(f'[sub_resource type="ConvexPolygonShape3D" id="{nom}"]\n'
                      f'points = PackedVector3Array({valeurs})\n')
        noeuds.append(f'[node name="{nom}" type="CollisionShape3D" parent="."]\n'
                      f'shape = SubResource("{nom}")\n')
    chemin.write_text('[gd_scene format=3]\n\n' + "\n".join(formes)
                      + '\n[node name="Volumes" type="StaticBody3D"]\n\n' + "\n".join(noeuds))
