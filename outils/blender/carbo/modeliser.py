"""Depuis la racine : blender -b --python outils/blender/carbo/modeliser.py"""
import math
from random import Random
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector

DOSSIER = Path(__file__).resolve().parent
DESTINATION = DOSSIER.parents[2] / "goo-goo-kart/assets/pilotes/carbo"
sys.path.insert(0, str(DOSSIER.parent))
from pieces import exporter

SAUCE, GLACAGE, JAUNE = "e9d59e", "fff0c2", "d9bd80"
CHEVEUX, SPAGHETTI = "372925", "eac56c"
PEAU, POMMETTE, ENCRE = "edb99b", "e4a383", "462623"
CREME = "fff4d9"
sommets, faces, teintes, surfaces = [], [], [], []
marbrures = bpy.data.images.load(str(DESTINATION / "carbonara.webp"))
marbrures.colorspace_settings.name = "Non-Color"
pixels = marbrures.pixels[:]


def sections(anneaux, teinte):
    """Relie des sections fermées de même résolution."""
    debut = len(sommets)
    n = len(anneaux[0])
    debut_faces = len(faces)
    for anneau in anneaux:
        sommets.extend(anneau)
        teintes.extend([teinte] * n)
    faces.append(tuple(range(debut + n - 1, debut - 1, -1)))
    for j in range(len(anneaux) - 1):
        for i in range(n):
            a = debut + j * n + i
            b = debut + j * n + (i + 1) % n
            faces.append((a, b, b+n, a+n))
    fin = len(sommets)
    faces.append(tuple(range(fin-n, fin)))
    surfaces.extend([int(teinte in (GLACAGE, SAUCE, JAUNE))] * (len(faces)-debut_faces))


def fuseau(teinte, etages, n=20):
    angles = [i*math.tau/n for i in range(n)]
    anneaux = [[(x+rx*math.cos(a), y+ry*math.sin(a), z) for a in angles]
               for x,y,z,rx,ry in etages]
    sections(anneaux, teinte)
    return anneaux


def ovale(teinte, centre, rayons, n=14, m=6):
    x,y,z = centre
    rx,ry,rz = rayons
    etages = []
    for j in range(m+1):
        a = -.5*math.pi + .014 + (math.pi-.028)*j/m
        etages.append((x,y,z+rz*math.sin(a),rx*math.cos(a),ry*math.cos(a)))
    return fuseau(teinte, etages, n)


def cordon(teinte, points, n=10):
    centres = [Vector(p[:3]) for p in points]
    u = (centres[1]-centres[0]).orthogonal().normalized()
    anneaux = []
    for i, (centre, point) in enumerate(zip(centres, points)):
        axe = (centres[min(i+1,len(points)-1)]-centres[max(i-1,0)]).normalized()
        u = (u - axe*u.dot(axe)).normalized()
        v = axe.cross(u)
        anneaux.append([centre+point[3]*(u*math.cos(k*math.tau/n)+v*math.sin(k*math.tau/n))
                        for k in range(n)])
    sections(anneaux, teinte)
    return anneaux


def garnir(anneaux, centre, poivre, guanciale, graine, calibre=1.0):
    """Répartit des éclats et des dés sur la surface, même dans les deux poses."""
    hasard = Random(graine)
    facettes, poids = [], []
    for bas, haut in zip(anneaux, anneaux[1:]):
        for i in range(len(bas)):
            j = (i+1) % len(bas)
            a,b,c,d = [Vector(v) for v in (bas[i],bas[j],haut[j],haut[i])]
            normale = (b-a).cross(d-a)
            poids.append(normale.length)
            normale.normalize()
            if normale.dot((a+b+c+d)/4-Vector(centre)) < 0:
                normale.negate()
            facettes.append((a,b,c,d,normale))
    def tirer_point():
        a,b,c,d,n = hasard.choices(facettes,weights=poids)[0]
        u,v = hasard.random(),hasard.random()
        return a.lerp(b,u).lerp(d.lerp(c,u),v), n

    des = []
    for k in range(poivre+guanciale):
        point,n = tirer_point()
        if k >= poivre:
            # Préférer un endroit libre, afin que les gros dés gardent leur silhouette.
            if des:
                candidats = [(point,n)] + [tirer_point() for _ in range(5)]
                point,n = max(candidats, key=lambda paire: min((paire[0]-p).length_squared for p in des))
            des.append(point)
        angle = hasard.uniform(0,math.tau)
        axe = n.orthogonal().normalized()
        largeur = axe*math.cos(angle)+n.cross(axe)*math.sin(angle)
        longueur = n.cross(largeur)
        if k < poivre:
            rayon = hasard.uniform(.003,.0065)
            contour = [(-1,-.35),(.78,-.60),(.52,.67),(-.67,.55)]
            sections([[point + largeur*x*rayon*taille + longueur*y*rayon*taille + n*h*rayon
                       for x,y in contour] for taille,h in [(1,-.10),(.52,.50)]],
                     hasard.choice(["322c26","4a392a","54483a"]))
        else:
            # La couenne dorée borde la chair rose et son fin ruban de gras.
            rayon = calibre*hasard.uniform(.026,.037)
            contour = [(-1,-.60),(.80,-.65),(1,-.39),(.96,.62),(-.83,.63),(-1,.40)]
            debut = len(teintes)
            sections([[point + largeur*x*rayon*taille + longueur*y*rayon*taille + n*h*rayon
                       for x,y in contour] for taille,h in [(.94,-.13),(1,.40),(.82,.71)]],
                     "ab5a38")
            # Les faces biseautées marquent la couenne au bord du morceau.
            teintes[debut:debut+6] = ["a45933"]*6
            teintes[debut+6:debut+12] = ["d88955"]*6
            teintes[debut+12:debut+18] = ["e78882","df777a","e98c87","f6cbaa","d97972","d07a65"]



