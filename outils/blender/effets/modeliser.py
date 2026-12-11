"""Depuis la racine du dépôt : blender -b --threads 4 --python outils/blender/effets/modeliser.py."""
from math import cos, sin, pi
from pathlib import Path
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[3]
CREME, ENCRE, OR = "fff1cf", "24233b", "ffbc38"
ROUGE, ROSE, OLIVE = "e94438", "ff7891", "76834b"
TAU = 2*pi


class Peau:
    """Un groupe rigide, une surface et une couleur par coin de face."""
    def __init__(self):
        self.vertices, self.faces, self.colors = [], [], []
        self.arrondies = set()

    def anneaux(self, rings, couleur, motif=None):
        n = len(rings[0])
        base = len(self.vertices)
        self.vertices.extend(v for ring in rings for v in ring)
        def face(ids, tint):
            self.faces.append(tuple(base+i for i in ids))
            self.colors.append(tint)
        face(reversed(range(n)), couleur)
        for j in range(len(rings)-1):
            for i in range(n):
                a, b = j*n+i, j*n+(i+1)%n
                face((a,b,b+n,a+n), motif(i,j) if motif else couleur)
        face(range((len(rings)-1)*n,len(rings)*n), couleur)

    def profil(self, xy, profil, couleur, n=12, ellipse=1, motif=None):
        self.anneaux([[(xy[0]+r*cos(i*TAU/n), xy[1]+r*ellipse*sin(i*TAU/n), z)
                       for i in range(n)] for z,r in profil], couleur, motif)

    def boule(self, pos, taille, couleur, n=10):
        debut = len(self.faces)
        self.anneaux([[(pos[0]+taille[0]*cos(a)*cos(i*TAU/n),
                        pos[1]+taille[1]*cos(a)*sin(i*TAU/n),pos[2]+taille[2]*sin(a))
                       for i in range(n)] for a in (-1.48,-.86,-.32,.32,.86,1.48)], couleur)
        self.arrondies.update(range(debut + 1, len(self.faces) - 1))

    def tube(self, points, rayons, couleur, n=8):
        rings = []
        for i,(p,r) in enumerate(zip(points,rayons)):
            axis = (Vector(points[min(i+1,len(points)-1)])-Vector(points[max(0,i-1)])).normalized()
            up = Vector((0,0,1)) if abs(axis.z)<.88 else Vector((0,1,0))
            u = axis.cross(up).normalized()
            v = axis.cross(u)
            rings.append([Vector(p)+r*(u*cos(a*TAU/n)+v*sin(a*TAU/n)) for a in range(n)])
        self.anneaux(rings,couleur)

    def prisme(self, bas, haut, couleur):
        self.anneaux([bas,haut],couleur)

    def objet(self, nom):
        mesh = bpy.data.meshes.new(nom)
        mesh.from_pydata(self.vertices,[],self.faces)
        mesh.update()
        attr = mesh.color_attributes.new(name="Palette", type="BYTE_COLOR", domain="CORNER")
        for poly,hexcode in zip(mesh.polygons,self.colors):
            poly.use_smooth = poly.index in self.arrondies
            rgb = [int(hexcode[k:k+2],16)/255 for k in (0,2,4)]
            for idx in poly.loop_indices:
                attr.data[idx].color_srgb = (*rgb,1)
        obj = bpy.data.objects.new(nom,mesh)
        bpy.context.collection.objects.link(obj)
        mesh.materials.append(material)
        return obj


