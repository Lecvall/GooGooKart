#!/usr/bin/env python3
"""Dessine les deux textures cartoon de la route qui défile dans les menus.

Aplats vifs et contours épais. Les deux images se répètent sans raccord.
Lancer : python3 outils/generer_route.py
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

SORTIE = Path(__file__).resolve().parent.parent / "goo-goo-kart/ui/vitrine"
MOTIF = 12.0      # longueur de la route avant répétition, en mètres (voir parametres.gd)
LARGEUR = 6.4     # largeur de la route, herbe des bords comprise
CARRE = 6.0       # côté du carré d'herbe
LISSAGE = 2       # dessine en plus grand, puis réduit

TRAIT = "#26303f"
BITUME, BITUME_CLAIR, BITUME_SOMBRE = "#727a98", "#7d86a5", "#626985"
CREME, JAUNE, ROUGE, ROUGE_CLAIR, OMBRE_CREME = "#fff4d7", "#ffd23f", "#f0483e", "#ff7a66", "#e3d2a8"
HERBE, HERBE_CLAIRE, HERBE_SOMBRE, HERBE_TRAIT = "#74cc45", "#86da52", "#55ad37", "#2f6b33"
VOMI, VOMI_CLAIR = "#4cc93a", "#97ee6b"

alea = random.Random(11)


class Toile:
    """Un rectangle en mètres, qui boucle dans sa longueur (et dans sa largeur si besoin)."""

    def __init__(self, largeur, longueur, px, boucle_x=False):
        self.px, self.largeur, self.longueur = px * LISSAGE, largeur, longueur
        self.taille = (round(largeur * px), round(longueur * px))
        self.image = Image.new("RGB", (self.taille[0] * LISSAGE, self.taille[1] * LISSAGE), BITUME)
        self.crayon = ImageDraw.Draw(self.image)
        self.decalages = [(i, j) for i in ((-1, 0, 1) if boucle_x else (0,)) for j in (-1, 0, 1)]

    def _copies(self, points):
        for i, j in self.decalages:
            yield [((x + i * self.largeur) * self.px, (z + j * self.longueur) * self.px) for x, z in points]

    def forme(self, points, couleur, trait=None, epaisseur=0.05):
        for copie in self._copies(points):
            if trait:
                self._ligne(copie + copie[:2], trait, epaisseur * 2)
        for copie in self._copies(points):
            self.crayon.polygon(copie, fill=couleur)

    def ligne(self, points, couleur, epaisseur):
        for copie in self._copies(points):
            self._ligne(copie, couleur, epaisseur)

    def _ligne(self, points, couleur, epaisseur):
        e = max(1, round(epaisseur * self.px))
        self.crayon.line(points, fill=couleur, width=e, joint="curve")
        for x, y in (points[0], points[-1]):
            self.crayon.ellipse((x - e / 2, y - e / 2, x + e / 2, y + e / 2), fill=couleur)

    def enregistrer(self, nom):
        chemin = SORTIE / f"{nom}.webp"
        self.image.resize(self.taille, Image.LANCZOS).save(chemin, quality=90, method=6)
        print(nom, self.taille, chemin.stat().st_size, "octets")


def tache(x, z, rx, rz, creux=0.12, bosses=5):
    """Contour mou, comme une flaque."""
    phases = [alea.uniform(0, math.tau) for _ in range(2)]
    points = []
    for i in range(72):
        a = i / 72 * math.tau
        r = 1 + creux * math.sin(bosses * a + phases[0]) + creux / 2 * math.sin((bosses - 2) * a + phases[1])
        points.append((x + rx * r * math.cos(a), z + rz * r * math.sin(a)))
    return points


def pave(x0, z0, x1, z1, rayon):
    points = []
    for cx, cz, debut in ((x1 - rayon, z1 - rayon, 0), (x0 + rayon, z1 - rayon, 1),
                          (x0 + rayon, z0 + rayon, 2), (x1 - rayon, z0 + rayon, 3)):
        for i in range(7):
            a = (debut + i / 6) * math.pi / 2
            points.append((cx + rayon * math.cos(a), cz + rayon * math.sin(a)))
    return points


def tondre(t, x0, x1):
    """Bandes de tonte : deux verts qui alternent tous les 1,5 m."""
    for i in range(round(t.longueur / 1.5)):
        t.forme([(x0, i * 1.5), (x1, i * 1.5), (x1, i * 1.5 + 1.5), (x0, i * 1.5 + 1.5)],
                HERBE if i % 2 else HERBE_CLAIRE)


def touffe(t, x, z, e=1.0):
    for dx, h in ((-0.09, 0.16), (0.0, 0.25), (0.09, 0.17)):
        t.ligne([(x + dx * 0.5 * e, z), (x + dx * 1.5 * e, z - h * e)], HERBE_SOMBRE, 0.05 * e)


def fleur(t, x, z, couleur):
    for k in range(5):
        a = k / 5 * math.tau
        t.forme(tache(x + 0.075 * math.cos(a), z + 0.075 * math.sin(a), 0.055, 0.055, 0), couleur, HERBE_TRAIT, 0.016)
    for k in range(5):
        a = k / 5 * math.tau
        t.forme(tache(x + 0.075 * math.cos(a), z + 0.075 * math.sin(a), 0.055, 0.055, 0), couleur)
    t.forme(tache(x, z, 0.045, 0.045, 0), JAUNE if couleur != JAUNE else CREME)


def route():
    t = Toile(LARGEUR, MOTIF, 160)
    m = LARGEUR / 2
    for _ in range(16):
        t.forme(tache(m + alea.uniform(-2, 2), alea.uniform(0, MOTIF), alea.uniform(0.35, 0.8), alea.uniform(0.25, 0.5)),
                BITUME_SOMBRE if _ % 4 == 0 else BITUME_CLAIR)
    for _ in range(26):      # cailloux
        x, z, r = m + alea.uniform(-2.1, 2.1), alea.uniform(0, MOTIF), alea.uniform(0.03, 0.06)
        t.forme(tache(x, z + 0.02, r, r, 0.05), BITUME_SOMBRE)
        t.forme(tache(x, z, r * 0.9, r * 0.7, 0.05), "#99a2bf")
    for x, z in ((-0.1, 1.0), (1.7, 4.6), (-1.8, 7.2), (0.3, 9.6)):      # fissures
        points, a = [(m + x, z)], alea.uniform(0, math.tau)
        for _ in range(5):
            b = a + alea.uniform(-0.9, 0.9)
            points.append((points[-1][0] + 0.22 * math.cos(b), points[-1][1] + 0.22 * math.sin(b)))
        t.ligne(points, TRAIT, 0.045)
        b = a + 1.2
        t.ligne([points[2], (points[2][0] + 0.2 * math.cos(b), points[2][1] + 0.2 * math.sin(b))], TRAIT, 0.035)

    # Une rustine à vis.
    t.forme(pave(m + 1.4, 1.9, m + 2.05, 2.6, 0.1), "#8f97b5", TRAIT)
    for x in (1.53, 1.92):
        for z in (2.03, 2.47):
            t.forme(tache(m + x, z, 0.04, 0.04, 0), TRAIT)

    # Tirets jaunes et lignes de rive.
    for cote in (-1, 1):
        for i in range(4):
            x, z = m + cote * 1.08, i * 3.0 + 0.4
            t.forme(pave(x - 0.085, z, x + 0.085, z + 1.5, 0.08), JAUNE, TRAIT, 0.045)
        x = m + cote * 2.2
        t.forme([(x - 0.06, 0), (x + 0.06, 0), (x + 0.06, MOTIF), (x - 0.06, MOTIF)], CREME)

    # GooGoo est passé par là.
    x, z = m - 1.55, 10.0
    t.forme(tache(x, z, 0.5, 0.38, 0.17, 6), VOMI, TRAIT)
    for dx, dz, r in ((0.72, 0.3, 0.1), (-0.5, 0.55, 0.08), (0.5, -0.52, 0.07)):
        t.forme(tache(x + dx, z + dz, r, r, 0.04), VOMI, TRAIT)
    for dx, dz, r in ((-0.15, -0.1, 0.1), (0.15, 0.08, 0.06)):
        t.forme(tache(x + dx, z + dz, r, r * 0.8, 0), VOMI_CLAIR)

    for cote in (-1, 1):
        def bande(a, b, couleur, z0=0.0, z1=MOTIF):
            t.forme([(m + cote * a, z0), (m + cote * b, z0), (m + cote * b, z1), (m + cote * a, z1)], couleur)
        bande(2.46, 3.2, TRAIT)
        for i in range(16):      # gros vibreur
            z, rouge = i * 0.75, i % 2 == 0
            t.forme(pave(min(m + cote * 2.52, m + cote * 2.97), z + 0.03, max(m + cote * 2.52, m + cote * 2.97), z + 0.72, 0.09),
                    ROUGE if rouge else CREME)
            bande(2.56, 2.63, "#c5322f" if rouge else OMBRE_CREME, z + 0.12, z + 0.63)
            bande(2.8, 2.87, ROUGE_CLAIR if rouge else "#ffffff", z + 0.14, z + 0.6)
        # L'herbe déborde en festons.
        feston = [(m + cote * (3.06 + 0.055 * abs(math.sin(z * math.pi / 0.5))), z) for z in (k * 0.02 for k in range(int(MOTIF / 0.02) + 1))]
        t.forme(feston + [(m + cote * 3.2, MOTIF), (m + cote * 3.2, 0)], HERBE)
        for i in range(8):
            if i % 2 == 0:
                part = [p for p in feston if i * 1.5 - 1e-6 <= p[1] <= i * 1.5 + 1.5 + 1e-6]
                t.forme(part + [(m + cote * 3.2, part[-1][1]), (m + cote * 3.2, part[0][1])], HERBE_CLAIRE)
        t.ligne(feston, HERBE_TRAIT, 0.04)
    t.enregistrer("route")


def herbe():
    t = Toile(CARRE, CARRE, 128, boucle_x=True)
    tondre(t, 0, CARRE)
    for _ in range(30):
        touffe(t, alea.uniform(0, CARRE), alea.uniform(0, CARRE), alea.uniform(0.8, 1.2))
    for _ in range(13):
        fleur(t, alea.uniform(0, CARRE), alea.uniform(0, CARRE), alea.choice((CREME, JAUNE, "#ff9ecb")))
    t.enregistrer("herbe")


route()
herbe()
