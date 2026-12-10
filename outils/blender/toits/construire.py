"""Depuis la racine : /snap/bin/blender -b --python outils/blender/toits/construire.py"""
import bpy
import math
import random
from pathlib import Path
from mathutils import Vector

racine = Path(__file__).resolve().parents[3] / "goo-goo-kart"
random.seed(77)
bpy.ops.wm.read_factory_settings(use_empty=True)
sommets, faces, indices, materiaux = [], [], [], {}
palette = {
    "acier": "373951", "ombre": "23243e", "cadre": "655472", "beton": "625c79",
    "chaussée": "777382", "dalle": "746e87", "ardoise": "676781", "clair": "8b879a", "or": "ffbc55",
    "ville": "303365", "tour": "444074", "nuit": "272c55",
    "rose": "ff3fd8", "cyan": "3ff3ff", "ambre": "ffb94b", "violet": "ae56e9",
    "blanc": "d6fbff", "bleu": "2c9edb",
}
lumieres = {"rose","cyan","ambre","violet","blanc","bleu"}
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

def exporte(nom):
    mesh = bpy.data.meshes.new(nom)
    mesh.from_pydata(sommets,[],faces)
    for m in materiaux.values(): mesh.materials.append(m)
    for poly,idx in zip(mesh.polygons,indices): poly.material_index=idx
    obj=bpy.data.objects.new(nom,mesh)
    bpy.context.collection.objects.link(obj)
    sommets.clear(); faces.clear(); indices.clear()

def segment(x,z,X,Z,y,l,h,mat):
    boite((x+X)/2,y,(z+Z)/2,math.hypot(X-x,Z-z),h,l,mat,angle=math.atan2(Z-z,X-x))

def garde(x,z,X,Z,y,couleur):
    longueur=math.hypot(X-x,Z-z)
    angle=math.atan2(Z-z,X-x)
    if longueur<.3:return
    solide("Garde",rect((x+X)/2,(z+Z)/2,longueur,.42,angle=angle),lambda u,v:y+1.12,1.12,"acier")
    for hauteur,largeur in [(.42,.56),(.98,.59)]:
        segment(x,z,X,Z,y+hauteur,largeur,.28,couleur)
    n=math.ceil(longueur/4)
    for i in range(n+1):
        t=i/n
        boite(x+(X-x)*t,y+.65,z+(Z-z)*t,.65,1.30,.64,"cadre",.07)
        boite(x+(X-x)*t,y+1.34,z+(Z-z)*t,.54,.15,.55,"cyan",.06)

def toiture(x,z,l,p,y,arriere):
    contour=rect(x,z,l,p,1.8)
    solide("Toiture",contour,lambda u,v:y,1.4,"beton")
    boite(x,y-14,z,l-.65,26,p-.65,"acier",1.3)
    prisme(contour, lambda u,v:y+.016,.02,"chaussée")
    # Bandes d'avertissement au pied des garde-corps.
    for direction in [-1,1]:
        X=x+direction*(l/2-.85)
        for k in range(math.floor(p/2)-1):
            Z=z-p/2+2+k*2
            pts=[(X-.32,Z),(X+.32,Z+.43),(X+.32,Z+1.30),(X-.32,Z+.87)]
            prisme(pts,lambda u,v:y+.03,.02,"or")
    for k in range(math.floor(l/2)-2):
        X=x-l/2+2+k*2
        Z=z+p/2-.82
        prisme([(X,Z-.3),(X+.86,Z-.3),(X+1.28,Z+.3),(X+.42,Z+.3)],lambda u,v:y+.03,.02,"or")
    for i,(a,b) in enumerate(contour):
        c,d=contour[(i+1)%8]
        segment(a,b,c,d,y-.6,.58,.41,"rose")
        segment(a,b,c,d,y-1.22,.48,.18,"cyan")
        for t in range(int(math.hypot(c-a,d-b)/3)):
            f=(t+.5)/max(1,int(math.hypot(c-a,d-b)/3))
            for etage in range(3):
                longueur=math.hypot(c-a,d-b)
                dx,dz=(c-a)/longueur,(d-b)/longueur
                u,v=a+(c-a)*f+dz*.04,b+(d-b)*f-dx*.04
                h=y-2.6-etage*5
                face([(u-dx*.53,h,v-dz*.53),(u+dx*.53,h,v+dz*.53),
                      (u+dx*.53,h-2.25,v+dz*.53),(u-dx*.53,h-2.25,v-dz*.53)],
                     random.choice(["cyan","rose","violet","bleu"]))
    if arriere:
        signe=1 if x>0 else -1
        garde(x-l/2+2,z-p/2,x+l/2-2,z-p/2,y,"rose")
        garde(x+signe*l/2,z-p/2+2,x+signe*l/2,z+p/2-2,y,"rose")
        for dz,DZ in [(-p/2+2,-4),(4,p/2-2)]:
            garde(x-signe*l/2,z+dz,x-signe*l/2,z+DZ,y,"rose")
        for a,b in [(-l/2+2,-5),(5,l/2-2)]:
            garde(x+a,z+p/2,x+b,z+p/2,y,"rose")
    else:
        garde(x-l/2+2,z+p/2,x+l/2-2,z+p/2,y,"rose")
        for s in [-1,1]:
            garde(x+s*l/2,z-p/2+2,x+s*l/2,z+p/2-2,y,"rose")
        for a,b in [(-l/2+2,-22),(-11,11),(22,l/2-2)]:
            garde(a,z-p/2,b,z-p/2,y,"rose")