def knacki(m):
    boyau = "e67a65"
    plis = "b7574b"
    # La ligne médiane du boyau décrit un arc, même quand le tir est horizontal.
    def centre(z):
        return .39 * z * z + .08 * z - .17

    sections = [(-.93,.038),(-.89,.12),(-.81,.20),(-.66,.25),(-.39,.27),
                (-.08,.28),(.27,.278),(.53,.267),(.72,.255),(.87,.225),
                (.97,.17),(1.035,.10),(1.07,.043)]
    debut = len(m.faces)
    m.anneaux([[(centre(z)+r*cos(i*TAU/20),r*sin(i*TAU/20),z)
                for i in range(20)] for z,r in sections], boyau)
    m.arrondies.update(range(debut+1,len(m.faces)-1))

    # Les plis convergent sur la ligature de l’extrémité arrondie.
    for i in range(7):
        a = i*TAU/7
        points = [(centre(z)+r*cos(a+t),r*sin(a+t),z)
                  for z,r,t in [(.89,.216,0),(.97,.172,.07),(1.035,.102,.15),(1.07,.043,.19)]]
        m.tube(points,[.003,.009,.010,.004],plis,5)
    x = centre(1.07)
    m.tube([(x,0,1.055),(x+.018,0,1.095),(x+.052,.004,1.136)],
           [.048,.038,.071],plis,8)
    m.boule((x+.056,.004,1.139),(.059,.047,.018),boyau,8)

    # Le damier est imprimé sur une courte manchette au pied de la saucisse.
    m.anneaux([[(centre(z)+r*cos(i*TAU/16),r*sin(i*TAU/16),z)
                for i in range(16)] for z,r in [(-.77,.223),(-.69,.251),(-.61,.26)]],
              ROUGE,lambda i,j: CREME if (i+j)%2 else ROUGE)
    x = centre(-.85)
    m.profil((x,0),[(-.99,.105),(-.95,.15),(-.865,.12)],"874b48")
    m.profil((x,0),[(-1.22,.012),(-1.08,.074),(-.98,.096)],OR,8)
    for i in range(3):
        a=i*TAU/3
        def fin(w):
            return [(x+r*cos(a)-w*sin(a),r*sin(a)+w*cos(a),z) for r,z in
                    ((.115,-.91),(.32,-.96),(.34,-.92),(.27,-.78),(.18,-.72))]
        m.prisme(fin(-.025),fin(.025),ROUGE)


def mine(m):
    m.profil((0,0),[(.05,.48),(.13,.74),(.22,.80),(.29,.80),(.41,.70),(.48,.49)],ENCRE,16,
             motif=lambda i,j: ("655484" if j==3 else "473950") if j!=2 else ("37f5d2" if i%4<2 else "b742a7"))
    m.profil((0,0),[(.45,.42),(.53,.43),(.67,.31),(.70,.21)],"db2985",8)
    for i in range(8):
        a=i*TAU/8
        m.profil((.56*cos(a),.56*sin(a)),[(.415,.082),(.47,.08),(.49,.055)],OR,4)
    for x,y,z in [(-.30,0,.72),(.27,.13,.78),(.10,-.18,.86)]:
        m.profil((x,y),[(z-.055,.09),(z+.055,.09)],"43ffe3",4)


def drone(m):
    m.profil((0,0),[(-.22,.31),(-.15,.42),(.11,.47),(.23,.36),(.26,.26)],OLIVE,10,1.32)
    for x in (-.19,.19):
        for y in (-.30,-.20,-.10):
            m.tube([(x-.055,y,.258),(x+.055,y,.258)],[.016,.016],ENCRE,5)
    m.boule((0,.48,.01),(.27,.18,.12),ENCRE)
    m.boule((0,.62,.03),(.13,.06,.073),"ff4434")
    m.boule((0,.13,-.23),(.25,.23,.17),"394238")
    for x in (-.10,.10):
        m.tube([(x,.21,-.26),(x,.33,-.46)],[.063,.073],ENCRE)
    star=[((.20 if i%2==0 else .09)*sin(-i*pi/5),(.20 if i%2==0 else .09)*cos(-i*pi/5),.265) for i in range(10)]
    m.prisme(star,[(x,y,z+.012) for x,y,z in star],CREME)
    for x in (-.85,.85):
        for y in (-.65,.65):
            m.tube([(x*.30,y*.38,-.04),(x*.70,y*.75,.04),(x,y,.11)],[.12,.095,.085],OLIVE)
            m.profil((x,y),[(.06,.105),(.19,.15),(.26,.11)],ENCRE)


def helice(m):
    for s in (-1,1):
        poly=[(s*x,s*y,0) for x,y in [(0,-.045),(.22,-.09),(.48,-.04),(.47,.035),(.20,.065),(0,.045)]]
        m.prisme(poly,[(x,y,z+.034) for x,y,z in poly],"343c42")
    m.profil((0,0),[(.025,.082),(.09,.045)],OR)


