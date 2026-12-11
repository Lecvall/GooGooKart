"""Depuis la racine : /snap/bin/blender -b --python outils/blender/toits/construire.py"""
import bpy
import math
import random
import sys
from pathlib import Path
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from faces_coplanaires import nettoyer

racine = Path(__file__).resolve().parents[3] / "goo-goo-kart"
random.seed(77)
bpy.ops.wm.read_factory_settings(use_empty=True)
sommets, faces, indices, materiaux = [], [], [], {}
palette = {
    "acier": "373951", "ombre": "23243e", "cadre": "655472", "beton": "625c79",
    "chaussée": "777382", "dalle": "746e87", "ardoise": "676781", "clair": "8b879a", "or": "ffbc55",
    "ville": "303365", "tour": "444074", "nuit": "272c55",
    "rose": "ff3fd8", "cyan": "3ff3ff", "ambre": "ffb94b", "violet": "ae56e9",
    "galva": "c1b6ca", "peinture_lilas": "9e81aa", "cuivre": "b77c67", "tube": "8742b0", "ecran_rose": "fa50dd", "ecran_cyan": "32e9f4", "blanc": "d6fbff", "bleu": "2c9edb",
}
lumieres = {"ecran_rose","ecran_cyan","rose","cyan","ambre","violet","blanc","bleu"}
for nom, hexadec in palette.items():
    c = [((int(hexadec[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4)] + [1]
    m = bpy.data.materials.new(nom)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = c
    p.inputs["Roughness"].default_value = .54
    if nom in lumieres:
        p.inputs["Emission Color"].default_value = c
        p.inputs["Emission Strength"].default_value = 2.2
    materiaux[nom] = m

def face(points, mat):
    depart = len(sommets)
    sommets.extend((x,-z,y) for x,y,z in points)
    faces.append(tuple(range(depart,len(sommets))))
    indices.append(list(palette).index(mat))

def surface(contour, hauteur, mat):
    face([(x, hauteur(x, z), z) for x, z in reversed(contour)], mat)

def prisme(contour, hauteur, epaisseur, mat, *, dessus=None, fond=True, bouts=True):
    haut = [(x,hauteur(x,z),z) for x,z in contour]
    bas = [(x,y-epaisseur,z) for x,y,z in haut]
    face(haut[::-1],dessus or mat)
    if fond:
        face(bas,mat)
    for i in range(len(haut)):
        if bouts or i not in (0, 2):
            j = (i+1)%len(haut)
            face([haut[i],haut[j],bas[j],bas[i]],mat)

def rect(x,z,l,p,biseau=0,angle=0):
    a,b = l/2,p/2
    pts = [(-a,-b),(a,-b),(a,b),(-a,b)] if not biseau else [
        (-a+biseau,-b),(a-biseau,-b),(a,-b+biseau),(a,b-biseau),
        (a-biseau,b),(-a+biseau,b),(-a,b-biseau),(-a,-b+biseau)]
    return [(x+u*math.cos(angle)-v*math.sin(angle),z+u*math.sin(angle)+v*math.cos(angle)) for u,v in pts]

def boite(x,y,z,l,h,p,mat,biseau=0,angle=0,*,fond=True):
    prisme(rect(x,z,l,p,biseau,angle),lambda x,z:y+h/2,h,mat,fond=fond)

def disque(x,y,z,r,h,mat,n=16):
    prisme([(x+r*math.cos(i*math.tau/n),z+r*math.sin(i*math.tau/n)) for i in range(n)],lambda x,z:y,h,mat)

# Les mêmes profils produisent le décor et les collisions convexes.
formes = []
def solide(nom,contour,altitude,epaisseur,mat, *, dessus=None, retrait=0, fond=True, bouts=True, contour_visuel=None):
    prisme(contour_visuel or contour,lambda x,z:altitude(x,z)-retrait,epaisseur-retrait,mat,
           dessus=dessus,fond=fond,bouts=bouts)
    points = [(x,altitude(x,z)-d,z) for d in (0,epaisseur) for x,z in contour]
    formes.append((nom,points))

# Deux surfaces par lot regroupent surfaces peintes et néons ; la chaussée
# garde sa surface pour le shader de dalles. Les couleurs sont portées par sommet.
def peinture(nom):
    mat = bpy.data.materials.new(nom)
    mat.use_nodes = True
    noeud = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    noeud.layer_name = "Palette"
    surface = mat.node_tree.nodes.get("Principled BSDF")
    mat.node_tree.links.new(noeud.outputs["Color"],surface.inputs["Base Color"])
    return mat
finition = [peinture("Peinture"),peinture("Neons"),materiaux["chaussée"]]
def boite_solide(nom,x,y,z,l,h,p,mat,biseau=0,*,fond=True):
    solide(nom,rect(x,z,l,p,biseau),lambda u,v:y+h/2,h,mat,fond=fond)

def exporte(nom):
    nettoyer(sommets, faces, indices)
    mesh = bpy.data.meshes.new(nom)
    mesh.from_pydata(sommets,[],faces)
    for m in finition: mesh.materials.append(m)
    couleurs = mesh.color_attributes.new(name="Palette",type="BYTE_COLOR",domain="CORNER")
    for poly,idx in zip(mesh.polygons,indices):
        teinte = list(palette)[idx]
        poly.material_index = 2 if teinte=="chaussée" else int(teinte in lumieres)
        rgb = tuple(int(palette[teinte][i:i+2],16)/255 for i in (0,2,4))
        for boucle in poly.loop_indices:
            couleurs.data[boucle].color_srgb = (*rgb,1)
    obj=bpy.data.objects.new(nom,mesh)
    bpy.context.collection.objects.link(obj)
    sommets.clear(); faces.clear(); indices.clear()

def segment(x,z,X,Z,y,l,h,mat):
    boite((x+X)/2,y,(z+Z)/2,math.hypot(X-x,Z-z),h,l,mat,angle=math.atan2(Z-z,X-x))

def garde(x,z,X,Z,y,couleur):
    longueur=math.hypot(X-x,Z-z)
    angle=math.atan2(Z-z,X-x)
    if longueur<.3:return
    solide("Garde",rect((x+X)/2,(z+Z)/2,longueur,1.14,angle=angle),lambda u,v:y+1.52,1.52,"acier",fond=False)
    # Rentre les bouts des liserés sous les poteaux aux raccords.
    dx,dz=(X-x)/longueur,(Z-z)/longueur
    segment(x+dx*.04,z+dz*.04,X-dx*.04,Z-dz*.04,y+.80,1.22,1.08,couleur)
    segment(x+dx*.04,z+dz*.04,X-dx*.04,Z-dz*.04,y+1.38,1.31,.14,"cadre")
    n=math.ceil(longueur/6)
    for i in range(n+1):
        t=i/n
        Xp,Zp=x+(X-x)*t,z+(Z-z)*t
        boite(Xp,y+.81,Zp,1.25,1.62,1.25,"cadre",.12,fond=False)
        boite(Xp,y+1.74,Zp,1.28,.32,1.28,"cyan",.16)

# Deux couloirs de saut relient les terrasses nord, un par sens de circulation
# (on roule à droite). Chacun a son tremplin ; en face, une ouverture plus large
# laisse se poser 3,40 m plus bas, après 4 m de vide.
COULOIRS = {-1: -21.6, 1: -31.4}
LEVRE, PIED, MONTEE, DEMI_TREMPLIN, DEMI_RECEPTION = -2, 8.5, 3.4, 4, 4.8

def toiture(x,z,l,p,y,arriere):
    chanfrein = 2 if arriere else 5
    contour=rect(x,z,l,p,chanfrein)
    solide("Toiture",contour,lambda u,v:y,1.4,"beton",dessus="chaussée")
    solide("Facade",rect(x,z,l-.65,p-.65,chanfrein),lambda u,v:y-1.,42,"acier")
    # Bandes d'avertissement au pied des garde-corps.
    for i,(a,b) in enumerate(contour):
        c,d=contour[(i+1)%8]
        longueur=math.hypot(c-a,d-b)
        dx,dz=(c-a)/longueur,(d-b)/longueur
        def bord(t,retrait):
            return a+dx*t-dz*retrait,b+dz*t+dx*retrait
        for t in range(1,int(longueur)-2,3):
            pts=[bord(t,.79),bord(t+1,.79),bord(t+1.58,1.68),bord(t+.58,1.68)]
            surface(pts,lambda u,v:y+.035,"or")
            pts=[bord(t+1,.79),bord(t+3,.79),bord(t+3.58,1.68),bord(t+1.58,1.68)]
            surface(pts,lambda u,v:y+.035,"ombre")
        segment(a,b,c,d,y-.6,.58,.41,"rose")
        segment(a,b,c,d,y-1.22,.48,.18,"cyan")
        for t in range(int(math.hypot(c-a,d-b)/4)):
            f=(t+.5)/max(1,int(math.hypot(c-a,d-b)/4))
            for etage in range(6 if arriere else 0):
                longueur=math.hypot(c-a,d-b)
                dx,dz=(c-a)/longueur,(d-b)/longueur
                u,v=a+(c-a)*f+dz*.04,b+(d-b)*f-dx*.04
                h=y-2.6-etage*5
                face([(u-dx*.72,h,v-dz*.53),(u+dx*.72,h,v+dz*.53),
                      (u+dx*.72,h-2.25,v+dz*.53),(u-dx*.72,h-2.25,v-dz*.53)],
                     random.choice(["cyan","rose","violet","bleu"]))
    # Laisse uniquement les ouvertures qui débouchent sur un tablier.
    for i, (a, b) in enumerate(contour):
        c, d = contour[(i + 1) % len(contour)]
        if (arriere and i == 4) or (not arriere and i == 0):
            ouvertures = [(x-5.8, x+5.8)] if arriere else [(-25.8, -14.2), (14.2, 25.8)]
            gauche, droite = sorted((a, c))
            for debut, fin in ouvertures:
                garde(gauche, b, debut, b, y, "rose")
                gauche = fin
            garde(gauche, b, droite, b, y, "rose")
        elif arriere and i == (2 if x < 0 else 6):
            cote = 1 if x > 0 else -1
            debut, fin = sorted((b, d))
            for centre, demi in sorted([(COULOIRS[cote], DEMI_TREMPLIN), (COULOIRS[-cote], DEMI_RECEPTION)]):
                garde(a, debut, a, centre-demi, y, "rose")
                debut = centre+demi
            garde(a, debut, a, fin, y, "rose")
        else:
            garde(a, b, c, d, y, "rose")

toiture(0,21.5,96,35,0,False)
for s in [-1,1]:
    toiture(s*27,-26.5,42,25,4,True)

    def centre(z):
        return s*(20+(4-z)*7/18)

    def pente(x,z):
        return (4-z)*4/18

    def bande(u,v):
        return [(centre(-14)+u,-14),(centre(-14)+v,-14),
                (centre(4)+v,4),(centre(4)+u,4)]

    solide("Passerelle",bande(-5.8,5.8),pente,.65,"ardoise",bouts=False)
    for u,v in [(-5.8,-5.15),(5.15,5.8)]:
        solide("Garde",bande(u,v),lambda x,z:pente(x,z)+1.55,1.58,"acier",
               contour_visuel=bande(u-.035,v+.035),fond=False)
        surface(bande(u-.035,v+.035),lambda x,z:pente(x,z)+1.585,"cyan")
    # On monte par l'est et on redescend vers la plateforme principale par l'ouest.
    for z in range(-12,3,3):
        x=centre(z)
        pts=[(x+s*u,z+.35+s*v) for u,v in [(-2,.45),(0,-1.2),(2,.45),(2,1.2),(0,-.35),(-2,1.2)]]
        surface(pts,lambda x,z:pente(x,z)+.035,"cyan")

    # Tremplin en porte-à-faux. La pente part avant les bandes de danger.
    zc = COULOIRS[s]

    def elan(x,z):
        return 4+(PIED-s*x)*MONTEE/(PIED-LEVRE)

    def troncon(a,b,u,v):
        return rect(s*(a+b)/2,zc+(u+v)/2,b-a,v-u)

    solide("Tremplin",troncon(LEVRE,PIED,-DEMI_TREMPLIN,DEMI_TREMPLIN),elan,.8,"acier",dessus="ardoise")
    for u,v in [(-DEMI_TREMPLIN,-DEMI_TREMPLIN+.65),(DEMI_TREMPLIN-.65,DEMI_TREMPLIN)]:
        solide("Garde",troncon(LEVRE,6.6,u,v),lambda x,z:elan(x,z)+1.1,1.13,"acier",
               contour_visuel=troncon(LEVRE-.035,6.6,u-.035,v+.035),fond=False)
        surface(troncon(LEVRE-.035,6.6,u-.035,v+.035),lambda x,z:elan(x,z)+1.135,"rose")
    for u in [-2.9,2.9]:
        prisme(troncon(-.4,6.4,u-.35,u+.35),lambda x,z:6.15-(s*x+.4)*.97,.6,"cadre")
    surface(troncon(LEVRE+.05,LEVRE+.55,-3.3,3.3),lambda x,z:elan(x,z)+.035,"ambre")
    for x,hauteur,mat in [(s*d,elan,"ambre") for d in (6.9,4.6,2.3,0)]+[(s*d,lambda x,z:4,"clair") for d in (18,15,12)]:
        pts=[(-2,.8),(0,-.85),(2,.8),(2,1.55),(0,0),(-2,1.55)]
        surface([(x+s*v,zc-s*u) for u,v in pts],lambda x,z:hauteur(x,z)+.035,mat)
exporte("Terrasses")

def ventilation(x,y,z,l):
    boite(x+.34,y+.056,z+.27,l+.58,.028,3.98,"acier",.52)
    solide("Ventilation",rect(x,z,l+.14,3.46,.35),lambda u,v:y+2.13,2.13,"peinture_lilas",retrait=.39,fond=False)
    boite(x,y+1.92,z,l+.22,.22,3.54,"galva",.35)
    boite(x,y+1.765,z,l+.19,.13,3.52,"cyan",.31)
    for dx in [-l/4,l/4]:
        disque(x+dx,y+2.03,z,1.34,.14,"acier")
        disque(x+dx,y+2.205,z,1.19,.05,"ombre")
        for i in range(5):
            a=i*math.tau/5
            boite(x+dx+.54*math.cos(a),y+2.265,z+.54*math.sin(a),1.08,.045,.34,"clair",.10,a+.35)
        disque(x+dx,y+2.32,z,.19,.09,"acier",10)
    for i in range(6):
        for cote in [-1,1]:
            boite(x,y+.35+i*.21,z+cote*1.69,l-.9,.08,.07,"ombre")
            boite(x+cote*(l/2+.02),y+.35+i*.21,z,.07,.08,2.4,"acier")
    for s in [-1,1]:
        boite(x+s*(l/2-.28),y+.92,z+1.66,.14,1.18,.15,"cyan")

# Les pièces répétées sont exportées une fois à l'origine. Godot les regroupe
# par modèle en MultiMesh. Les collisions utilisent exactement les mêmes poses.
series = {}
def repeter(nom,positions,modeliser):
    debut=len(formes)
    modeliser()
    modele=formes[debut:]
    del formes[debut:]
    for X,Y,Z in positions:
        for etiquette,points in modele:
            formes.append((etiquette,[(x+X,y+Y,z+Z) for x,y,z in points]))
    series[nom]=positions
    exporte(nom)

def edicule():
    solide("Edicule",rect(0,0,8.0,4.9,.39),lambda x,z:4.74,4.74,"peinture_lilas",retrait=.38,fond=False)
    boite(0,4.55,0,8.0,.38,4.9,"galva",.39)
    boite(0,4.31,0,8.08,.14,4.98,"cyan",.32)
    boite(-1.35,1.49,2.30,1.98,2.98,.19,"ombre",.06)
    boite(-1.35,1.47,2.51,1.62,2.67,.13,"ardoise",.05)
    boite(-1.35,2.09,2.62,1.16,.63,.07,"cyan")
    boite(-.78,1.2,2.64,.24,.12,.08,"or")
    for j in range(7):
        boite(1.59,1.44+j*.19,2.44,2.60,.11,.14,"acier")
    for dx in [-2.4,2.4]:
        boite(dx,4.87,0,1.15,.42,2.6,"acier",.12)

def citerne():
    # Un socle ferme l’espace entre les quatre pieds.
    for x in [-1.60,1.60]:
        for z in [-1.60,1.60]:
            boite(x,.92,z,.70,1.84,.70,"acier",.09)
            boite(x,.14,z,1.05,.26,1.05,"cadre",.12)
    boite_solide("SocleCuve",0,.85,0,3.96,1.7,3.96,"cadre",.42,fond=False)
    disque(0,1.85,0,2.63,.40,"ombre",20)
    contour=[(2.69*math.cos(i*math.tau/20),2.69*math.sin(i*math.tau/20)) for i in range(20)]
    solide("Reservoir",contour,lambda x,z:7.02,5.55,"cuivre",retrait=.08)
    for h in [1.95,3.55,5.18,6.51]:
        disque(0,h,0,2.75,.13,"galva",20)
    disque(0,6.70,0,2.75,.18,"cyan",20)
    disque(0,6.85,0,2.51,.19,"acier",20)
    disque(0,7.08,0,.81,.19,"clair",16)
    for x in [-.45,.45]:
        boite(x,4.05,2.64,.11,4.76,.14,"clair")
    for i in range(9):
        boite(0,1.99+i*.52,2.67,.92,.09,.16,"or")

repeter("Climatiseurs",[(-16,0,11),(16,0,25)],lambda:ventilation(0,0,0,8))
repeter("Escaliers",[(34.5,0,11),(-34.5,0,25)],edicule)
repeter("Citernes",[(-34.5,0,11),(34.5,0,25)],citerne)
for x in [-43,43]:
    ventilation(x,4,-23,5)

# Caisses cerclées de métal et évents à lamelles sur le passage est.
for x,y,z in [(14.35,0,11),(17.65,0,11),(16,2.62,11)]:
    boite_solide("Caisse",x,y+1.31,z,3.23,2.62,3.20,"cuivre",.10,fond=y > 0)
    for dx in [-1.12,1.12]:
        boite(x+dx,y+1.33,z,.20,2.69,3.30,"or",.06)
    for h in [.25,2.35]:
        boite(x,y+h,z,3.31,.20,3.28,"acier",.10)
    boite(x,y+1.33,z+1.635,.96,.58,.035,"clair")

# Deux gros conduits sur selles constituent un couvert bas près du bord sud.
for z in [24.1,25.9]:
    x=-16
    for i in range(14):
        a,b=i*math.tau/14,(i+1)*math.tau/14
        def rive(X,t):
            return (X,1.13+.84*math.sin(t),z+.84*math.cos(t))
        face([rive(x-4,a),rive(x-4,b),rive(x+4,b),rive(x+4,a)],"tube")
    for X in [x-4,x-2,x+2,x+4]:
        boite(X,1.04,z,.36,1.80,1.78,"cadre",.15)
    for X in [x-4,x+4]:
        boite(X,1.13,z,.44,1.46,1.44,"violet",.19)
    formes.append(("TuyauBas",[(u,h,v) for h in (.18,2.0) for u,v in rect(x,z,8.45,1.78,.18)]))

# Marquage au sol : hachures de service, plaques et regards affleurants.
for x,_,z in series["Escaliers"]:
    for cote in [-1,1]:
        for i in range(9):
            X=x-4.4+i*1.03
            Z=z+cote*3.1
            surface([(X,Z-.34),(X+.48,Z-.34),(X+.86,Z+.34),(X+.38,Z+.34)],lambda u,v:.035,"or")
            surface([(X+.48,Z-.34),(X+1.03,Z-.34),(X+1.41,Z+.34),(X+.86,Z+.34)],lambda u,v:.035,"ombre")
        surface(rect(x+cote*4.85,z,.23,5.48),lambda u,v:.035,"or")
for x,z in [(-30,33),(28,29),(1,36),(-3,13)]:
    boite(x,.039,z,3.3,.033,2.2,"cadre",.15)
    for i in range(8):
        surface(rect(x-1.24+i*.355,z,.18,1.64),lambda u,v:.088,"ombre")
    for dx in [-1.45,1.45]:
        for dz in [-.88,.88]:
            disque(x+dx,.101,z+dz,.09,.02,"clair",6)
for s in [-1,1]:
    for z in [6,9,12]:
        x=s*(20-(z-4)*.26)
        pts=[(x+s*u,z+.245+s*v) for u,v in [(-1.4,.305),(0,-.785),(1.4,.305),(1.4,.785),(0,-.305),(-1.4,.785)]]
        surface(pts,lambda u,v:.035,"clair")

# Panneaux publicitaires à cartouche lumineux, satellites et logotypes.
for s,col in [(-1,"cyan"),(1,"rose")]:
    x,z=s*27,-36
    for dx in [-4.6,4.6]:
        solide("Pied",rect(x+dx,z,.8,1.35),lambda u,v:10.4,6.4,"acier")
    solide("Enseigne", rect(x,z+.20,18,2.40,.25),lambda u,v:16.5,8.2,"ombre")
    for profondeur, largeur, hauteur, biseau, mat in [
        (1.435,17.55,7.9,.25,col), (1.47,16.95,7.3,.16,"acier"),
        (1.505,16.28,6.65,.18,"ecran_"+col),
    ]:
        face([(u,v,z+profondeur) for u,v in rect(x,12.4,largeur,hauteur,biseau)],mat)

# Réflecteur parabolique sur le pignon est, incliné vers le ciel.
origine = Vector((47,6.8,-19))
axe = Vector((-.58,.75,.32)).normalized()
u = axe.cross(Vector((0,1,0))).normalized()
v = axe.cross(u)
solide("Parabole",rect(47,-19,.8,.8),lambda x,z:9.2,5.2,"acier")
for i in range(24):
    a,b=i*math.tau/24,(i+1)*math.tau/24
    def point(r,t):
        return origine + r*(u*math.cos(t)+v*math.sin(t))+axe*(r*r*.18)
    face([origine,point(1,a),point(1,b)],"clair")
    face([point(1,a),point(2.2,a),point(2.2,b),point(1,b)],"beton")
    face([point(2.2,a),point(2.25,a),point(2.25,b),point(2.2,b)],"cyan")
    face([origine+axe*.85,point(2.2,b),point(2.2,a)],"cadre")
# Enveloppe de la coupole pour les tirs et le rayon de poursuite.
formes.append(("Coupole",[origine-axe*.25]+[point(2.25,i*math.tau/16) for i in range(16)]))
# La chaussée et ses files de phares donnent une échelle au vide.
boite(0,-43,0,180,.5,180,"nuit")
for i in range(-18,19):
    for x in [-4,4]:
        boite(x,-42.69,i*4,.32,.12,1.25,"ambre" if x<0 else "blanc")
# Tuyauterie apparente en façade, coudes et colliers sous les corniches.
for X,Z,L,Y in [(0,39,76,0),(-27,-14,34,4),(27,-14,34,4)]:
    for s in [-1,1]:
        x=X+s*L*.36
        boite_solide("Conduit",x,Y-2.2,Z+.47,6.6,.64,.76,"cadre",.27)
        boite_solide("Conduit",x+s*3.1,Y-5.3,Z+.48,.7,6.1,.76,"cadre",.25)
        for k in [-2,0,2]:
            boite(x+k,Y-2.2,Z+.49,.18,.77,.89,"acier",.07)
        for k in [-4,-6,-8]:
            boite(x+s*3.1,Y+k,Z+.49,.81,.19,.87,"acier",.07)
# Collecteurs coudés qui émergent du pan coupé sud-ouest.
def collecteur(trajet,rayon,mat):
    dernier = None
    for i,centre in enumerate(trajet):
        tangente = (trajet[min(i+1,len(trajet)-1)]-trajet[max(i-1,0)]).normalized()
        droite = tangente.cross(Vector((1,0,0))).normalized()
        haut = tangente.cross(droite)
        anneau = [centre+rayon*(droite*math.cos(j*math.tau/12)+haut*math.sin(j*math.tau/12)) for j in range(12)]
        if dernier:
            for j in range(12):
                k=(j+1)%12
                face([dernier[j],dernier[k],anneau[k],anneau[j]],mat)
        dernier=anneau
for offset in [-1,1]:
    base=Vector((-47+offset,.63,35+offset))
    trajet=[base+Vector(v) for v in [(1,0,-1),(-.7,0,.7),(-1.3,-.24,1.3),(-1.6,-.85,1.6),(-1.6,-6,1.6)]]
    collecteur(trajet,.58,"tube")
    for j,(a,b) in enumerate(zip(trajet,trajet[1:])):
        # Boîte convexe enveloppant les deux anneaux du segment.
        bas = min(a.y,b.y)-.56
        haut = max(a.y,b.y)+.56
        pts = [(u,h,v) for h in (bas,haut) for u,v in rect((a.x+b.x)/2,(a.z+b.z)/2,
            math.hypot(b.x-a.x,b.z-a.z)+1.12,1.12,angle=math.atan2(b.z-a.z,b.x-a.x))]
        formes.append(("Coude",pts))
    for h in [-2.8,-4.8]:
        disque(base.x-1.6,base.y+h,base.z+1.6,.68,.22,"cadre",12)
# Balises et antennes hors de la surface roulante.
for x in [-47,47]:
    solide("Mat",rect(x,-33,1.,1.),lambda u,v:10.85,6.85,"acier")
    formes.append(("Rateau",[(u,h,v) for h in (7.4,9.85) for u,v in rect(x,-33,2.4,.52)]))
    disque(x,4.7,-33,.62,1.3,"acier")
    disque(x,10.6,-33,.15,6,"cadre",10)
    for h in [7.6,8.7,9.6]:
        boite(x,h,-33,2.3-(h-7)*.4,.09,.13,"clair")
    disque(x,10.895,-33,.23,.3,"rose",10)
exporte("Equipements")

# Une couronne de tours étagées et leurs fenêtres, visible depuis chaque toit.
for i in range(83):
    a=i*math.tau/83+random.uniform(-.021,.021)
    rayon=random.uniform(100,205)
    x,z=rayon*math.cos(a),rayon*math.sin(a)
    y=random.uniform(-10,32)+(rayon-70)*.13
    l,p=random.uniform(4.5,12),random.uniform(5,11)
    boite(x,(y-55)/2,z,l,y+55,p,random.choice(["ville","tour","nuit"]),.45,fond=False)
    boite(x,y+.985,z,l*.74,2,p*.8,"ville",.3)
    if i%5==1:
        disque(x,y+3,z,l*.51,3.8,"ville",10)
        disque(x,y+3.22,z,l*.55,.36,"rose",10)
        disque(x,y+5.25,z,l*.36,2.1,"tour",10)
        disque(x,y+5.48,z,l*.39,.3,"cyan",10)
        boite(x,y+7.5,z,.21,4.2,.21,"violet")
    if i%3==0:
        boite(x,y+2.19,z,l*.77,.32,p*.83,"violet",.25)
        boite(x,y+4.4,z,.15,4.5,.15,"acier")
        boite(x,y+6.6,z,.24,.31,.24,"rose")
    for j in range(-26,int(y)-1,3):
        for k in (-.32,0,.32):
            for axe in (0,1):
                if random.random()<.48: continue
                couleur=random.choice(["rose","bleu","violet","cyan","ambre"])
                if axe==0:
                    u,v=x+k*l,z-math.copysign(p/2+.045,z)
                    points=[(u-l*.065,j,v),(u+l*.065,j,v),(u+l*.065,j+1.2,v),(u-l*.065,j+1.2,v)]
                    if z>0: points.reverse()
                else:
                    u,v=x-math.copysign(l/2+.045,x),z+k*p
                    points=[(u,j,v-p*.065),(u,j,v+p*.065),(u,j+1.2,v+p*.065),(u,j+1.2,v-p*.065)]
                    if x<0: points.reverse()
                face(points,couleur)
exporte("Metropole")
bpy.ops.export_scene.gltf(filepath=str(racine/"assets/arenes/toits/metropole.glb"),export_format='GLB',export_yup=True,export_normals=True)

scene = ['[gd_scene format=3]',
    '[ext_resource type="PackedScene" path="res://assets/arenes/toits/metropole.glb" id="1"]',
    '[ext_resource type="Script" path="res://arenes/toits/toits.gd" id="3"]',
    '[ext_resource type="Shader" path="res://arenes/toits/nuit.gdshader" id="2"]\n'
    '[ext_resource type="Script" path="res://arenes/arbre_meme.gd" id="arbre"]',
    '[sub_resource type="ShaderMaterial" id="Atmosphere"]\nshader = ExtResource("2")',
    '[sub_resource type="Sky" id="Ciel"]\nradiance_size = 0\nsky_material = SubResource("Atmosphere")',
    '''[sub_resource type="Environment" id="Nuit"]
background_mode = 2
sky = SubResource("Ciel")
ambient_light_source = 2
ambient_light_color = Color(0.75, 0.72, 0.97, 1)
ambient_light_energy = 0.76
reflected_light_source = 1
fog_enabled = true
fog_light_color = Color(0.25, 0.19, 0.52, 1)
fog_density = 0.0026
fog_sky_affect = 0.0''']
for i,(_,pts) in enumerate(formes):
    valeurs=', '.join(f'{v:.4f}' for pt in pts for v in pt)
    scene.append(f'[sub_resource type="ConvexPolygonShape3D" id="Forme{i}"]\npoints = PackedVector3Array({valeurs})')
scene += ['[node name="ToitsDuNeon" type="Node3D"]\nscript = ExtResource("3")',
    '[node name="Ville" parent="." instance=ExtResource("1")]',
    '[node name="Ambiance" type="WorldEnvironment" parent="."]\nenvironment = SubResource("Nuit")',
    '[node name="ClairDeLune" type="DirectionalLight3D" parent="."]\nrotation_degrees = Vector3(-54, -32, 0)\nlight_color = Color(0.76, 0.85, 1, 1)\nlight_energy = 1.05',
    '[node name="Architecture" type="StaticBody3D" parent="."]']
racine_scene = next(i for i,ligne in enumerate(scene) if ligne.startswith('[node name="ToitsDuNeon"'))
for nom,positions in series.items():
    valeurs=", ".join(str(v) for position in positions for v in position)
    scene[racine_scene] += f'\nmetadata/{nom} = PackedVector3Array({valeurs})'
for i,(nom,_) in enumerate(formes):
    scene.append(f'[node name="{nom}{i}" type="CollisionShape3D" parent="Architecture"]\nshape = SubResource("Forme{i}")')
for groupe,nom,points in [
    ('points_reapparition','Depart',[(-36,4,-30),(-18,4,-20),(18,4,-30),(36,4,-20),(-25,0,8),(25,0,8),(-28,0,32),(28,0,32)]),
    ('points_cubes','Cube',[(-26,4,-29),(-29,4,-18),(26,4,-27),(23.5,2,-5),(5,0,8),(-6,0,25)]),
    ('emplacements_venerarbre','Arbre',[(-40,4,-35),(36,4,-27),(3,0,30)])]:
    for i,(x,y,z) in enumerate(points):
        h=y+(.62 if nom=='Cube' else .09)
        scene.append(f'[node name="{nom}{i+1}" type="Marker3D" parent="." groups=["{groupe}"]]\nposition = Vector3({x}, {h}, {z})\nrotation = Vector3(0, {math.atan2(x,z):.6f}, 0)')
scene.append('''[node name="ArbreMeme" type="Node3D" parent="."]
position = Vector3(9, 23.9, 114)
rotation = Vector3(0, -3.0628, 0)
scale = Vector3(2, 2, 2)
script = ExtResource("arbre")
metadata/audit_exception = "Vénérarbre de décor sur une tour au sud"''')
(racine/'arenes/toits/toits.tscn').write_text('\n\n'.join(scene)+'\n')
