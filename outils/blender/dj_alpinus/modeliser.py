"""Régénérer avec nice -n 10 /snap/bin/blender -b --threads 4 --python outils/blender/dj_alpinus/modeliser.py."""
from math import cos, sin, tau, pi, sqrt
from pathlib import Path
import subprocess
import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[3]
bpy.ops.wm.read_factory_settings(use_empty=True)
subprocess.run(['/usr/bin/python3', str(Path(__file__).with_name('pelage.py'))],check=True)
vertices, faces, colors = [], [], []
fur, mane, skin, lip = '935125', '804322', 'c49279', 'bb907b'
gold, black = 'ffd25b', '1d1b20'


def vertex(p, color):
    vertices.append(tuple(p))
    colors.append(color)
    return len(vertices)-1


def loft(rings, color, closed=False):
    rings = [[vertex(p, color) for p in ring] for ring in rings]
    if not closed:
        faces.extend([rings[0][::-1], rings[-1]])
    for a,b in zip(rings, rings[1:] + (rings[:1] if closed else [])):
        for j in range(len(a)):
            faces.append((a[j-1], a[j], b[j], b[j-1]))


def axes(axis):
    axis = Vector(axis).normalized()
    u = axis.cross(Vector((0,1,0)))
    if u.length < .01:
        u = axis.cross(Vector((1,0,0)))
    u.normalize()
    return u, axis.cross(u)


def sweep(path, radii, color, n=10):
    rings = []
    for i, p in enumerate(path):
        axis = Vector(path[min(len(path)-1,i+1)]) - Vector(path[max(i-1,0)])
        u,v = axes(axis)
        r,s = radii[i]
        rings.append([Vector(p)+r*cos(tau*j/n)*u+s*sin(tau*j/n)*v for j in range(n)])
    loft(rings,color)


def oval(p, radii, color, n=12, bands=6, tuft=False):
    x,y,z = p
    a,b,c = radii
    rings = []
    for j in range(1,bands):
        t = -pi/2+pi*j/bands
        ring = []
        for i in range(n):
            angle = tau*(i+.22*(j%2))/n
            relief = 1+.035*sin(5*angle+j) if tuft else 1
            ring.append(vertex((x+a*cos(t)*cos(angle)*relief,y+b*cos(t)*sin(angle)*relief,z+c*sin(t)),color))
        rings.append(ring)
    bottom,top = vertex((x,y,z-c),color),vertex((x,y,z+c),color)
    for i in range(n):
        faces.extend([(bottom,rings[0][i],rings[0][i-1]),(top,rings[-1][i-1],rings[-1][i])])
        for r,s in zip(rings,rings[1:]):
            faces.append((r[i-1],r[i],s[i],s[i-1]))


def material(name, rough, metallic):
    mat = bpy.data.materials.new(name)
    mat.use_backface_culling = True
    mat.use_nodes = True
    tree = mat.node_tree
    bs = tree.nodes.get('Principled BSDF')
    bs.inputs['Metallic'].default_value = metallic
    bs.inputs['Roughness'].default_value = rough
    attr = tree.nodes.new('ShaderNodeVertexColor')
    attr.layer_name = 'Palette'
    tree.links.new(attr.outputs['Color'],bs.inputs['Base Color'])
    return mat


def finish(name, mat, parent=None, pivot=0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x,y,z-pivot) for x,y,z in vertices],[],faces)
    col = mesh.color_attributes.new(name='Palette',type='BYTE_COLOR',domain='POINT')
    for item,h in zip(col.data,colors):
        item.color = [(int(h[i:i+2],16)/255)**1.37 for i in (0,2,4)]+[1]
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = len(poly.vertices)<=4
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location.z = pivot if parent is None else 0
    mesh.materials.append(mat)
    if name in ('Head','Buste'):
        mesh.materials.append(fleece)
        for poly in mesh.polygons:
            if colors[poly.vertices[0]] in (fur,mane,'99582c'):
                poly.material_index = 1
    vertices.clear()
    faces.clear()
    colors.clear()
    return obj


def lock(x,y,z,dx,dy,length,width,color):
    sweep([(x,y,z),(x+dx*.42,y+dy*.42,z-length*.32),(x+dx,y+dy,z-length)],
          [(width*.7,width*.56),(width,width*.72),(.002,.002)],color,6)