def tortue(m):
    m.boule((0,-.09,0),(.46,.51,.31),"36334d")
    m.boule((0,-.22,.15),(.49,.48,.30),"598843",12)
    m.profil((0,-.22),[(.37,.22),(.44,.16)],"86ad42",6)
    m.boule((0,.40,.20),(.30,.30,.29),"a8be61")
    m.boule((0,.59,.14),(.27,.18,.14),"c7cf79")
    for s in (-1,1):
        m.boule((s*.14,.628,.275),(.143,.064,.092),ENCRE,8)
        m.tube([(s*.36,.20,.01),(s*.47,.39,-.07)],[.135,.12],"414565")
        for d in (-.034,.034):
            m.tube([(s*.39+d,.21,.13),(s*.48+d,.39,.044)],[.014,.014],CREME,5)
        m.boule((s*.29,-.47,-.15),(.17,.24,.13),"ce9a55",8)
    for s in (-1,1):
        m.tube([(s*.10,.685,.24),(s*.20,.665,.298)],[.009,.013],"879e9c",5)
        m.boule((s*.115,.738,.17),(.024,.018,.016),"4b6742",6)
    m.tube([(-.07,.65,.29),(.07,.65,.29)],[.024,.024],ENCRE)
    m.profil((0,.40),[(.40,.41),(.45,.44),(.47,.29),(.51,.28),(.56,.28),(.66,.23),(.69,.17)],ENCRE,12,.87,
             motif=lambda i,j: OR if j==3 else ENCRE)


def remy(m):
    m.boule((0,-.13,0),(.34,.38,.38),"b77643")
    m.boule((0,.10,-.025),(.30,.22,.33),"39a69a")
    m.boule((0,.17,.28),(.39,.30,.31),"d99859")
    for s in (-1,1):
        m.boule((s*.34,.11,.48),(.16,.095,.19),"ad653e",8)
        m.boule((s*.36,.18,.50),(.106,.04,.12),ROSE,8)
        m.boule((s*.145,.417,.33),(.055,.042,.068),ENCRE,8)
        m.boule((s*.16,.447,.36),(.017,.014,.018),CREME,6)
        m.boule((s*.105,.425,.21),(.13,.12,.10),"ffdaaa",8)
        m.boule((s*.28,.14,-.12),(.09,.14,.10),"f4ad80",8)
    for side in (-1,1):
        for h in (0,.055):
            m.tube([(side*.16,.47,.21),(side*.31,.47,.23+h),(side*.43,.44,.21+h)],
                   [.012,.009,.004],CREME,5)
    for x in (-.044,.044):
        m.boule((x,.49,.136),(.042,.032,.055),CREME,6)
    for x in (-.12,.12):
        m.boule((x,.296,-.105),(.028,.016,.028),OR,6)
    m.boule((0,.53,.27),(.085,.062,.059),"ab515d",8)
    m.profil((0,.16),[(.48,.24),(.64,.26),(.67,.23)],CREME)
    for x,y in [(-.16,.16),(0,.27),(.16,.16),(0,.04)]:
        m.boule((x,y,.70),(.19,.18,.14),"fff7dd",8)
    m.tube([(0,-.4,-.14),(.05,-.65,-.08),(.20,-.77,.03),(.28,-.73,.14)],[.07,.060,.045,.02],ROSE)
    m.tube([(-.20,.26,.04),(.18,.26,.04)],[.047,.047],ROUGE)


def bouteille(m):
    m.profil((0,0),[(0,.16),(.055,.21),(.14,.20),(.18,.18),(.26,.20),(.51,.20),(.57,.19),(.70,.098),(.77,.093),(.78,.11),(.86,.11)],"44c4ae",14,
             motif=lambda i,j: (OR if j==9 else CREME if j in (3,5) else "25818b" if j==4 else "58dfbf"))
    # L’écusson se lit aussi bien de l’avant que depuis la caméra de poursuite.
    for side in (-1,1):
        m.boule((0,side*.193,.385),(.115,.023,.101),"146478",10)
        m.tube([(-.067,side*.213,.36),(-.012,side*.221,.40),(.024,side*.218,.373),
                (.069,side*.213,.418)],[.017,.020,.019,.012],CREME,6)
        for x,z in [(-.045,.425),(.015,.444)]:
            m.boule((x,side*.213,z),(.014,.009,.014),"a8f4ce",6)



def manche(m):
    m.tube([(0,0,0),(.07,0,.018),(.31,0,.056),(.46,0,.04),(.50,0,.037)],[.18,.235,.215,.18,.18],"5fae2f")
    m.tube([(.14,0,.031),(.19,0,.038)],[.240,.235],"f3e58a")
    m.tube([(.27,0,.053),(.32,0,.055)],[.227,.222],"f3e58a")
    m.tube([(.40,0,.045),(.45,0,.041)],[.204,.199],"f3e58a")
    m.tube([(.44,0,.04),(.54,0,.085),(.76,0,.09),(1,0,.08)],[.14,.176,.153,.12],"5fae2f")


