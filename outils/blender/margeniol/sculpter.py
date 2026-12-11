"""Depuis le dépôt : blender -b --threads 4 --python outils/blender/margeniol/sculpter.py"""
from math import cos, sin, tau, pi
from pathlib import Path
import sys
import bpy
import bmesh
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[3]
bpy.ops.wm.read_factory_settings(use_empty=True)
bone, ivory, dark = 'edead8', 'fff8df', '28251f'
green, olive, trim = '334a38', '596b42', 'a4ad66'
gold, red, belt = 'edb952', 'af3540', '493f30'
vertices, faces, colours = [], [], []
standing = '--debout' in sys.argv


def point(pos, colour):
    vertices.append(tuple(pos))
    colours.append(colour)
    return len(vertices) - 1


def loft(rings, colour):
    rings = [[point(p, colour) for p in ring] for ring in rings]
    faces.extend([tuple(reversed(rings[0])), tuple(rings[-1])])
    for lower, upper in zip(rings, rings[1:]):
        for i in range(len(lower)):
            faces.append((lower[i-1], lower[i], upper[i], upper[i-1]))


def lathe(center, profile, colour, n=16, lean=0):
    x,y,z = center
    loft([[(x+a*cos(tau*i/n)+lean*h, y+b*sin(tau*i/n), z+h)
           for i in range(n)] for h,a,b in profile], colour)