fleece = material('Pelage peigné', .87, 0)
matte = material('Pelage et peau', .78, 0)
shiny = material('Monture et verres', .22, .15)
metal = material('Chaîne et banane', .24, .69)
oval((0,-.045,.28),(.286,.19,.276),fur,18,8,True)
oval((0,.091,.245),(.207,.103,.188),skin,16,7)
for s in (-1,1):
    oval((s*.092,.090,.343),(.145,.111,.108),skin,14,6)
    # La masse du deltoïde enveloppe le triceps jusqu'au coude plié.
    oval((s*.254,-.01,.385),(.148,.151,.152),fur,14,7,True)
    sweep([(s*.27,.001,.401),(s*.342,.026,.354),(s*.365,.084,.257),
           (s*.345,.148,.204),(s*.292,.219,.217),(s*.203,.289,.246)],
          [(.083,.104),(.131,.128),(.119,.122),(.109,.117),(.120,.102),(.066,.065)],fur,14)
    for j in range(11):
        t=tau*j/11
        lock(s*.25+.112*cos(t),-.008+.114*sin(t),.419+.014*cos(3*t),
             .032*cos(t),.034*sin(t),.086+.021*sin(2*t),.048,mane if j%4==0 else fur)
    for j in range(5):
        t=-.90+.40*j
        lock(s*(.339+.082*cos(t)),.089+.10*sin(t),.308-.010*j,
             s*(.012+.014*cos(t)),.012*sin(t),.064+.008*sin(3*t),.033,fur)
    start=len(vertices)
    oval((s*.197,.289,.226),(.075,.070,.078),skin)
    sweep([(s*.178,.320,.251),(s*.155,.346,.247),(s*.137,.360,.242),(s*.132,.361,.237)],
              [(.022,.021),(.020,.020),(.017,.018),(.010,.012)],skin,9)
    for k in range(3):
        x=s*(.169+.031*k)
        sweep([(x,.316,.240),(x,.340,.222),(x,.343,.193),(x,.321,.182)],
              [(.018,.021),(.020,.022),(.018,.018),(.010,.012)],skin,8)
    sweep([(s*.235,.298,.243),(s*.245,.316,.288),(s*.232,.335,.329)],
          [(.030,.029),(.024,.024),(.014,.015)],skin)
    for i in range(start,len(vertices)):
        x,y,z=vertices[i]
        vertices[i]=(s*.197+(x-s*.197)*1.24,.289+(y-.289)*1.17,.226+(z-.226)*1.23)
    oval((s*.179,.027,.090),(.127,.163,.119),mane,14,6,True)
    oval((s*.179,.159,.048),(.099,.107,.079),fur)
    oval((s*.177,.239,.014),(.110,.107,.049),skin)
    for k in range(4):
        oval((s*(.113+k*.040),.332-.009*k,.011),(.032,.050-.004*k,.030),skin,8,4)
finish('Buste',matte)

# Chaque maillon a un trou et alterne son inclinaison avec celui d'à côté.
def link(center,u,v,a,b):
    u,v=Vector(u).normalized(),Vector(v).normalized()
    perp=u.cross(v).normalized()
    rings=[]
    for i in range(10):
        t=tau*i/10
        pos=Vector(center)+a*cos(t)*u+b*sin(t)*v
        normal=(cos(t)/a*u+sin(t)/b*v).normalized()
        rings.append([pos+.0075*(cos(tau*j/5)*normal+sin(tau*j/5)*perp) for j in range(5)])
    loft(rings,gold,True)

for i in range(22):
    t=tau*i/22
    p=(.207*sin(t),.030+.213*cos(t)+.100*sin(t)**2,.474-.124*cos(t)-.037*cos(t)**4)
    u=Vector((.217*cos(t),-.183*sin(t),.095*sin(t)+.096*cos(t)**3*sin(t))).normalized()
    v=Vector((0,0,1))
    v=(v-u*v.dot(u)).normalized()
    phi=.97 if i%2 else -.16
    link(p,u,v*cos(phi)+u.cross(v)*sin(phi),.037,.018)
link((0,.217,.289),(0,0,1),(1,0,0),.018,.011)
sweep([(-.009,.218,.276),(-.019,.225,.255),(-.018,.229,.226),
       (-.004,.232,.199),(.024,.230,.173),(.059,.220,.155),(.074,.207,.156)],
      [(.009,.009),(.020,.017),(.026,.021),(.029,.023),(.023,.017),(.010,.010),(.004,.004)],gold,12)
finish('Bijou',metal)