def gant(m):
    m.tube([(-.17,0,.08),(-.11,0,.08),(-.05,0,.08)],[.175,.19,.16],"f3e58a")
    m.boule((.06,0,.08),(.217,.193,.18),"ffffff")
    for i in range(3):
        m.boule((.20,(i-1)*.11,.095),(.092,.077,.135),"fff9ef",8)
    m.boule((.015,.17,.14),(.105,.12,.102),CREME,8)


def carbo(m):
    m.boule((0,-.11,.30),(.47,.59,.25),"af4326")
    m.boule((0,.43,.48),(.31,.28,.31),"fba55b")
    m.boule((0,.43,.65),(.33,.29,.16),"d95729")
    for s in (-1,1):
        m.boule((s*.123,.675,.50),(.108,.065,.114),CREME,8)
        m.boule((s*.106,.729,.49),(.047,.024,.062),ENCRE,8)
        m.tube([(s*.05,.66,.61),(s*.14,.65,.64),(s*.21,.615,.616)],[.024,.031,.016],"793b26")
        m.tube([(s*.22,.59,.65),(s*.28,.56,.52),(s*.28,.55,.44)],[.073,.052,.025],"df6628")
        m.tube([(s*.33,.20,.35),(s*.51,.46,.25),(s*.47,.83,.25)],[.16,.14,.10],"d56830")
        m.boule((s*.47,.92,.25),(.14,.20,.095),"ffb763",8)
        m.tube([(s*.22,-.40,.30),(s*.29,-.66,.25),(s*.34,-.88,.41)],[.17,.145,.105],"873e34")
        m.boule((s*.34,-.91,.44),(.14,.19,.10),"ffb45c",8)
    for x,y,z in [(-.27,-.20,.50),(.23,-.33,.49),(.22,.04,.51)]:
        m.boule((x,y,z),(.068,.056,.026),"fabc53",6)
    m.tube([(-.105,.671,.375),(0,.70,.346),(.106,.668,.389)],[.018,.021,.015],"8b4028")
    m.boule((0,.68,.39),(.076,.056,.057),"de7c38",8)
    m.tube([(-.16,-.33,.50),(-.13,-.12,.55),(.02,.05,.54),(.09,.17,.51)],[.045,.060,.052,.025],"ffab51")


def flaque(m):
    n = 48
    rings = []
    for fraction,z in [(.92,.018),(1,.042),(.95,.075),(.70,.10),(.62,.11),(.02,.13)]:
        ring = []
        for i in range(n):
            a = i*TAU/n
            r = 1+.115*cos(5*a)+.069*sin(7*a+.3)+.043*cos(9*a)
            ring.append((2.30*r*fraction*cos(a),1.85*r*fraction*sin(a),z))
        rings.append(ring)
    m.anneaux(rings,"95bd35",lambda i,j: ["617d29","86a624","a3c62d","d7e74b","c7dd43"][j])
    for x,y in [(1.35,.17),(-.98,.63),(-.48,-.82),(.36,.79)]:
        m.boule((x,y,.11),(.19,.13,.076),"e5ed77",8)


bpy.ops.wm.read_factory_settings(use_empty=True)
material = bpy.data.materials.new("Émail peint")
material.use_nodes = True
nodes = material.node_tree.nodes
paint = nodes.new("ShaderNodeVertexColor")
paint.layer_name = "Palette"
shader = nodes.get("Principled BSDF")
material.node_tree.links.new(paint.outputs["Color"],shader.inputs["Base Color"])
shader.inputs["Roughness"].default_value = .46

for name,build in [("knacki",knacki),("mine",mine),("drone",drone),("helice",helice),("sbire",tortue),
                   ("remy",remy),("bouteille",bouteille),("manche",manche),("gant",gant),("carbo",carbo),("flaque",flaque)]:
    skin = Peau()
    build(skin)
    obj = skin.objet(name)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    target = ROOT/"goo-goo-kart/assets/effets"/name/(name+".glb")
    target.parent.mkdir(parents=True,exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(target),export_format="GLB",use_selection=True,
                              export_attributes=False,export_texcoords=False,export_animations=False)
    print(name,sum(len(p.vertices)-2 for p in obj.data.polygons),"triangles")
