"""Depuis la racine : blender -b --threads 4 --python outils/blender/remy/modeliser.py"""
import math
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

DEST = Path(__file__).resolve().parents[3] / "goo-goo-kart/assets/pilotes/remy"
FUR, LIGHT, PINK = "ce955d", "f5cf9a", "dd9f91"
INK, WHITE, FOLD, GOLD = "372635", "f9f6ec", "c4cbd0", "db9e45"
low = False
verts, faces, colors = [], [], []


def rings(rows, color):
    """Relie des sections fermées de même résolution avec deux fonds."""
    start = len(verts)
    n = len(rows[0])
    for row in rows:
        verts.extend(row)
        colors.extend([color] * n)
    faces.append(tuple(reversed(range(start, start + n))))
    for j in range(len(rows) - 1):
        for i in range(n):
            a = start + j*n+i
            b = start + j*n+(i+1)%n
            faces.append((a, b, b+n, a+n))
    end = start + (len(rows)-1)*n
    faces.append(tuple(range(end, end+n)))


def lathe(color, sections, n, pleats=0):
    # Chaque section indique centre, rayons, amplitude des plis de tissu.
    rows = []
    for x, y, z, rx, ry, amp in sections:
        row = []
        for i in range(n):
            a = 2*math.pi*i/n
            r = 1 + amp*math.cos(pleats*a)
            row.append((x+rx*r*math.cos(a), y+ry*r*math.sin(a), z))
        rows.append(row)
    rings(rows, color)


def oval(color, center, size, tilt=0, fine=False):
    x,y,z = center
    rx,ry,rz = size
    n,m = ((4,3) if fine else (7,3)) if low else ((9,4) if fine else (15,8))
    rows = []
    for j in range(m):
        lat = math.pi*((j+.12)/(m-.76)-.5)
        row=[]
        for i in range(n):
            a=2*math.pi*i/n
            dx, dz = rx*math.cos(lat)*math.cos(a), rz*math.sin(lat)
            row.append((x+dx*math.cos(tilt)+dz*math.sin(tilt),
                        y+ry*math.cos(lat)*math.sin(a), z-dx*math.sin(tilt)+dz*math.cos(tilt)))
        rows.append(row)
    rings(rows,color)


def tube(color, path, n=None):
    """Sections normales à la tangente, rayon variable pour une extrémité effilée."""
    n = n or (3 if low else 7)
    points=[Vector(p[:3]) for p in path]
    tangent=(points[1]-points[0]).normalized()
    u=tangent.orthogonal().normalized()
    rows=[]
    for i,(p,data) in enumerate(zip(points,path)):
        t=(points[min(i+1,len(path)-1)]-points[max(i-1,0)]).normalized()
        u=(u-t*u.dot(t)).normalized()
        v=t.cross(u)
        rows.append([p+data[3]*(u*math.cos(2*math.pi*k/n)+v*math.sin(2*math.pi*k/n)) for k in range(n)])
    rings(rows,color)


