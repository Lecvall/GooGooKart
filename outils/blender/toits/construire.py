"""Depuis la racine : /snap/bin/blender -b --python outils/blender/toits/construire.py"""
import bpy
import math
import random
from pathlib import Path
from mathutils import Vector

racine = Path(__file__).resolve().parents[3] / "goo-goo-kart"
ECHELLE = 1.65
random.seed(77)
bpy.ops.wm.read_factory_settings(use_empty=True)
sommets, faces, indices, materiaux = [], [], [], {}
palette = {
    "acier": "373951", "ombre": "23243e", "cadre": "655472", "beton": "625c79",
    "chaussée": "777382", "dalle": "746e87", "ardoise": "676781", "clair": "8b879a", "or": "ffbc55",
    "ville": "303365", "tour": "444074", "nuit": "272c55",
    "rose": "ff3fd8", "cyan": "3ff3ff", "ambre": "ffb94b", "violet": "ae56e9",
    "tube": "8742b0", "ecran_rose": "fa50dd", "ecran_cyan": "32e9f4", "blanc": "d6fbff", "bleu": "2c9edb",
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

def prisme(contour, hauteur, epaisseur, mat):
    haut = [(x,hauteur(x,z),z) for x,z in contour]
    bas = [(x,y-epaisseur,z) for x,y,z in haut]
    face(haut[::-1],mat)
    face(bas,mat)
    for i in range(len(haut)):
        j = (i+1)%len(haut)
        face([haut[i],haut[j],bas[j],bas[i]],mat)

def rect(x,z,l,p,biseau=0,angle=0):
    a,b = l/2,p/2
    pts = [(-a,-b),(a,-b),(a,b),(-a,b)] if not biseau else [
        (-a+biseau,-b),(a-biseau,-b),(a,-b+biseau),(a,b-biseau),
        (a-biseau,b),(-a+biseau,b),(-a,b-biseau),(-a,-b+biseau)]
    return [(x+u*math.cos(angle)-v*math.sin(angle),z+u*math.sin(angle)+v*math.cos(angle)) for u,v in pts]

def boite(x,y,z,l,h,p,mat,biseau=0,angle=0):
    prisme(rect(x,z,l,p,biseau,angle),lambda x,z:y+h/2,h,mat)

def disque(x,y,z,r,h,mat,n=16):
    prisme([(x+r*math.cos(i*math.tau/n),z+r*math.sin(i*math.tau/n)) for i in range(n)],lambda x,z:y,h,mat)

# Les mêmes profils produisent le décor et les collisions convexes.
formes = []
def solide(nom,contour,altitude,epaisseur,mat):
    prisme(contour,altitude,epaisseur,mat)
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
def boite_solide(nom,x,y,z,l,h,p,mat,biseau=0):
    solide(nom,rect(x,z,l,p,biseau),lambda u,v:y+h/2,h,mat)

def exporte(nom):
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
    solide("Garde",rect((x+X)/2,(z+Z)/2,longueur,.78,angle=angle),lambda u,v:y+1.12,1.12,"acier")
    for hauteur,largeur in [(.65,.85)]:
        segment(x,z,X,Z,y+hauteur,largeur,.72,couleur)
    n=math.ceil(longueur/4)
    for i in range(n+1):
        t=i/n
        boite(x+(X-x)*t,y+.65,z+(Z-z)*t,.98,1.30,.98,"cadre",.07)
        boite(x+(X-x)*t,y+1.34,z+(Z-z)*t,.85,.22,.85,"cyan",.06)

def toiture(x,z,l,p,y,arriere):
    x,z,l,p = [v*ECHELLE for v in (x,z,l,p)]
    chanfrein = 2 if arriere else 13
    contour=rect(x,z,l,p,chanfrein)
    solide("Toiture",contour,lambda u,v:y,1.4,"beton")
    solide("Facade",rect(x,z,l-.65,p-.65,chanfrein),lambda u,v:y-1.,42,"acier")
    prisme(contour, lambda u,v:y+.016,.02,"chaussée")
    # Bandes d'avertissement au pied des garde-corps.
    for i,(a,b) in enumerate(contour):
        c,d=contour[(i+1)%8]
        longueur=math.hypot(c-a,d-b)
        dx,dz=(c-a)/longueur,(d-b)/longueur
        def bord(t,retrait):
            return a+dx*t-dz*retrait,b+dz*t+dx*retrait
        for t in range(1,int(longueur)-2,3):
            pts=[bord(t,.79),bord(t+1,.79),bord(t+1.58,1.68),bord(t+.58,1.68)]
            prisme(pts,lambda u,v:y+.039,.012,"or")
            pts=[bord(t+1,.79),bord(t+3,.79),bord(t+3.58,1.68),bord(t+1.58,1.68)]
            prisme(pts,lambda u,v:y+.039,.012,"ombre")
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
    if arriere:
        signe=1 if x>0 else -1
        garde(x-l/2+2,z-p/2,x+l/2-2,z-p/2,y,"rose")
        garde(x+signe*l/2,z-p/2+2,x+signe*l/2,z+p/2-2,y,"rose")
        for i in [1,3,5,7]:
            garde(*contour[i],*contour[(i+1)%8],y,"rose")
        for dz,DZ in [(-p/2+2,-4),(4,p/2-2)]:
            garde(x-signe*l/2,z+dz,x-signe*l/2,z+DZ,y,"rose")
        for a,b in [(-l/2+2,-5),(5,l/2-2)]:
            garde(x+a,z+p/2,x+b,z+p/2,y,"rose")
    else:
        for i in range(1,8):
            garde(*contour[i],*contour[(i+1)%8],y,"rose")
        for a,b in [(contour[0][0],-16.5*ECHELLE-4.9),(-16.5*ECHELLE+4.9,16.5*ECHELLE-4.9),(16.5*ECHELLE+4.9,contour[1][0])]:
            garde(a,z-p/2,b,z-p/2,y,"rose")

toiture(0,20,76,32,0,False)
for s in [-1,1]:
    toiture(s*25,-23,34,22,4,True)
    # Le tablier se raccorde aux deux dalles sans marche.
    def centre(z): return s*(16.5*ECHELLE+(4*ECHELLE-z)*8.5/16)
    def pente(x,z): return (4-z/ECHELLE)*.25
    def bande(u,v,a,b):
        a,b = a*ECHELLE,b*ECHELLE
        return [(centre(a)+u,a),(centre(a)+v,a),(centre(b)+v,b),(centre(b)+u,b)]
    solide("Passerelle",bande(-4.3,4.3,-12,4),pente,.65,"ardoise")
    for u in [-4.25,4.05]:
        prisme(bande(u,u+.2,-12,4),lambda x,z:pente(x,z)+.07,.15,"cyan")
    for z in range(-18,6,3):
        x=centre(z)
        pts=[(x-2,z+.8),(x,z-.85),(x+2,z+.8),(x+2,z+1.55),(x,z),(x-2,z+1.55)]
        prisme(pts,lambda x,z:pente(x,z)+.035,.035,"cyan")
    # Les lèvres laissent quatre mètres de vide au milieu du saut.
    def tremplin(x,z):return 4+(14-abs(x))*.24
    solide("Tremplin",rect(s*8,-23*ECHELLE,12,7.6),tremplin,.62,"ombre")
    for i in (3,6,9,12):
        pts=[(s*(i+1.4),-26.2),(s*(i-.3),-23),(s*(i+1.4),-19.8),(s*i,-19.8),(s*(i-1.6),-23),(s*i,-26.2)]
        pts=[(x,z-23*(ECHELLE-1)) for x,z in pts]
        if s<0:pts.reverse()
        # Double face pour les marquages asymétriques.
        if sum(a*d-c*b for (a,b),(c,d) in zip(pts,pts[1:]+pts[:1]))<0: pts.reverse()
        prisme(pts,lambda x,z:tremplin(x,z)+.035,.03,"ambre")
exporte("Terrasses")

def ventilation(x,y,z,l):
    boite(x+.34,y+.033,z+.27,l+.58,.028,3.98,"acier",.52)
    solide("Ventilation",rect(x,z,l,3.35,.35),lambda u,v:y+1.85,1.85,"cadre")
    boite(x,y+1.88,z,l+.14,.22,3.45,"clair",.35)
    boite(x,y+1.76,z,l+.08,.13,3.46,"cyan",.31)
    for dx in [-l/4,l/4]:
        disque(x+dx,y+2.03,z,1.34,.14,"acier")
        disque(x+dx,y+2.055,z,1.19,.05,"ombre")
        for i in range(5):
            a=i*math.tau/5
            boite(x+dx+.54*math.cos(a),y+2.09,z+.54*math.sin(a),1.08,.045,.34,"clair",.10,a+.35)
        disque(x+dx,y+2.13,z,.19,.09,"acier",10)
    for i in range(6):
        for cote in [-1,1]:
            boite(x,y+.35+i*.21,z+cote*1.69,l-.9,.08,.07,"ombre")
            boite(x+cote*(l/2+.02),y+.35+i*.21,z,.07,.08,2.4,"acier")
    for s in [-1,1]:
        boite(x+s*(l/2-.28),y+.92,z+1.66,.14,1.18,.15,"cyan")

for x,y,z,l in [(-20,0,18,8),(15,0,24,8),(0,0,12,6),(-25,4,-18.5,5),(26,4,-18.5,5)]:
    ventilation(x*ECHELLE,y,z*ECHELLE,l)

# Panneaux publicitaires à cartouche lumineux, satellites et logotypes.
for s,col in [(-1,"cyan"),(1,"rose")]:
    x,z=s*27*ECHELLE,-31*ECHELLE
    for dx in [-4.6,4.6]:
        solide("Pied",rect(x+dx,z,.8,1.35),lambda u,v:10.4,6.4,"acier")
    solide("Enseigne", rect(x,z,18,1.85,.35),lambda u,v:16.5,8.2,"ombre")
    boite(x,12.4,z+.95,17.55,7.9,.26,col,.25)
    boite(x,12.4,z+1.12,16.95,7.3,.24,"acier",.16)

    boite(x,12.4,z+1.29,16.28,6.65,.18,"ecran_"+col,.18)

# Réflecteur parabolique sur le pignon est, incliné vers le ciel.
origine = Vector((42*ECHELLE,6.8,-19*ECHELLE))
axe = Vector((-.58,.75,.32)).normalized()
u = axe.cross(Vector((0,1,0))).normalized()
v = axe.cross(u)
solide("Parabole",rect(42*ECHELLE,-19*ECHELLE,.8,.8),lambda x,z:9.2,5.2,"acier")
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
for X,Z,L,Y in [(0,36,64,0),(-25,-12,28,4),(25,-12,28,4)]:
    X,Z,L=X*ECHELLE,Z*ECHELLE,L*ECHELLE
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
    base=Vector((-34*ECHELLE+offset,.63,32*ECHELLE+offset))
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
for x in [-42*ECHELLE,42*ECHELLE]:
    solide("Mat",rect(x,-30*ECHELLE,1.,1.),lambda u,v:10.85,6.85,"acier")
    formes.append(("Rateau",[(u,h,v) for h in (7.4,9.85) for u,v in rect(x,-30*ECHELLE,2.4,.52)]))
    disque(x,4.7,-30*ECHELLE,.62,1.3,"acier")
    disque(x,10.6,-30*ECHELLE,.15,6,"cadre",10)
    for h in [7.6,8.7,9.6]:
        boite(x,h,-30*ECHELLE,2.3-(h-7)*.4,.09,.13,"clair")
    disque(x,10.85,-30*ECHELLE,.23,.3,"rose",10)
exporte("Equipements")

# Une couronne de tours étagées et leurs fenêtres, visible depuis chaque toit.
for i in range(83):
    a=i*math.tau/83+random.uniform(-.021,.021)
    rayon=random.uniform(100,205)
    x,z=rayon*math.cos(a),rayon*math.sin(a)
    y=random.uniform(-10,32)+(rayon-70)*.13
    l,p=random.uniform(4.5,12),random.uniform(5,11)
    boite(x,(y-55)/2,z,l,y+55,p,random.choice(["ville","tour","nuit"]),.45)
    boite(x,y+1,z,l*.74,2,p*.8,"ville",.3)
    if i%5==1:
        disque(x,y+3,z,l*.51,3.8,"ville",10)
        disque(x,y+3.22,z,l*.55,.36,"rose",10)
        disque(x,y+5.25,z,l*.36,2.1,"tour",10)
        disque(x,y+5.48,z,l*.39,.3,"cyan",10)
        boite(x,y+7.5,z,.21,4.2,.21,"violet")
    if i%3==0:
        boite(x,y+2.15,z,l*.77,.32,p*.83,"violet",.25)
        boite(x,y+4.4,z,.15,4.5,.15,"acier")
        boite(x,y+6.6,z,.24,.31,.24,"rose")
    for j in range(-26,int(y)-1,3):
        for k in (-.32,0,.32):
            for axe in (0,1):
                if random.random()<.48: continue
                couleur=random.choice(["rose","bleu","violet","cyan","ambre"])
                if axe==0:
                    u,v=x+k*l,z-math.copysign(p/2+.03,z)
                    points=[(u-l*.065,j,v),(u+l*.065,j,v),(u+l*.065,j+1.2,v),(u-l*.065,j+1.2,v)]
                    if z>0: points.reverse()
                else:
                    u,v=x-math.copysign(l/2+.03,x),z+k*p
                    points=[(u,j,v-p*.065),(u,j,v+p*.065),(u,j+1.2,v+p*.065),(u,j+1.2,v-p*.065)]
                    if x<0: points.reverse()
                face(points,couleur)
exporte("Metropole")
bpy.ops.export_scene.gltf(filepath=str(racine/"assets/arenes/toits/metropole.glb"),export_format='GLB',export_yup=True,export_normals=True)

scene = ['[gd_scene format=3]',
    '[ext_resource type="PackedScene" path="res://assets/arenes/toits/metropole.glb" id="1"]',
    '[ext_resource type="Script" path="res://arenes/toits/toits.gd" id="3"]',
    '[ext_resource type="Shader" path="res://arenes/toits/nuit.gdshader" id="2"]',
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
for i,(nom,_) in enumerate(formes):
    scene.append(f'[node name="{nom}{i}" type="CollisionShape3D" parent="Architecture"]\nshape = SubResource("Forme{i}")')
for groupe,nom,points in [
    ('points_reapparition','Depart',[(-37,4,-30),(-17,4,-16),(17,4,-30),(37,4,-16),(-32,0,9),(32,0,9),(-28,0,31),(28,0,31)]),
    ('points_cubes','Cube',[(-25,4,-29),(-30,4,-16),(26,4,-27),(21,2,-4),(5,0,8),(-6,0,25)]),
    ('emplacements_venerarbre','Arbre',[(-16,4,-29),(36,4,-27),(3,0,31)])]:
    for i,(x,y,z) in enumerate(points):
        x,z=x*ECHELLE,z*ECHELLE
        h=y+(.62 if nom=='Cube' else .09)
        scene.append(f'[node name="{nom}{i+1}" type="Marker3D" parent="." groups=["{groupe}"]]\nposition = Vector3({x}, {h}, {z})\nrotation = Vector3(0, {math.atan2(x,z):.6f}, 0)')
(racine/'arenes/toits/toits.tscn').write_text('\n\n'.join(scene)+'\n')