toiture(0,20,76,32,0,False)
for s in [-1,1]:
    toiture(s*25,-23,34,22,4,True)
    # Le tablier se raccorde aux deux dalles sans marche.
    def centre(z): return s*(16.5+(4-z)*8.5/16)
    def pente(x,z): return (4-z)*.25
    def bande(u,v,a,b):
        return [(centre(a)+u,a),(centre(a)+v,a),(centre(b)+v,b),(centre(b)+u,b)]
    solide("Passerelle",bande(-4.3,4.3,-12,4),pente,.65,"ardoise")
    for u in [-4.25,4.05]:
        prisme(bande(u,u+.2,-12,4),lambda x,z:pente(x,z)+.07,.15,"cyan")
    for z in range(-10,4,3):
        x=centre(z)
        pts=[(x-2,z+.8),(x,z-.85),(x+2,z+.8),(x+2,z+1.55),(x,z),(x-2,z+1.55)]
        prisme(pts,lambda x,z:pente(x,z)+.035,.035,"cyan")
    # Les lèvres laissent quatre mètres de vide au milieu du saut.
    def tremplin(x,z):return 4+(14-abs(x))*.24
    solide("Tremplin",rect(s*8,-23,12,7.6),tremplin,.62,"ombre")
    for i in (3,6,9,12):
        pts=[(s*(i+1.4),-26.2),(s*(i-.3),-23),(s*(i+1.4),-19.8),(s*i,-19.8),(s*(i-1.6),-23),(s*i,-26.2)]
        if s<0:pts.reverse()
        # Double face pour les marquages asymétriques.
        if sum(a*d-c*b for (a,b),(c,d) in zip(pts,pts[1:]+pts[:1]))<0: pts.reverse()
        prisme(pts,lambda x,z:tremplin(x,z)+.035,.03,"ambre")
exporte("Terrasses")

def ventilation(x,y,z,l):
    boite(x+.34,y+.033,z+.27,l+.58,.028,3.98,"acier",.52)
    solide("Ventilation",rect(x,z,l,3.35,.35),lambda u,v:y+1.85,1.85,"cadre")
    boite(x,y+1.88,z,l+.14,.22,3.45,"clair",.35)
    for dx in [-l/4,l/4]:
        disque(x+dx,y+2.03,z,.93,.14,"acier")
        disque(x+dx,y+2.055,z,.79,.05,"ombre")
        for i in range(5):
            a=i*math.tau/5
            boite(x+dx+.38*math.cos(a),y+2.09,z+.38*math.sin(a),.70,.045,.26,"clair",.10,a+.35)
        disque(x+dx,y+2.13,z,.19,.09,"acier",10)
    for i in range(6):
        for cote in [-1,1]:
            boite(x,y+.35+i*.21,z+cote*1.69,l-.9,.08,.07,"ombre")
            boite(x+cote*(l/2+.02),y+.35+i*.21,z,.07,.08,2.4,"acier")
    for s in [-1,1]:
        boite(x+s*(l/2-.28),y+.92,z+1.66,.14,1.18,.15,"cyan")

for x,y,z,l in [(-20,0,18,6),(15,0,24,7),(0,0,12,5),(-25,4,-21,5),(26,4,-21,5)]:
    ventilation(x,y,z,l)