def head():
    oval(FUR,(0,-.005,.49),(.158,.157,.15))
    # Museau qui avance en coin, plus clair sur les deux babines.
    oval(FUR,(0,.116,.473),(.126,.218,.101))
    oval(INK,(0,.158,.415),(.064,.061,.049),fine=True)
    oval("de8f85",(0,.193,.385),(.037,.045,.02),fine=True)
    for s in (-1,1):
        oval(FUR,(s*.133,-.049,.636),(.075,.044,.153),s*.57)
        oval(PINK,(s*.138,-.017,.648),(.05,.022,.108),s*.57)
        oval(LIGHT,(s*.052,.245,.461),(.068,.102,.056))
        lathe("fff1c7",[(s*.026,.282,z,.022,ry,0) for z,ry in
              [(.369,.009),(.376,.016),(.43,.019)]],5 if low else 6)
        oval("9e785a",(s*.095,.079,.593),(.109,.1,.132),s*.11)
        oval("fff9e7",(s*.096,.097,.598),(.106,.102,.127),s*.11)
        oval(INK,(s*.124,.188,.624),(.023,.017,.041),s*.13,True)
        if not low:
            oval("ffffff",(s*.124-.005,.201,.639),(.007,.005,.01),fine=True)
        for k in range(2 if low else 3):
            tube("755341",[(s*.095,.257,.473+.008*k,.0038),
                (s*.152,.272,.463+.021*k,.003),(s*(.203+.01*k),.276,.452+.032*k,.0007)],3)
    oval("694544",(0,.344,.487),(.039,.025,.023),fine=True)
    if not low:
        tube("bd8957",[(-.038,.251,.404,.005),(-.088,.303,.395,.005),(-.141,.342,.389,.002)],5)
    # Toque haute à bande cintrée, plis verticaux et couronne lobée.
    lathe(WHITE,[(0,-.049,z,rx,rx*.83,amp) for z,rx,amp in [
        (.672,.101,0),(.714,.103,0),(.763,.101,.03),(.828,.113,.065),
        (.863,.158,.085),(.903,.176,.085),(.948,.165,.08),(.974,.133,.05),
        (.981,.079,.03)]],15 if low else 48,6)
    lathe(FOLD,[(0,-.049,z,r,r*.83,0) for z,r in [(.674,.105),(.684,.106),(.689,.104)]],12 if low else 24)
    if not low:
        for a in (.6,1.3,1.95,2.55,4.0,5.25):
            tube("dddcd4",[(rx*math.cos(a),-.049+rx*.83*math.sin(a),z,r)
                 for z,rx,r in [(.707,.103,.001),(.758,.105,.003),
                                (.821,.118,.004),(.855,.147,.001)]],3)
    # Souris grise qui soulève le côté du bandeau.
    debut_rat = len(verts)
    oval("888594",(.078,.013,.708),(.035,.035,.031),fine=True)
    oval("aaa2ac",(.085,.04,.704),(.026,.031,.018),fine=True)
    for s in (-1,1):
        oval("b9a2ad",(.077+s*.023,.016,.735),(.014,.009,.019),s*.3,True)
        oval(INK,(.079+s*.015,.042,.717),(.005,.005,.006),fine=True)
    oval(PINK,(.087,.069,.704),(.008,.006,.006),fine=True)
    # Le nez passe devant le bandeau, au-dessus du globe de l'œil.
    verts[debut_rat:] = [(x+.008,y+.042,z+.041) for x,y,z in verts[debut_rat:]]