def oval(center, scale, colour, n=12, bands=6):
    a,b,c = scale
    x,y,z = center
    n = max(6, n*3//4)
    bands = max(3,bands-1)
    bottom = point((x,y,z-c),colour)
    previous = []
    for j in range(1,bands):
        angle = pi*j/bands-pi/2
        ring = [point((x+a*cos(angle)*cos(tau*i/n),y+b*cos(angle)*sin(tau*i/n),
                       z+c*sin(angle)),colour) for i in range(n)]
        for i in range(n):
            if previous:
                faces.append((previous[i-1],previous[i],ring[i],ring[i-1]))
            else:
                faces.append((bottom,ring[i],ring[i-1]))
        previous = ring
    top = point((x,y,z+c),colour)
    for i in range(n):
        faces.append((previous[i-1],previous[i],top))


def stem(a,b,r,s,colour,n=8):
    a,b = Vector(a),Vector(b)
    axis = (b-a).normalized()
    u = axis.orthogonal().normalized()
    v = axis.cross(u)
    loft([[p+radius*(u*cos(tau*i/n)+v*sin(tau*i/n)) for i in range(n)]
          for p,radius in [(a,r),(b,s)]], colour)


def finish(name, parent=None, pivot=0, glass=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x,y,z-pivot) for x,y,z in vertices], [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    col = mesh.color_attributes.new(name='Palette',type='BYTE_COLOR',domain='POINT')
    for item,h in zip(col.data,colours):
        item.color_srgb = [int(h[i:i+2],16)/255 for i in (0,2,4)]+[1]
    for poly in mesh.polygons:
        poly.use_smooth = len(poly.vertices) <= 4
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location.z = pivot if parent is None else 0
    mesh.materials.append(glass_mat if glass else paint)
    vertices.clear()
    faces.clear()
    colours.clear()
    return obj


def material(name,alpha,roughness):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bs = nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value = roughness
    bs.inputs['Alpha'].default_value = alpha
    attr = nodes.new('ShaderNodeVertexColor')
    attr.layer_name = 'Palette'
    mat.node_tree.links.new(attr.outputs['Color'],bs.inputs['Base Color'])
    return mat


paint = material('Émail et nacre',1,.4)
glass_mat = material('Cristal pétillant',.62,.17)
# L'abdomen rond disparaît en partie derrière la dernière paire de côtes.
oval((0,-.015,.15),(.336,.231,.179),olive,24,9)
oval((0,-.035,.336),(.329,.208,.228),green,24,10)
lathe((0,-.014,.125),[(-.024,.335,.225),(.019,.341,.233)],belt,28)
oval((0,.220,.128),(.05,.013,.028),gold)
oval((0,.232,.128),(.032,.009,.017),belt)
for side in [-1,1]:
    # Rubans osseux aplatis : les extrémités alternent autour du sternum.
    for j in range(4):
        rx = [.325,.352,.344,.305][j]
        ry = [.22,.235,.225,.200][j]
        rings=[]
        for i in range(13):
            t = -1.39 + (2.84 + side*(-1)**j*.13)*i/12
            tip = .32 if i in (0,12) else 1
            rings.append([(side*(rx+.014*cos(a))*cos(t),
                           -.023+(ry+.016*cos(a))*sin(t),
                           .231+.061*j+.034*cos(t)-.016*sin(t)+.024*tip*sin(a))
                          for a in [tau*k/6 for k in range(6)]])
        loft(rings,bone)
    oval((side*.288,-.029,.493),(.099,.086,.041),olive,16)
    oval((side*.288,-.029,.507),(.094,.083,.018),trim,16)
    for k in range(9):
        a=tau*k/9
        x,y=side*.288+.087*cos(a),-.029+.073*sin(a)
        stem((x,y,.489),(x+.008*cos(a),y+.008*sin(a),.429+.009*cos(a)),.009,.005,gold,6)
    shoulder=(side*.32,0,.444)
    elbow=(side*.395,.085,.225)
    wrist=(side*.19,.282,.210)
    if standing:
        elbow=(side*.406,0,.255)
        wrist=(side*.418,.033,.086)
    stem(shoulder,elbow,.025,.018,bone)
    oval(elbow,(.027,.023,.025),ivory,8,4)
    for d in [-.011,.011]:
        stem(elbow,(wrist[0]+d,wrist[1],wrist[2]+d),.011,.009,bone)
    oval(wrist,(.041,.034,.027),bone,10,5)
    for k in range(4):
        x=wrist[0]+side*(-.029+k*.015)
        stem((x,wrist[1]+.002,wrist[2]+.010),(x,wrist[1]+.034,wrist[2]+.002),.009,.008,ivory,6)
        oval((x,wrist[1]+.036,wrist[2]-.008),(.009,.011,.014),bone,8,4)
    knee=(side*.21,.289,.106)
    ankle=(side*.202,.451,.023)
    if standing:
        knee=(side*.16,.024,-.115)
        ankle=(side*.17,.018,-.302)
    stem((side*.126,.020,.077),knee,.034,.025,bone)
    oval(knee,(.033,.030,.031),ivory,10,5)
    stem(knee,ankle,.020,.014,bone)
    oval(ankle,(.038,.052,.025),bone)
    for k in range(4):
        oval((ankle[0]+side*(-.027+.017*k),ankle[1]+.04,ankle[2]),(.012,.036-.003*k,.013),ivory,8,4)

# Petite gourde olive au poignet droit, sous la prise du volant.
cx,cy,cz = (.418,.042,.043) if standing else (.218,.269,.171)
oval((cx,cy,cz),(.025,.016,.034),'849570',10,5)
lathe((cx,cy,cz),[(.023,.012,.011),(.039,.010,.009)],belt,8)

# Deux décorations suspendues sur la moitié gauche du plastron.
for x,z in [(-.096,.386),(-.161,.397)]:
    y=.244-abs(x)*.21
    lathe((x,y,z),[(-.012,.019,.008),(.026,.023,.008)],red,8)
    stem((x,y+.006,z-.034),(x,y+.017,z-.034),.024,.023,gold,12)
    oval((x,y+.016,z-.033),(.012,.005,.012),'c68436',8,4)
# Col officier : le bord haut reste lisible de dos entre les épaulettes.
lathe((0,-.015,.490),[(0,.111,.095),(.041,.077,.066)],olive,16)
lathe((0,-.015,.526),[(0,.081,.070),(.006,.077,.066)],trim,16)
stem((0,0,.480),(0,0,.585),.047,.042,bone)
finish('Uniforme')

# Calotte, pommettes, mandibule et large sourire aux dents irrégulières.
oval((0,-.009,.666),(.136,.102,.136),bone,22,10)
oval((0,.049,.594),(.112,.073,.060),ivory,18)
oval((0,.104,.608),(.093,.029,.042),dark,18)
for k in range(7):
    x=(k-3)*.024
    oval((x,.141-.016*(x/.079)**2,.625+.015*(x/.078)**2),
         (.013,.013,.018 if k!=2 else .010),ivory,8,4)
    if k!=4:
        oval((x,.137-.016*(x/.079)**2,.585+.016*(x/.078)**2),(.013,.012,.015),bone,8,4)
for s in [-1,1]:
    oval((s*.092,.060,.654),(.041,.038,.029),ivory)
    # Orbite creusée : bord orbital incliné, cavité concave avec un fond sombre.
    rings=[]
    for rx,rz,y in [(.063,.049,.073),(.055,.042,.109),(.047,.033,.116),(.040,.027,.098)]:
        rings.append([(s*(.061+rx*cos(a)),y-.021*cos(a),.696+rz*sin(a)+.012*cos(a))
                      for a in [tau*k/16 for k in range(16)]])
    # Une cavité ouverte est reliée au fond par un anneau sombre.
    for j in range(3):
        a,b=rings[j:j+2]
        low=[point(p,ivory if j<2 else dark) for p in a]
        high=[point(p,bone if j<2 else dark) for p in b]
        for k in range(16):
            faces.append((low[k-1],low[k],high[k],high[k-1]))
        if j==2:
            faces.append(tuple(high))
    # Fond d'orbite fermé, bombé vers l'intérieur de l'anneau.
    start=len(vertices)
    oval((s*.061,.109,.696),(.048,.011,.036),dark,16,6)
    for k in range(start,len(vertices)):
        x,y,z=vertices[k]
        vertices[k]=(x,y-s*(x-s*.061)*.34,z+s*(x-s*.061)*.22)
for s in [-1,1]:
    stem((s*.011,.104,.647),(s*.005,.108,.665),.010,.004,dark,8)

def incliner_kepi(start):
    for k in range(start,len(vertices)):
        x,y,z=vertices[k]
        h=z-.746
        vertices[k]=(1.045*x*cos(.085)-h*sin(.085),y,x*sin(.085)+h*cos(.085)+.746)

debut_kepi=len(vertices)
# Képi à calotte évasée, visière sombre et cocarde étoilée.
lathe((0,-.013,.746),[(0,.138,.108),(.027,.145,.116),(.087,.164,.129),
                       (.100,.159,.124),(.107,.141,.111)],olive,26)
lathe((0,-.013,.750),[(0,.141,.111),(.019,.145,.116)],green,26)
oval((0,.073,.749),(.149,.100,.017),green,22)
lathe((0,-.013,.773),[(0,.147,.117),(.005,.148,.118)],gold,26)
stem((0,.102,.806),(0,.121,.806),.039,.037,gold,18)
stem((0,.120,.806),(0,.124,.806),.031,.031,green,18)
star=[(sin(k*pi/5)*(.027 if k%2==0 else .012),cos(k*pi/5)*(.027 if k%2==0 else .012)) for k in range(10)]
loft([[(x,y,.806+z) for x,z in star] for y in [.124,.128]],gold)

bottles=[(-.092,-.005,-.19),(0,-.027,0),(.092,-.005,.19)]
for x,y,lean in bottles:
    z=.842
    lathe((x,y,z),[(.023,.024,.024),(.057,.025,.025)],ivory,12,lean)
    lathe((x,y,z),[(.099,.014,.014),(.114,.014,.014)],'227e91',12,lean)
    # Lettres bâton sur les bandeaux blancs, trois traits typographiques groupés.
    glyphs=[[(1,1),(0,1),(0,0),(1,0)],[(0,0),(.5,1),(1,0)],[(0,1),(0,.1),(.5,0),(1,.1),(1,1)]]
    for k,path in enumerate(glyphs):
        def letter(p):
            return (x+lean*.041+(.6-k)*.010+.006*(1-p[0]),y+.0251,z+.034+.015*p[1])
        for a,b in zip(path,path[1:]):
            stem(letter(a),letter(b),.0013,.0013,green,4)
        if k<2:
            stem(letter((.15,.5)),letter((.85,.5)),.0013,.0013,green,4)
incliner_kepi(debut_kepi)
head=finish('Head',pivot=.545)
for x,y,lean in bottles:
    lathe((x,y,.842),[(0,.019,.019),(.006,.026,.026),(.018,.024,.024),(.024,.024,.024),
          (.056,.024,.024),(.072,.026,.026),(.081,.024,.024),(.093,.012,.012),(.100,.012,.012)],
          '7ddce9',12,lean)
incliner_kepi(0)
finish('Bouteilles',head,pivot=.545,glass=True)
dest=ROOT/'goo-goo-kart/assets/pilotes/margeniol/pilote.glb'
if standing:
    dest=dest.with_name('etude_debout.glb')
bpy.ops.export_scene.gltf(filepath=str(dest),export_yup=True,export_animations=False)