# Panneaux publicitaires à cartouche lumineux, satellites et logotypes.
for s,col in [(-1,"cyan"),(1,"rose")]:
    x,z=s*27,-31
    for dx in [-4.6,4.6]:
        solide("Pied",rect(x+dx,z,.8,1.35),lambda u,v:10.4,6.4,"acier")
    solide("Enseigne", rect(x,z,17.4,1.15,.35),lambda u,v:16.5,8.2,"ombre")
    boite(x,12.4,z+.62,17,7.8,.24,"blanc",.25)
    boite(x,12.4,z+.78,16.55,7.36,.18,col,.16)

# Réflecteur parabolique sur le pignon est, incliné vers le ciel.
origine = Vector((42.2,6.8,-19))
axe = Vector((-.58,.75,.32)).normalized()
u = axe.cross(Vector((0,1,0))).normalized()
v = axe.cross(u)
disque(42.2,6.9,-19,.28,3.8,"acier")
for i in range(24):
    a,b=i*math.tau/24,(i+1)*math.tau/24
    def point(r,t):
        return origine + r*(u*math.cos(t)+v*math.sin(t))+axe*(r*r*.18)
    face([origine,point(1,a),point(1,b)],"clair")
    face([point(1,a),point(2.2,a),point(2.2,b),point(1,b)],"beton")
    face([point(2.2,a),point(2.25,a),point(2.25,b),point(2.2,b)],"cyan")
    face([origine+axe*.85,point(2.2,b),point(2.2,a)],"cadre")
# La chaussée et ses files de phares donnent une échelle au vide.
boite(0,-43,0,180,.5,180,"nuit")
for i in range(-18,19):
    for x in [-4,4]:
        boite(x,-42.69,i*4,.32,.12,1.25,"ambre" if x<0 else "blanc")
# Tuyauterie apparente en façade, coudes et colliers sous les corniches.
for X,Z,L,Y in [(0,36,64,0),(-25,-12,28,4),(25,-12,28,4)]:
    for s in [-1,1]:
        x=X+s*L*.36
        boite(x,Y-2.2,Z+.47,6.6,.64,.76,"cadre",.27)
        boite(x+s*3.1,Y-5.3,Z+.48,.7,6.1,.76,"cadre",.25)
        for k in [-2,0,2]:
            boite(x+k,Y-2.2,Z+.49,.18,.77,.89,"acier",.07)
        for k in [-4,-6,-8]:
            boite(x+s*3.1,Y+k,Z+.49,.81,.19,.87,"acier",.07)
# Balises et antennes hors de la surface roulante.
for x in [-42.5,42.5]:
    disque(x,4.7,-30,.62,1.3,"acier")
    disque(x,10.6,-30,.15,6,"cadre",10)
    for h in [7.6,8.7,9.6]:
        boite(x,h,-30,2.3-(h-7)*.4,.09,.13,"clair")
    disque(x,10.85,-30,.23,.3,"rose",10)
exporte("Equipements")

# Une couronne de tours étagées et leurs fenêtres, visible depuis chaque toit.
for i in range(83):
    a=i*math.tau/83+random.uniform(-.021,.021)
    rayon=random.uniform(70,174)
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
for x,z,col in [(-24,-27,"0.16,0.87,1"),(24,-27,"1,0.16,0.63"),(-28,25,"1,0.16,0.63"),(26,18,"0.16,0.87,1")]:
    scene.append(f'[node name="Halo{len(scene)}" type="OmniLight3D" parent="."]\nposition = Vector3({x}, {8 if z<0 else 3}, {z})\nlight_color = Color({col},1)\nlight_energy = 2.1\nomni_range = 15')
for i,(nom,_) in enumerate(formes):
    scene.append(f'[node name="{nom}{i}" type="CollisionShape3D" parent="Architecture"]\nshape = SubResource("Forme{i}")')
for groupe,nom,points in [
    ('points_reapparition','Depart',[(-37,4,-30),(-17,4,-16),(17,4,-30),(37,4,-16),(-32,0,9),(32,0,9),(-28,0,31),(28,0,31)]),
    ('points_cubes','Cube',[(-25,4,-29),(-30,4,-16),(26,4,-27),(21,2,-4),(5,0,8),(-6,0,25)]),
    ('emplacements_venerarbre','Arbre',[(-16,4,-29),(36,4,-27),(3,0,31)])]:
    for i,(x,y,z) in enumerate(points):
        h=y+(.62 if nom=='Cube' else .09)
        scene.append(f'[node name="{nom}{i+1}" type="Marker3D" parent="." groups=["{groupe}"]]\nposition = Vector3({x}, {h}, {z})\nrotation = Vector3(0, {math.atan2(x,z):.6f}, 0)')
(racine/'arenes/toits/toits.tscn').write_text('\n\n'.join(scene)+'\n')