def body(standing):
    lathe(WHITE,[(0,0,z,rx,ry,0) for z,rx,ry in [
        (-.029,.11,.08),(-.012,.169,.125),(.045,.201,.155),(.13,.21,.159),
        (.21,.193,.15),(.28,.158,.127),(.339,.111,.092),(.365,.075,.062)]],12 if low else 28)
    tube(FOLD,[(-.037,.144,.012,.004),(-.04,.157,.096,.005),(-.045,.153,.195,.005),
               (-.051,.137,.257,.006),(.004,.126,.284,.006),(.068,.079,.335,.008)])
    for z,y in [(.074,.16),(.141,.159),(.211,.148)]:
        for x in ((-.023,) if low else (-.023,.045)):
            oval("674e43",(x,y-.003,z),(.011,.009,.011),fine=True)
    tube(GOLD,[(.077,.121,.258,.009),(.128,.096,.265,.009)])
    for s in (-1,1):
        hand=(s*.245,.13,.205) if standing else (s*.145,.314,.215)
        if standing and s < 0:
            hand=(-.114,.244,.391)
        tube(WHITE,[(s*.114,0,.306,.054),(s*.166,.009,.284,.059),(s*.2,.04,.235,.047)])
        tube(LIGHT,[(s*.19,.035,.243,.027),(s*.249,.042,.147,.024),
                    (hand[0],hand[1],hand[2],.019)])
        oval(LIGHT,hand,(.031,.037,.034),fine=True)
        for i in range(3 if not low else 2):
            oval(PINK,(hand[0]+s*(i-1)*.014,hand[1]+.022,hand[2]-.003),(.009,.021,.022),fine=True)
        foot=(s*.175,.019,-.296) if standing else (s*.15,.36,.025)
        knee=(s*.175,-.037,-.14) if standing else (s*.172,.214,.107)
        tube(FUR,[(s*.11,0,0,.038),(*knee,.026),(*foot,.021)])
        oval(LIGHT,foot,(.061,.093,.037),s*.18)
        for i in range(3):
            oval(PINK,(foot[0]+(i-1)*.034,foot[1]+.06,foot[2]+.003),
                 (.021,.045-abs(i-1)*.007,.022),fine=True)
    if standing and not low:
        for s in (-1,1):
            tube("a0ac71",[(s*.215,.074,-.25,.002),(s*.225,.074,-.228,.003),
                           (s*.212,.074,-.205,.003),(s*.224,.074,-.183,.0007)],4)
    if standing:
        tube("975733",[(.233,.09,.181,.009),(.275,.22,.232,.012),(.31,.33,.278,.016)])
        oval("c98b54",(.312,.348,.283),(.033,.06,.017))
    # Contour en S derrière le siège, pointe sombre en pinceau.
    path=[(.02,-.102,.027,.023),(.083,-.219,.053,.024),(.153,-.321,.109,.021),
          (.207,-.39,.217,.022),(.239,-.424,.384,.023),(.264,-.46,.518,.026),
          (.291,-.496,.595,.028),(.326,-.527,.621,.034),(.358,-.55,.604,.038),
          (.38,-.568,.552,.031),(.386,-.58,.489,.019),(.377,-.585,.435,.002)]
    debut_queue = len(verts)
    tube(FUR,path)
    # Une seule peau pour maintenir la continuité à la naissance de la mèche.
    jonction = debut_queue + 7 * (3 if low else 7)
    colors[jonction:] = ["9e653c"] * (len(colors) - jonction)
    if not low:
        for i in range(4):
            x=.344+.009*i
            tube("b57a44",[(x,-.538,.592,.013),(x+.009,-.559,.543,.014),
                           (x+.004,-.574,.497-.012*i,.001)],5)


def export(name):
    mesh=bpy.data.meshes.new(name)
    # La main à la cuillère et la queue sont à droite sur le dessin de face.
    mesh.from_pydata([(-x,y,z) for x,y,z in verts],[],faces)
    attr=mesh.color_attributes.new(name="Teintes",type="BYTE_COLOR",domain="POINT")
    for item,color in zip(attr.data,colors):
        item.color_srgb=tuple(int(color[i:i+2],16)/255 for i in (0,2,4))+(1,)
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth=True
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    mesh.materials.append(mat)
    mesh.calc_loop_triangles()
    print(name,len(mesh.loop_triangles),"triangles",flush=True)
    bpy.ops.export_scene.gltf(filepath=str(DEST/(name+".glb")),use_selection=True,
                              export_format="GLB",export_yup=True)
    bpy.data.objects.remove(obj,do_unlink=True)
    verts.clear()
    faces.clear()
    colors.clear()


mat=bpy.data.materials.new("PorcelaineEtFourrure")
mat.use_nodes=True
bsdf=mat.node_tree.nodes.get("Principled BSDF")
vc=mat.node_tree.nodes.new("ShaderNodeVertexColor")
vc.layer_name="Teintes"
mat.node_tree.links.new(vc.outputs["Color"],bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value=.79
head()
# Pivot du rig à hauteur de cou.
verts[:]=[(x,y,z-.42) for x,y,z in verts]
export("tete")
body(False)
export("assis")
body(True)
export("debout")
low=True
body(True)
debut_tete = len(verts)
head()
verts[debut_tete:] = [(-x,-y,z) for x,y,z in verts[debut_tete:]]
export("miniature")