pivot=.45
oval((0,-.005,.583),(.190,.149,.174),mane,18,8,True)
for s in (-1,1):
    oval((s*.160,.008,.614),(.045,.037,.054),skin,10,5)
    oval((s*.174,.034,.615),(.021,.012,.030),'93644e',10,5)
# Pointes étagées autour de la nuque et des joues, orientées vers le bas.
for j in range(20):
    t=tau*j/20
    if sin(t)>.62:
        continue
    for level in range(2):
        lock(.158*cos(t),-.005+.120*sin(t),.642-.067*level+.009*sin(3*t),
             .040*cos(t),.039*sin(t),.087+.021*cos(5*t),.043,'99582c' if (j+level)%4==0 else mane)
oval((0,.100,.650),(.156,.068,.086),skin,16,7)
oval((0,.125,.536),(.165,.102,.097),lip,18,7)
# Les commissures remontent en s'enfonçant dans le volume de la joue.
start=len(vertices)
oval((0,.194,.530),(.137,.045,.036),'51322c',20,7)
for i in range(start,len(vertices)):
    x,y,z=vertices[i]
    vertices[i]=(x,y-.025*(x/.137)**2,z+.024*(x/.137)**2)
for s in (-1,1):
    sweep([(s*.099,.220,.551),(s*.096,.228,.543),(s*.089,.228,.536)],
          [(.010,.009),(.010,.008),(.004,.004)],'f3dfc5',8)
start=len(vertices)
oval((0,.180,.567),(.154,.071,.048),skin,20,7)
for i in range(start,len(vertices)):
    x,y,z=vertices[i]
    vertices[i]=(x,y,z+.010*(x/.154)**2)
oval((0,.206,.610),(.060,.049,.035),'b1806c',14,6)
for s in [-1,1]:
    oval((s*.025,.248,.613),(.014,.008,.010),'422b29',10,5)
# La langue se replie sur la lèvre, puis pend en laissant voir son sillon.
tongue=[]
for x,y,z,width,depth in [(.002,.223,.519,.031,.011),(-.003,.243,.525,.047,.015),
                          (-.013,.253,.510,.053,.019),(-.020,.260,.485,.053,.018),
                          (-.021,.265,.459,.048,.016),(-.020,.263,.445,.034,.013),
                          (-.020,.261,.438,.013,.007)]:
    ring=[]
    for j in range(16):
        t=tau*j/16
        groove=.005*max(0,sin(t))**18
        ring.append((x+width*cos(t),y+depth*sin(t)-groove,z))
    tongue.append(ring)
loft(tongue,'e5808b')
sweep([(-.015,.266,.517),(-.020,.272,.495),(-.022,.275,.468)],
      [(.0014,.0014),(.0013,.0013),(.0006,.0006)],'ce6577',5)
sweep([(-.030,.266,.446),(-.033,.268,.432),(-.032,.267,.387),(-.035,.266,.338)],
      [(.004,.004),(.0022,.0022),(.0018,.0018),(.002,.002)],'e4e6d9',6)
oval((-.035,.266,.336),(.0038,.0034,.005),'ebebe3',8,4)
head=finish('Head',matte,pivot=pivot)

# Verres trapézoïdaux arrondis, monture débordante et branches qui épousent les tempes.
for s in [-1,1]:
    outline=[]
    for i in range(24):
        t=tau*i/24
        xx=cos(t); zz=sin(t)
        x=(1 if xx>=0 else -1)*abs(xx)**.53
        z=(1 if zz>=0 else -1)*abs(zz)**.55
        outline.append((x*(.96+.12*z)+.045*z,z))
    def frame(scale,depth):
        return [(s*(.078+.074*scale*x),.190-.029*x+depth,.653+.044*z*scale+.003*x) for x,z in outline]
    loft([frame(.96,-.012),frame(1,0),frame(.96,.012)],black)
    loft([frame(.84,.013),frame(.78,.017)],'37343b')
    # Pupilles ton sur ton derrière le verre teinté.
    start=len(vertices)
    oval((s*.062,.211,.654),(.024,.0025,.026),'222027',10,5)
    for i in range(start,len(vertices)):
        x,y,z=vertices[i]
        vertices[i]=(x,y-.38*(s*x-.062),z)
    # Reflet du ciel, fin et décentré, sur les verres fumés.
    loft([[(s*x,.209-.38*(x-.078)+d,z) for x,z in
           [(.096,.675),(.111,.673),(.082,.648),(.076,.649)]] for d in (0,.001)],'535158')
    sweep([(s*.138,.167,.677),(s*.161,.135,.676),(s*.183,.037,.661),(s*.174,-.005,.643)],
          [(.011,.012),(.011,.013),(.009,.010),(.006,.006)],black,8)