def profondeur_visage(x,z):
    return .184*math.sqrt(max(.01, 1-(x/.224)**2-((z-.184)/.225)**2))


def tete():
    ovale(PEAU, (0,0,.184), (.224,.184,.225), 28, 14)
    for s in (-1,1):
        ovale(PEAU, (s*.212,.006,.173), (.048,.039,.065))
        ovale(POMMETTE, (s*.242,.027,.174), (.017,.022,.037), 12, 6)
        ovale(CREME, (s*.078,.156,.211+s*.006), (.063,.029,.056))
        ovale("663b26", (s*.066,.181,.212+s*.006), (.029,.009,.034), 14)
        ovale(ENCRE, (s*.064,.187,.213+s*.006), (.018,.007,.024), 12)
        ovale("fffaf1", (s*.064-.007,.193,.227+s*.006), (.007,.004,.008), 10, 5)
        sourcil = []
        for x,z,r in [(.021,.248,.007),(.042,.251,.017),(.080,.269,.019),
                      (.106,.273,.015),(.135,.261,.008),(.149,.251,.002)]:
            z += s*.010
            sourcil.append((s*x,profondeur_visage(x,z)+.010,z,r))
        cordon(ENCRE, sourcil)
    # Large nez arrondi, en avant des yeux, et sourire retroussé sur la joue gauche.
    ovale(POMMETTE, (.003,.192,.172), (.062,.061,.052), 20, 10)
    for s in (-1,1):
        ovale("cc7349", (.004+s*.035,.234,.153), (.012,.005,.006), 10, 5)
    for couleur, bas, haut, relief in [(ENCRE,0,1,.005),(CREME,.51,.89,.008)]:
        lignes = []
        for i in range(23):
            t = -1 + 2*i/22
            x = .113*t
            ouverture = (1-t*t)*.058+.0006
            z = .077+.042*t*t+.013*t
            lignes.append([(x,profondeur_visage(x,z+h*ouverture)+relief,z+h*ouverture)
                           for h in (bas,haut)])
        # Bande plaquée sur la joue pour éviter les intersections vues de profil.
        debut = len(sommets)
        for ligne in lignes:
            sommets.extend(ligne)
            teintes.extend([couleur,couleur])
        for k in range(len(lignes)-1):
            a = debut+k*2
            faces.append((a,a+1,a+3,a+2))
            surfaces.append(0)
    # Nappe continue : son bord suit le front, puis descend en gouttes vers la nuque.
    anneaux = []
    for fraction, surplus in [(0.01,.003),(.25,.008),(.5,.010),(.76,.011),
                              (.93,.012),(.98,.013),(1,.006),(1.004,-.002)]:
        anneau = []
        for i in range(72):
            a = i*math.tau/72
            limite = 1.03+.49*(1-math.cos(a))
            for angle, longueur, largeur in [(-1.07,.75,.19),(-.39,.21,.15),(.29,.26,.18),
                                              (1.11,.63,.17),(2.38,.35,.19),(-2.87,.35,.20)]:
                d = math.atan2(math.sin(a-angle),math.cos(a-angle))
                limite += longueur*math.exp(-(d/largeur)**2)
            v = fraction*limite
            anneau.append(((.224+surplus)*math.sin(v)*math.sin(a),
                           (.184+surplus)*math.sin(v)*math.cos(a),
                           .184+(.225+surplus)*math.cos(v)))
        anneaux.append(anneau)
    debut = len(teintes)
    sections(anneaux, GLACAGE)
    # La nappe de crème laisse davantage voir le jaune sur le dessus.
    for j in range(5):
        for i in range(72):
            t = min(1, max(0, j/4 + .12*math.sin(3*i*math.tau/72+j*.7)))
            teintes[debut+j*72+i] = "".join(f"{round(a+(b-a)*t):02x}"
                for a,b in zip((223,199,146),(255,241,199)))
    garnir(anneaux[2:6], (0,0,.184), 55, 24, 42)
    for angle, hauteur, fin in [(-1.06,.235,.113),(1.10,.218,.120),
                                (2.38,.184,.078),(-2.87,.151,.059)]:
        filet = []
        for t,rayon in [(0,.007),(.24,.016),(.64,.013),(.83,.015),(.93,.014),(1,.004)]:
            z = hauteur+(fin-hauteur)*t
            a = angle-.10*t
            latitude = math.sqrt(1-((z-.184)/.225)**2)
            filet.append(((.224*latitude+.004)*math.sin(a),
                          (.184*latitude+.004)*math.cos(a),z,rayon))
        cordon(GLACAGE,filet,10)
    # Trois mèches, chacune amincie et rabattue dans le vent.
    for x,y,z,taille in [(-.095,-.012,.340,.88),(.018,.033,.357,1.08),(.101,-.056,.340,.77)]:
        fuseau(CHEVEUX, [(x+dx*taille,y+dy*taille,z+dz*taille,rx*taille,ry*taille)
               for dx,dy,dz,rx,ry in [(0,0,0,.079,.086),(.004,-.008,.034,.074,.081),
                                       (.019,-.030,.068,.061,.065),(.042,-.059,.089,.044,.049),
                                       (.068,-.097,.104,.026,.031),(.096,-.136,.103,.013,.015),(.108,-.153,.093,.003,.004)]], 18)

    # Une mèche balayée sur la tempe relie le toupet à la chevelure sous la crème.
    anneaux = []
    for latitude, angle, demi_largeur in [(.21,.60,.25),(.42,.55,.37),(.64,.62,.34),
                                           (.82,.73,.27),(1.02,.86,.19),(1.26,.94,.04)]:
        anneau = []
        for i in range(10):
            phase = i*math.tau/10
            a = angle+demi_largeur*math.cos(phase)
            relief = .009+.011*math.sin(phase)
            anneau.append(((.224+relief)*math.sin(latitude)*math.sin(a),
                           (.184+relief)*math.sin(latitude)*math.cos(a),
                           .184+(.225+relief)*math.cos(latitude)))
        anneaux.append(anneau)
    sections(anneaux, CHEVEUX)


