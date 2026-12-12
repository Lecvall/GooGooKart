"""blender -b -P outils/blender/venerarbre/lance_glands.py"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from generer_venerarbre import (Piece, Vector, gland, exporter, ENCRE, ARDOISE, BOIS,
                                ECORCE, CUIR, OR, LAITON, CREME, POMME, CITRON, MENTHE)


def fusil():
    p = Piece()
    # Crosse en bois et poignée en liège encadrant la culasse.
    # Deux branches ajourent la crosse et rejoignent le talon de liège.
    p.tube((0, .136, .080), (0, .121, .238), .037, .025, BOIS)
    p.tube((0, .037, .067), (0, .056, .239), .023, .020, CUIR)
    p.flanc([(.146, .219), (.139, .254), (.027, .255), (.024, .226)],
            .039, [BOIS, CUIR, BOIS])
    for y in (.057, .104):
        p.tube((0, y, .245), (0, y+.014, .245), .041, .041, OR)
    p.flanc([(.084, .054), (.078, -.06), (.02, -.04), (-.103, .023),
             (-.091, .093), (-.059, .095)], .042, [CUIR, ECORCE, CUIR])
    p.flanc([(.165, .16), (.188, .071), (.173, -.20), (.13, -.245),
             (.043, -.20), (.037, .081)], .063, [BOIS, CUIR, BOIS])
    # Canon en forme de calice, avec bouche creusée et lèvre dorée.
    profil = [(.064, .068), (-.118, .080), (-.136, .074), (-.158, .078),
              (-.18, .076), (-.20, .09), (-.318, .101), (-.331, .103),
              (-.39, .083), (-.437, .086), (-.475, .11), (-.505, .11),
              (-.509, .087), (-.494, .077), (-.476, .066)]
    p.fuseau("z", [((0, .119, z), r * .62, r * .68) for z, r in profil],
              [POMME, LAITON, OR, ENCRE, ENCRE, POMME, OR, MENTHE,
               POMME, ARDOISE, OR, CREME, ENCRE, ARDOISE], 12)
    # Plaques en ogive et nervure bronze le long du fût.
    for sens in (-1, 1):
        p.flanc([(.163, -.179), (.157, -.275), (.116, -.371),
                 (.102, -.285), (.117, -.191)], .008,
                [MENTHE, POMME, MENTHE], sens * .054)
        p.tube((sens * .062, .136, -.203), (sens * .062, .125, -.311),
               .005, .002, CREME, 5)
        p.flanc([(.144, .086), (.147, -.07), (.071, -.112), (.073, .06)],
                .008, [BOIS, ECORCE, BOIS], sens * .066)
        for z in (.055, -.049):
            p.tube((sens * .07, .107, z), (sens * .077, .107, z), .009, .008, OR)
    # Gland de recharge et hausse à fourche, lisibles depuis la caméra.
    p.tube((0, .165, -.095), (-.089, .175, -.095), .038, .042, LAITON)
    for z in (-.085, -.175, -.265):
        gland(p, -.060, .146, z, .053)
    for z in (-.17, -.25, -.33):
        p.flanc([(.174, z+.04), (.208, z+.012), (.214, z-.044),
                 (.176, z-.021)], .014, [CITRON, POMME, MENTHE], .021)
    for x in (-.032, .032):
        p.tube((x, .171, .076), (x, .222, .073), .012, .009, LAITON)
        p.tube((x, .222, .073), (x, .229, .073), .010, .009, CITRON)
    p.tube((0, .169, -.443), (0, .251, -.445), .012, .007, MENTHE)
    # Pontet ouvert et détente courbe.
    for a, b in [((0, .047, -.094), (0, -.048, -.084)),
                 ((0, -.048, -.084), (0, -.049, .004)),
                 ((0, .041, -.043), (0, .001, -.023))]:
        p.tube(a, b, .009, .008, LAITON)
    p.objet("LanceGlands")
    # Les mains FPS s'arrêtent aux manchettes. À la troisième personne,
    # les véritables mains du pilote occupent les mêmes prises.
    gants = Piece()
    for centre, coude in [((.030, -.009, .032), (.137, -.108, .131)),
                          ((-.058, .058, -.245), (-.174, -.087, -.091))]:
        a, b = Vector(centre), Vector(coude)
        gants.tube(a, a.lerp(b, .235), .048, .050, CUIR)
        gants.tube(a.lerp(b, .32), a.lerp(b, .55), .056, .058, ECORCE)
        gants.tube(a.lerp(b, .52), a.lerp(b, .61), .058, .06, OR)
        gants.tube(a.lerp(b, .60), b, .06, .074, POMME)
        gants.tube(b, b + Vector((-.11 if a.x < 0 else .09, -.20, .24)),
                   .074, .089, POMME)
        # Doigts refermés sur la poignée et pouce en opposition.
        cote = -1 if a.x < 0 else 1
        gants.tube(a + Vector((cote*.038, .006, .015)),
                   a + Vector((cote*.025, .049, -.018)), .018, .013, OR)
        for i in range(3):
            gants.tube((a.x + cote*.044, a.y + .012, a.z + .026 - i * .027),
                       (a.x + cote*.009, a.y + .036, a.z + .026 - i * .027),
                       .017, .014, BOIS)
    gants.objet("GantsFPS")


if __name__ == "__main__":
    exporter("lance_glands", fusil)
