"""Volumes du tribunal, en coordonnées Godot (x est, z sud, y altitude)."""
from math import cos, hypot, pi, sin

CONTOUR = [(-41, -39), (41, -39), (48, -32), (48, 32),
           (41, 39), (-41, 39), (-48, 32), (-48, -32)]


def arrondir(contour):
    points = []
    for i, (x,z) in enumerate(contour):
        a,b = contour[i-1], contour[(i+1) % len(contour)]
        for j in range(5):
            t = j/4
            points.append((x + .14*((1-t)**2*(a[0]-x) + t*t*(b[0]-x)),
                           z + .14*((1-t)**2*(a[1]-z) + t*t*(b[1]-z))))
    return points


CONTOUR = arrondir(CONTOUR)


def surfaces():
    """Courbes de niveau jointives. Les deux quarts d'ellipse relient les accès."""
    for nom, demi, fond, avant, largeur, profondeur, hauteur in [
        ("Estrade", 19, -39, -27, 18, 12, 3),
        ("Tribune", 8, -48, -38, 15, 10, 2),
    ]:
        def point(u, y, v):
            return (u,y,v) if nom == "Estrade" else (-v,y,u+3)

        def anneau(t):
            y = hauteur*(1-t*t*(3-2*t))
            rx,rz = 3+largeur*t, 3+profondeur*t
            gauche = [point(-demi-rx,y,fond)]
            for j in range(9):
                angle = pi*j/16
                gauche.append(point(-demi-rx*cos(angle),y,avant-3+rz*sin(angle)))
            milieu = []
            for u in (-12,-9,-7,-5,0,5,7,9,12):
                if abs(u)>=demi:
                    continue
                # Six mètres au moins pour monter depuis la salle, même sans élan.
                # Les épaules rejoignent progressivement les joues de l'estrade.
                facteur = min(1,max(0,(abs(u)-5)/7)) if nom=="Estrade" else 1
                facteur = facteur*facteur*(3-2*facteur)
                milieu.append(point(u,y,avant+t*(6+(profondeur-6)*facteur)))
            droite = [point(-p[0],y,p[2]) if nom=="Estrade" else
                      (p[0],y,6-p[2]) for p in reversed(gauche)]
            return gauche + milieu + droite

        haut = anneau(0)
        centre = point(0,hauteur,(fond+avant)/2)
        triangles = [(centre,a,b) for a,b in zip(haut,haut[1:]+haut[:1])]
        for j in range(1,13):
            bas = anneau(j/12)
            for i in range(len(bas)-1):
                triangles.extend([(haut[i],bas[i],bas[i+1]),(haut[i],bas[i+1],haut[i+1])])
            haut = bas
        yield nom, triangles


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
    for nom, triangles in surfaces():
        # Godot considère horaire la face avant du maillage de collision.
        valeurs = ", ".join(f"{v:.5f}" for triangle in triangles
                            for point in reversed(triangle) for v in point)
        formes.append(f'[sub_resource type="ConcavePolygonShape3D" id="{nom}"]\n'
                      f'data = PackedVector3Array({valeurs})\n')
        noeuds.append(f'[node name="{nom}" type="CollisionShape3D" parent="."]\n'
                      f'shape = SubResource("{nom}")\n')
    chemin.write_text('[gd_scene format=3]\n\n' + "\n".join(formes)
                      + '\n[node name="Volumes" type="StaticBody3D"]\n\n' + "\n".join(noeuds))