def buste():
    anneaux = fuseau(SAUCE, [(0,0,z,rx,ry) for z,rx,ry in [
        (-.015,.100,.081),(.01,.151,.117),(.075,.188,.139),(.17,.199,.143),
        (.265,.198,.137),(.330,.184,.119),(.377,.107,.081),(.398,.073,.064)]])
    garnir(anneaux[1:-1], (0,0,.18), 52, 30, 64)
    ovale(PEAU, (0,0,.395), (.088,.077,.093))
    # Coulures épaisses descendant des clavicules et des omoplates.
    for x,y,z,longueur in [(-.070,.11,.327,.105),(.109,.103,.313,.064),
                            (.045,-.121,.310,.132),(-.121,-.1,.294,.070)]:
        s = 1 if y>0 else -1
        cordon(GLACAGE, [(x-.017,y-s*.038,z+.022,.011),(x-.008,y-s*.014,z+.017,.024),(x,y,z,.020),
                          (x+.008,y+s*.012,z-longueur*.5,.014),
                          (x+.009,y+s*.012,z-longueur,.011),
                          (x+.009,y+s*.012,z-longueur-.008,.003)])

    # Deux brins de spaghetti épousent la clavicule et retombent sur la poitrine.
    for dx in (0,.018):
        cordon(SPAGHETTI, [(x+dx,y,z,r) for x,y,z,r in [
            (-.157,-.069,.329,.004),(-.158,-.037,.354,.007),(-.151,.009,.358,.0075),
            (-.153,.060,.341,.0075),(-.135,.095,.314,.0075),(-.121,.111,.286,.007),
            (-.120,.121,.254,.0065),(-.109,.123,.241,.006),(-.10,.125,.240,.003)]], 7)