sweep([(-.038,.204,.672),(0,.213,.676),(.038,.204,.672)],
      [(.010,.012),(.009,.010),(.010,.012)],black)
finish('Lunettes',shiny,head,pivot)

# Dessous tourné vers le visage, extrémités relevées et chant de contreplaqué.
def board(x,w,d):
    kick=max(0,(abs(x)-.212)/.079)**1.65*.022
    return (x,-.011-.46*w+.888*d-kick,.739+.275*x+.888*w+.46*d)
# Sections transversales : le grip et la semelle suivent le kick des deux spatules.
stations=[]
for i in range(19):
    t=pi*i/18
    x=-.292*cos(t)
    width=.057*sqrt(max(.001,1-(max(0,abs(x)-.228)/.064)**2))
    stations.append((x,width))
sections=[(-1,-.008),(-.96,-.013),(-.74,-.013),(.74,-.013),(.96,-.013),
          (1,-.008),(1,.007),(.94,.013),(.62,.013),(-.62,.013),(-.94,.013),(-1,.007)]
palette=['df5433','e15c37','463d3c','463d3c','df5433','e5aa65','ac4028',
         'e85734','f2683e','e85734','ac4028','e5aa65']
rows=[[vertex(board(x,w*v,d),color) for (v,d),color in zip(sections,palette)]
      for x,w in stations]
for a,b in zip(rows,rows[1:]):
    for j in range(len(sections)):
        faces.append((a[j-1],a[j],b[j],b[j-1]))
faces.extend([rows[0][::-1],rows[-1]])
for s in [-1,1]:
    x=s*.170
    loft([[board(x+dx,w,d) for dx,w in [(-.019,-.020),(.019,-.020),(.019,.020),(-.019,.020)]]
          for d in (.013,.025)],'646068')
    sweep([board(x,0,.025),board(x,0,.046)],[(.015,.014),(.012,.012)],'837e81')
    sweep([board(x,-.070,.045),board(x,.070,.045)],[(.007,.007)]*2,'aaa7a1')
    for w in [-.065,.065]:
        sweep([board(x,w+dw,.045) for dw in (-.011,-.008,.008,.011)],
              [(.017,.017),(.021,.021),(.021,.021),(.017,.017)],'f7d893',14)
finish('Skateboard',matte,head,pivot)
# Cuire les ombres de contact dans la palette, y compris entre la tête et le buste.
# La distance courte conserve la lisibilité des volumes en lumière ambiante.
bpy.context.view_layer.update()
points,polygons=[],[]
for obj in bpy.context.scene.objects:
    offset=len(points)
    points.extend(obj.matrix_world @ v.co for v in obj.data.vertices)
    polygons.extend(tuple(offset+i for i in face.vertices) for face in obj.data.polygons)
tree=BVHTree.FromPolygons(points,polygons)
for obj in bpy.context.scene.objects:
    attr=obj.data.color_attributes['Palette']
    for v in obj.data.vertices:
        normal=v.normal.normalized()
        if normal.length_squared < .5:
            continue
        tangent,bitangent=axes(normal)
        pos=obj.matrix_world @ v.co
        exposure=0
        for j in range(16):
            h=(j+.5)/16
            angle=j*2.399963
            ray=normal*h+sqrt(1-h*h)*(cos(angle)*tangent+sin(angle)*bitangent)
            hit=tree.ray_cast(pos+normal*.001,ray,.082)[3]
            if hit is not None:
                exposure+=1-hit/.082
        color=attr.data[v.index].color[:]
        attr.data[v.index].color=tuple(c*(1-.64*exposure/16) for c in color[:3])+(1,)
# Décimer avant l'export, en réservant plus de géométrie aux petits maillons.
for obj in bpy.context.scene.objects:
    modifier = obj.modifiers.new('Budget temps réel','DECIMATE')
    modifier.ratio = {'Bijou': .76, 'Head': .69, 'Lunettes': .71, 'Skateboard': .59, 'Buste': .60}[obj.name]
dest=ROOT/'goo-goo-kart/assets/pilotes/dj_alpinus/pilote.glb'
bpy.ops.export_scene.gltf(filepath=str(dest),export_animations=False,export_apply=True)