def main(s, y, z, ouverte):
    x = s*(.230 if ouverte else .145)
    ovale(PEAU, (x,y,z), (.046,.061 if ouverte else .043,.028 if ouverte else .037))
    for i in range(4):
        dx = (i-1.5)*.021
        ovale(PEAU, (x+dx,y+.035,z-.009), (.013,.041-abs(dx)*.45 if ouverte else .020,.016), 9, 5)
    ovale(PEAU, (x-s*.037,y+.006,z+.002), (.021,.033,.021), 12, 6)


def corps(glisse):
    buste()
    if glisse:
        # Bassin en arrière et poitrine relevée, face ventrale au ras du sol.
        sommets[:] = [(x,z-.14,.154-y+.13*z) for x,y,z in sommets]
    for s in (-1,1):
        if glisse:
            epaule = (s*.161,.182,.205)
            bras = [(*epaule,.068),(s*.232,.277,.150,.064),(s*.268,.379,.087,.047),
                    (s*.266,.471,.075,.052),(s*.234,.601,.062,.032)]
            pied_y, pied_z = -.702+s*.052,.103+(s+1)*.040
            jambe = [(s*.091,-.086,.164,.081),(s*.128,-.225,.148,.085),
                     (s*.158,-.401,.109,.059),(s*.179,-.505,.125,.061),
                     (s*.199,pied_y,pied_z,.033)]
            main(s,.636,.064,True)
            ovale(GLACAGE,(s*.201,pied_y-.037,pied_z+.030),(.048,.080,.045))
        else:
            epaule = (s*.152,.005,.309)
            bras = [(*epaule,.066),(s*.213,.044,.270,.067),(s*.235,.108,.188,.044),
                    (s*.219,.167,.178,.050),(s*.155,.277,.209,.029)]
            jambe = [(s*.1,.01,.041,.071),(s*.146,.161,.102,.066),(s*.154,.310,.013,.043)]
            main(s,.302,.211,False)
        calotte = ovale(GLACAGE,epaule,(.078,.076,.073))
        garnir(calotte[3:], epaule, 2, 4, 97+s, .83)
        debut_bras = len(teintes)
        manche = cordon(SAUCE,bras,14)
        # La sauce s'amincit au coude ; les mains et une partie de l'avant-bras sont visibles.
        for j in range(len(bras)-2,len(bras)):
            teintes[debut_bras+j*14:debut_bras+(j+1)*14] = [PEAU]*14
        garnir(manche[1:], bras[2][:3], 3, 5, 151+s, .76)
        cordon(JAUNE,jambe,14)


def enregistrer(nom):
    maillage = bpy.data.meshes.new(nom)
    maillage.from_pydata(sommets, [], faces)
    couleurs = maillage.color_attributes.new(name="Teintes", type="BYTE_COLOR", domain="POINT")
    largeur, hauteur = marbrures.size
    for p,teinte,sommet in zip(couleurs.data,teintes,sommets):
        rgb = [int(teinte[k:k+2],16)/255 for k in (0,2,4)]
        if teinte in (SAUCE, GLACAGE, JAUNE):
            # Cuire les nuances du pinceau dans les sommets évite une texture en course.
            x,y,z = sommet
            u,v = (x*1.6+y*.6+.5)%1, (z*1.8-y*.7+.4)%1
            indice = 4*(int(v*hauteur)*largeur+int(u*largeur))
            rgb = [.80*c+.20*nuance for c,nuance in zip(rgb,pixels[indice:indice+3])]
        # Le moteur de compatibilité lit les couleurs de sommets en espace écran.
        p.color = (*rgb,1)
    for mat in materiaux:
        maillage.materials.append(mat)
    for face, surface in zip(maillage.polygons, surfaces):
        face.material_index = surface
        face.use_smooth = True
    bm = bmesh.new()
    bm.from_mesh(maillage)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(maillage)
    bm.free()
    objet = bpy.data.objects.new(nom,maillage)
    bpy.context.collection.objects.link(objet)
    maillage.calc_loop_triangles()
    print(nom, len(maillage.loop_triangles), "triangles", flush=True)
    exporter(DESTINATION/(nom+".glb"), [objet])
    for liste in (sommets,faces,teintes,surfaces):
        liste.clear()


DESTINATION.mkdir(parents=True, exist_ok=True)
materiaux = []
for nom, rugosite in [("Visage",.68),("Sauce laquée",.24)]:
    mat = bpy.data.materials.new(nom)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = rugosite
    attribut = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    attribut.layer_name = "Teintes"
    mat.node_tree.links.new(attribut.outputs["Color"],shader.inputs["Base Color"])
    materiaux.append(mat)
tete()
enregistrer("tete")
corps(False)
enregistrer("assis")
corps(True)
enregistrer("glissade")
