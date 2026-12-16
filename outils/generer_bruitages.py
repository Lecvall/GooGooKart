#!/usr/bin/env python3
"""Synthétise les bruitages du jeu dans goo-goo-kart/sons/ (aucun échantillon externe).

    uv run --with numpy --with scipy --with soundfile outils/generer_bruitages.py [nom…]

Sans nom, tous les bruitages sont refaits. Chaque fonction de SONS porte le nom du fichier produit. Tout est mono.
"""
import sys
from pathlib import Path

import numpy as np

from generer_musique import (SR, axe, bloc, bulle, caisse_grave, enveloppe, filtre, flute_a_coulisse,
                             formants, gou, hz, marimba, note, phase, pouet, wah)
from generer_musique_bouing import (bouing, canard, cloche, cymbale, kazoo, prout, ressort, saut, vache)

DOSSIER = Path(__file__).resolve().parents[1] / "goo-goo-kart/sons"
alea = np.random.default_rng(5)
SONS = {}


def son(f):
    SONS[f.__name__] = f
    return f


def suite(*morceaux):
    """Mélange des (début en secondes, son, volume)."""
    total = max(int(d * SR) + len(s) for d, s, _ in morceaux)
    x = np.zeros(total)
    for d, s, v in morceaux:
        i = int(d * SR)
        x[i:i + len(s)] += s * v
    return x


def bruit(duree):
    return alea.normal(0, 1, int(duree * SR))


def souffle(duree, de, a):
    """Bruit dont la bande passe de « de » à « a » hertz."""
    x = bruit(duree)
    bandes = np.geomspace(min(de, a), max(de, a), 6)
    u = np.log(np.geomspace(de, a, len(x)) / bandes[0]) / np.log(bandes[-1] / bandes[0]) * 5
    return sum(filtre(x, [c * 0.8, c * 1.25], "bandpass", 1) * np.clip(1 - np.abs(u - i), 0, 1)
               for i, c in enumerate(bandes))


def glisse(de, a, duree, courbe=1.0, harmoniques=2, tremble=0.0):
    """Note qui glisse de « de » à « a » (MIDI)."""
    t = axe(duree)
    p = phase(hz(de + (a - de) * (t / duree) ** courbe + tremble * np.sin(2 * np.pi * 9 * t)))
    return sum(np.sin(h * p) / h ** 1.5 for h in range(1, harmoniques + 1)) * enveloppe(len(t), 0.005, 0.04)


def voix(m, duree, depart, arrivee, quand=0.45):
    """Syllabe : deux voyelles (F1, F2) enchaînées ; m est une hauteur ou (début, fin)."""
    t = axe(duree)
    u = t / duree
    k = 1 / (1 + np.exp(-(u - quand) / 0.06))
    de, a = m if isinstance(m, tuple) else (m, m)
    f = hz(de + (a - de) * u - 2 * np.exp(-t / 0.02) + 0.3 * np.sin(2 * np.pi * 7 * t))
    f1, f2 = (depart[i] + (arrivee[i] - depart[i]) * k for i in (0, 1))
    return formants(f, [(f1, 90, 1.0), (f2, 140, 0.8), (2900, 260, 0.2)], 26) * enveloppe(len(t), 0.015, 0.08)


OU, I, A, E = (330, 800), (300, 2300), (850, 1350), (480, 1900)


def floc(duree=0.3):
    """Éclaboussure."""
    x = souffle(duree, 2600, 350) * np.exp(-axe(duree) / 0.06)
    return suite((0, x, 1.2), (0.02, bulle(300, 900, 0.07), 0.5), (0.09, bulle(420, 1200, 0.06), 0.35),
                 (0, caisse_grave(), 0.7))


def piou(de=96, a=64, duree=0.09):
    t = axe(duree)
    p = phase(hz(de + (a - de) * (t / duree) ** 0.6))
    return (np.sin(p) + 0.4 * np.sin(2 * p)) * np.exp(-t / 0.05) * enveloppe(len(t), 0.002, 0.02)


def oiseau():
    t = axe(0.09)
    return np.sin(phase(2500 + 900 * np.sin(np.pi * t / 0.09 * 1.6))) * enveloppe(len(t), 0.01, 0.03)


def coquille(f):
    """Noix de coco."""
    t = axe(0.15)
    return (np.sin(2 * np.pi * f * t) + 0.6 * np.sin(2 * np.pi * f * 2.3 * t)) * np.exp(-t / 0.03)


# ------------------------------------------------------------------- menus

@son
def menu_survol():
    return saut(74, 0.07)


@son
def menu_valider():
    return suite((0, saut(62, 0.12), 0.8), (0.05, ressort(69, 0.35, 2.5, 18), 0.8))


@son
def menu_retour():
    return glisse(74, 57, 0.2, 0.8, 3)


# -------------------------------------------------------------------- kart

@son
def moteur():
    """Boucle d'une seconde, douze « teuf »."""
    x = np.zeros(SR)
    for i in range(12):
        t = axe(0.16)
        teuf = np.sin(phase(88 * (1 + 0.7 * np.exp(-t / 0.012)))) * np.exp(-t / 0.035)
        teuf += 0.5 * filtre(bruit(0.16), [350, 900], "bandpass", 1) * np.exp(-t / 0.014)
        if i % 3 == 2:
            teuf += 0.30 * np.sin(phase(np.linspace(420, 300, len(t)))) * np.exp(-t / 0.025)
        x[(i * SR // 12 + np.arange(len(t))) % SR] += teuf * (1 if i % 2 else 0.8)
    return x


@son
def crissement():
    """Boucle de caoutchouc : toutes les modulations font un nombre entier de tours."""
    t = axe(0.6)
    f = 520 + 45 * np.sin(2 * np.pi * 5 * t / 0.6)
    son_ = formants(f, [(1050, 300, 1.0), (2100, 400, 0.6)], 12)
    return son_ * (0.75 + 0.25 * np.sin(2 * np.pi * 15 * t / 0.6))


@son
def boip():
    return suite((0, saut(62, 0.18), 0.9), (0.04, ressort(60, 0.32, 3.5, 16), 0.5))


@son
def atterrissage():
    return suite((0, caisse_grave(), 0.9), (0, coquille(260), 0.4), (0.01, ressort(50, 0.28, 4, 18), 0.6))


@son
def palier():
    return suite((0, glisse(60, 76, 0.13, 1.3, 3), 0.7), (0.10, marimba(88), 0.5), (0.10, ressort(76, 0.22, 2, 20), 0.3))


@son
def turbo():
    return suite((0, flute_a_coulisse(62, 88, 0.45), 0.55), (0, souffle(0.6, 500, 4500) * enveloppe(int(0.6 * SR), 0.1, 0.35), 0.7),
                 (0, prout(44, 0.22), 1.0))


def toc():
    """Coup sur la tête des pilotes assommés."""
    return suite((0, coquille(430), 0.9), (0.035, coquille(610), 0.6), (0, caisse_grave(), 0.8), (0.03, ressort(54, 0.4, 4, 15), 0.5))


@son
def bonk():
    """Choc contre un mur ou un kart : bois creux qui résonne, une seule note sans battement
    (un second partiel proche faisait « ressort »)."""
    duree = 0.32
    t = axe(duree)
    baisse = 1 - 0.015 * (1 - np.exp(-t / 0.1))
    corps = (np.sin(phase(220 * baisse)) + 0.08 * np.sin(phase(660 * baisse))
             + 0.15 * np.sin(phase(1420 * baisse)) * np.exp(-t / 0.015))
    corps *= np.exp(-t / 0.09) * enveloppe(len(t), 0.002, 0.07)
    tape = filtre(bruit(0.012), [400, 2000], "bandpass", 1) * np.exp(-axe(0.012) / 0.003)
    return suite((0, corps, 1.0), (0, tape, 0.35))


@son
def couic():
    """Canard en plastique."""
    def coup(d, h):
        t = axe(d)
        f = hz(h + 7 * np.sin(np.pi * np.clip(t / d, 0, 1)) - 2 * t / d)
        return formants(f, [(1500, 400, 1.0), (3100, 500, 0.6)], 9) * enveloppe(len(t), 0.01, 0.04)
    return suite((0, coup(0.11, 77), 0.8), (0.13, coup(0.17, 80), 0.9))


@son
def plop():
    """Retour en piste."""
    return suite((0, bulle(260, 1300, 0.13), 1.0), *((0.10 + 0.05 * i, marimba(m), 0.4) for i, m in enumerate((72, 76, 79, 84))))


@son
def recul():
    return pouet(74, 0.14)


@son
def klaxon():
    """Klaxon de clown : pouet court, pouet long. Chaque pilote le joue à sa hauteur."""
    return suite((0, pouet(67, 0.12), 0.9), (0.16, pouet(67, 0.26), 1.0))


# ------------------------------------------------------------------ combat

@son
def ramassage():
    """Objet en main : un « pop », puis deux notes aiguës qui passent au-dessus de la musique."""
    def ding(m, duree):
        t = axe(duree)
        x = sum(v * np.sin(2 * np.pi * hz(m) * h * t) * np.exp(-t * h / 0.16) for h, v in ((1, 1.0), (2, 0.25), (3, 0.12)))
        return x * enveloppe(len(t), 0.003, 0.08)
    return suite((0, bulle(500, 1500, 0.07), 0.5), (0.06, ding(88, 0.2), 0.55), (0.15, ding(93, 0.4), 0.65))


@son
def ouille():
    return voix((70, 62), 0.36, OU, I)


@son
def aie():
    return voix((67, 71), 0.30, A, I)


@son
def mort():
    return suite((0, flute_a_coulisse(88, 55, 0.75), 0.6), (0.75, floc(), 0.9), (0.76, ressort(43, 0.6, 6, 9), 0.6))


@son
def mort_moi():
    return suite((0, mort(), 1.0), (1.2, wah(60, 0.25), 0.9), (1.45, wah(59, 0.25), 0.9), (1.7, wah(58, 0.75, 4), 1.0))


@son
def tir():
    """Bouchon de champagne et saucisse qui siffle."""
    return suite((0, bulle(1100, 240, 0.09), 1.2), (0, filtre(bruit(0.05), [600, 3000], "bandpass", 1) * np.exp(-axe(0.05) / 0.012), 0.7),
                 (0.05, flute_a_coulisse(93, 72, 0.5), 0.3))


@son
def explosion():
    t = axe(0.9)
    grave = np.sin(phase(40 + 90 * np.exp(-t / 0.07))) * np.exp(-t / 0.25)
    poudre = filtre(bruit(0.9), 1300, "lowpass", 1) * np.exp(-t / 0.16)
    return suite((0, grave, 1.1), (0, poudre, 1.1), (0.05, ressort(40, 0.75, 7, 9), 0.7), (0.18, floc(), 0.5))


@son
def prouteur():
    """Eau gazeuse à prouts."""
    return suite((0, prout(41, 0.5), 1.6), (0.48, prout(45, 0.14), 1.5), (0.66, prout(37, 0.55), 1.8),
                 (0, filtre(bruit(1.2), 5000, "highpass", 1) * enveloppe(int(1.2 * SR), 0.05, 0.6), 0.10),
                 *((0.08 * i, bulle(500 + 60 * (i * 5 % 7), 1500, 0.05), 0.22) for i in range(13)))


@son
def popups():
    """Deux secondes et demie d'erreurs en rafale, au rythme des fenêtres."""
    morceaux = []
    for i in range(25):
        genre = i * 7 % 5
        if genre == 0:
            x = suite((0, marimba(84), 0.5), (0.07, marimba(79), 0.5))[:SR // 4]
        elif genre == 1:
            x = pouet(60 + i % 5, 0.09) * 0.4
        elif genre == 2:
            x = canard(58 + i % 6, 0.12) * 0.4
        else:
            x = bulle(400 + 30 * i, 1300 + 40 * i, 0.08) * 0.8
        morceaux.append((0.1 * i, x * np.linspace(1, 0.6, 25)[i], 1.0))
    return suite(*morceaux)


@son
def bouclier():
    x = voix((50, 67), 0.55, OU, (420, 1300))
    return suite((0, x, 0.7), (0.05, glisse(55, 79, 0.5, 1.2, 2, 0.8), 0.4), (0.5, bulle(500, 1500, 0.1), 0.6))


@son
def bouclier_casse():
    return suite((0, filtre(bruit(0.05), [900, 6000], "bandpass", 1) * np.exp(-axe(0.05) / 0.008), 1.0),
                 (0, bulle(1500, 300, 0.1), 1.0), (0.07, couic(), 0.6))


@son
def mine():
    return suite((0, floc(0.2), 0.7), (0.22, bloc(1300), 0.4), (0.42, bloc(1000), 0.4), (0.60, saut(84, 0.1), 0.4))


@son
def pot():
    """Pot de confiture lancé : le couvercle saute, puis ça siffle."""
    return suite((0, bulle(1100, 240, 0.09), 1.1), (0.06, flute_a_coulisse(78, 90, 0.35), 0.3))


@son
def splatch():
    """Pot qui éclate : verre, puis confiture."""
    verre = sum(np.sin(2 * np.pi * f * axe(0.25)) * np.exp(-axe(0.25) / 0.04) for f in (2100, 3170, 4420))
    return suite((0, verre, 0.25), (0.02, floc(0.4), 1.2), (0.16, bulle(260, 700, 0.1), 0.5), (0.28, bulle(220, 600, 0.12), 0.4))


@son
def elastique():
    """SPROUITCH : la confiture colle, s'étire, puis ramène le kart."""
    return suite((0, floc(0.3), 0.9), (0.08, glisse(46, 72, 0.35, 1.4, 8, 0.7), 0.5), (0.43, glisse(76, 48, 0.3, 0.7, 6, 1.0), 0.5),
                 (0.70, ressort(58, 0.6, 6, 12), 0.9))


@son
def ronfle():
    """Le pilote tombe dans les pommes : un choc, puis deux ronflements sifflés."""
    t = axe(0.85)
    ronflement = filtre(bruit(0.85), [130, 900], "bandpass", 1) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 26 * t)))
    ronflement *= enveloppe(len(t), 0.35, 0.12)
    sifflet = glisse(79, 91, 0.65, 1.0, 1, 0.4)
    return suite((0, toc(), 0.7), *((d, ronflement, 1.6) for d in (0.5, 2.2)), *((d, sifflet, 0.22) for d in (1.4, 3.1)))


@son
def faaah():
    """Crâne FAAAH : un « f » à peine soufflé, puis un « AAAH » crié dans l'aigu, rauque,
    au vibrato lent et large, qui s'éteint longuement."""
    f = souffle(0.22, 6500, 3000) * np.linspace(0, 1, int(0.22 * SR)) ** 2
    duree = 1.7
    t = axe(duree)
    u = t / duree
    hauteur = (66 + 5 * (1 - np.exp(-t / 0.035)) - 2 * u ** 2
               + 1.0 * np.sin(2 * np.pi * 2.9 * t - 1.2) * np.minimum(1, t / 0.15)
               + 0.15 * np.sin(2 * np.pi * 7.5 * t)
               + filtre(alea.normal(0, 1.2, len(t)), 30, "lowpass", 1))
    resonances = [(880, 220, 0.6), (1420, 200, 1.0), (2800, 450, 0.25)]
    # La voix casse : une sous-harmonique à l'octave grave donne le grain du cri.
    ah = formants(hz(hauteur), resonances, 14) + 0.35 * formants(hz(hauteur - 12), resonances, 28)
    rauque = filtre(bruit(duree), [700, 3600], "bandpass", 1)
    cri = ah / np.abs(ah).max() + 0.45 * rauque / np.abs(rauque).max()
    cri *= (0.08 + 0.92 * np.exp(-t / 0.35)) * enveloppe(len(t), 0.012, 0.2)
    # Un peu d'écho de pièce prolonge la fin, comme sur l'enregistrement.
    queue = bruit(0.35) * np.exp(-axe(0.35) / 0.08)
    cri = cri + 0.012 * np.convolve(cri, queue)[:len(cri)]
    return suite((0, f, 0.08), (0.22, cri, 1.0))



@son
def mortier():
    """Caca boudin : un gros « POUMF » de tube, puis trois boules qui sifflent en montant."""
    t = axe(0.45)
    poumf = np.sin(phase(45 + 120 * np.exp(-t / 0.03))) * np.exp(-t / 0.12)
    souffle_tube = filtre(bruit(0.45), [150, 1200], "bandpass", 1) * np.exp(-t / 0.07)
    return suite((0, poumf, 1.3), (0, souffle_tube, 0.8), (0, caisse_grave(), 0.6),
                 *((0.08 + 0.09 * i, flute_a_coulisse(70 + 3 * i, 86 + 3 * i, 0.4), 0.22) for i in range(3)))


@son
def splotch():
    """Boule de caca qui s'écrase : un « SPLOTCH » mou, et un petit prout qui retombe."""
    return suite((0, caisse_grave(), 1.0), (0, floc(0.35), 1.3), (0.05, prout(34, 0.28), 1.1),
                 (0.12, bulle(240, 520, 0.12), 0.5), (0.22, bulle(180, 420, 0.14), 0.4))


@son
def glitch():
    pas = 0.045
    morceaux = []
    for i in range(20):
        t = axe(pas)
        f = alea.choice([110, 220, 330, 660, 880, 1320, 1760])
        morceaux.append((i * pas, np.sign(np.sin(2 * np.pi * f * t)) * 0.5 + (0.3 * bruit(pas) if i % 4 == 0 else 0), 1.0))
    x = suite(*morceaux)
    return np.repeat(x[::6], 6)[:len(x)] * enveloppe(len(x), 0.002, 0.15)


@son
def flaque():
    return suite((0, floc(0.4), 1.0), (0.12, prout(43, 0.25), 1.0), (0.35, bulle(300, 800, 0.1), 0.4))


@son
def fou():
    """Commandes folles : tourne-tête et coucou."""
    t = axe(1.3)
    p = phase(hz(72 + 6 * np.sin(2 * np.pi * 3.2 * t) - 6 * t))
    return suite((0, (np.sin(p) + 0.3 * np.sin(2 * p)) * enveloppe(len(t), 0.03, 0.4), 0.5),
                 (0.15, gou(79, 0.2), 0.7), (0.4, gou(75, 0.35), 0.7), (0.85, gou(79, 0.15), 0.5), (1.05, gou(75, 0.3), 0.5))


@son
def bras():
    """Élastique qui s'étire, puis claque."""
    return suite((0, glisse(45, 74, 0.5, 1.6, 8, 0.5), 0.55), (0.5, filtre(bruit(0.04), [1200, 5000], "bandpass", 1), 0.5),
                 (0.5, ressort(64, 0.6, 6, 12), 0.9))


@son
def paralyse():
    """Trente-six chandelles et petits oiseaux."""
    return suite((0, toc(), 1.0), *((0.35 + 0.16 * i + (0.05 if i % 2 else 0), oiseau(), 0.35) for i in range(8)))


@son
def missile():
    t = axe(1.0)
    p = phase(hz(70 + 14 * t + 2.5 * np.sin(2 * np.pi * 8 * t)))
    return suite((0, (np.sin(p) + 0.3 * np.sin(3 * p)) * enveloppe(len(t), 0.03, 0.2), 0.6),
                 (0, souffle(1.0, 700, 3500) * enveloppe(len(t), 0.05, 0.3), 0.4), (0, bulle(900, 240, 0.09), 1.0))


@son
def alerte_remy():
    """Bip-bip couinant : un Rémy te prend en chasse (rejoué de plus en plus vite)."""
    return suite((0, glisse(86, 90, 0.07, 0.5, 3), 1.0), (0.085, glisse(91, 95, 0.07, 0.5, 3), 1.0))


@son
def ordre():
    """Rémy aboie un ordre dans son mégaphone."""
    x = suite((0, voix((48, 52), 0.14, OU, A, 0.3), 1.0), (0.16, voix((53, 47), 0.26, OU, A, 0.2), 1.0))
    return filtre(np.tanh(4 * x), [500, 3200], "bandpass", 1)


@son
def drone():
    """Moustique géant."""
    t = axe(1.1)
    f = 235 + 30 * np.sin(2 * np.pi * 2.3 * t) + 8 * np.sin(2 * np.pi * 21 * t)
    return formants(f, [(900, 300, 1.0), (2200, 500, 0.5)], 18) * enveloppe(len(t), 0.2, 0.35)


@son
def salve():
    return suite(*((0.075 * i, piou(96 - i, 62), 0.9) for i in range(7)))


@son
def carbo():
    """Le pilote devient une grosse brute de métal."""
    t = axe(0.9)
    clang = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in
                ((310, 1, 0.25), (523, 0.8, 0.2), (871, 0.7, 0.15), (1430, 0.5, 0.1), (2290, 0.3, 0.06)))
    return suite((0, glisse(40, 58, 0.3, 1.5, 8), 0.4), (0.28, clang, 0.5), (0.28, ressort(36, 0.8, 5, 10), 0.8))


@son
def sbire():
    """Les petits ricanent : « hi hi hi hi »."""
    return suite(*((0.10 * i, voix((m, m - 2), 0.085, E, I, 0.3), 0.8) for i, m in enumerate((79, 82, 78, 83, 80))))


@son
def rebond():
    return ressort(64, 0.4, 4, 15)


@son
def onde():
    """DJ Alpinus : wiki-wiki et grosse basse."""
    t = axe(0.6)
    basse = np.tanh(3 * np.sin(phase(np.full(len(t), 58.0)))) * (0.5 + 0.5 * np.sin(2 * np.pi * 6 * t - 1.5)) * enveloppe(len(t), 0.01, 0.15)
    cris = [(0.09 * i, souffle(0.085, *((700, 3800) if i % 2 == 0 else (3800, 700))) * enveloppe(int(0.085 * SR), 0.01, 0.02), 1.3) for i in range(5)]
    return suite(*cris, (0.4, basse, 0.8))


@son
def brouille():
    """Radio mal réglée."""
    t = axe(1.5)
    friture = filtre(bruit(1.5), [900, 4500], "bandpass", 1) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 11 * t + 3 * np.sin(9 * t))))
    ondes = np.sin(phase(hz(74 + 9 * np.sin(2 * np.pi * 1.7 * t) + 3 * np.sin(2 * np.pi * 5 * t))))
    return (friture * 0.5 + ondes * 0.35) * enveloppe(len(t), 0.02, 0.4)


@son
def gougou():
    """Cri de ralliement, quand on déclenche son Googoo time."""
    return suite((0, gou(64, 0.2), 0.7), (0, gou(71.1, 0.2), 0.5), (0.24, gou(69, 0.42, 3), 0.8), (0.24, gou(76.1, 0.42, 3), 0.5),
                 (0.28, ressort(57, 0.5, 4, 13), 0.3))


@son
def pret():
    return suite((0, bouing(72, 0.4), 0.7), (0.12, cloche()[:SR // 2], 0.25))


@son
def elimination():
    return suite((0, pouet(64, 0.10), 0.5), (0.13, pouet(64, 0.18), 0.5), (0.34, marimba(72), 0.5), (0.41, marimba(76), 0.5),
                 (0.48, marimba(79), 0.5), (0.55, marimba(84), 0.6), (0.55, ressort(60, 0.45, 4, 14), 0.5))


# ---------------------------------------------------------- déroulé de partie

@son
def depart():
    return suite((0, flute_a_coulisse(60, 84, 0.5), 0.5), (0.5, pouet(64, 0.12), 0.6), (0.65, pouet(64, 0.35), 0.7),
                 (0.65, gou(69, 0.4, 5), 0.6), (0.65, cymbale()[:SR // 2] * np.linspace(1, 0, SR // 2), 0.15))


@son
def compte():
    return suite((0, bouing(60, 0.45), 0.7), (0, ressort(60, 0.45), 0.4))


@son
def tic():
    return suite((0, bloc(900), 0.8), (0.02, saut(60, 0.1), 0.4))


@son
def tour():
    return suite((0, vache(), 0.5), (0.14, vache(), 0.5), (0.28, cloche()[:SR // 2], 0.4), (0.28, saut(72), 0.5))


@son
def victoire():
    air = ((0, 67, .13), (.15, 72, .13), (.30, 76, .13), (.45, 79, .30), (.80, 76, .13), (.95, 79, .75))
    morceaux = []
    for debut, m, duree in air:
        morceaux += [(debut, kazoo(m - 12, duree), 0.35), (debut, kazoo(m - 5 if m > 70 else m, duree), 0.2), (debut, marimba(m + 12), 0.4)]
    return suite(*morceaux, (0.95, cymbale(), 0.12), (1.0, ressort(48, 0.9, 5, 10), 0.6), (1.75, pouet(60, 0.1), 0.5), (1.9, pouet(60, 0.2), 0.5))


@son
def defaite():
    return suite(*((0.34 * i, wah(m, 0.32), 0.8) for i, m in enumerate((62, 61, 60))), (1.02, wah(59, 1.1, 4), 1.0), (2.2, prout(38, 0.3), 1.2))


# ---------------------------------------------------------- easter egg

@son
def surprise():
    """5 s pour l'apparition du Vénérarbre (Konami code) : un coup sourd qui tombe dans les graves,
    puis un « BRAAAM » de cuivres sombres et dissonants qui gronde et s'éteint."""
    t = axe(5.0)
    n = len(t)
    # Le coup : une sinusoïde qui plonge de 150 à 45 Hz, et un claquement de bruit étouffé.
    coup = np.sin(phase(45 + 105 * np.exp(-t / 0.08))) * np.exp(-t / 0.9)
    claque = filtre(bruit(5.0), 400, "lowpass", 2) * np.exp(-t / 0.12)
    # Le BRAAAM : dents de scie désaccordées sur sol, sol, la bémol (seconde mineure) et ré.
    cuivres = np.zeros(n)
    for m, v in ((31, 1.0), (43, 0.8), (44, 0.55), (50, 0.4)):
        for ecart in (-0.12, 0.0, 0.11):
            f = hz(m + ecart) * (1 + 0.004 * np.sin(2 * np.pi * 5.5 * t + m))
            cuivres += v * (2 * ((phase(f) / (2 * np.pi)) % 1) - 1)
    # Le filtre s'ouvre au moment du coup puis se referme : le son « mord » puis gronde.
    ouvert = filtre(cuivres, 1400, "lowpass", 2)
    ferme = filtre(cuivres, 380, "lowpass", 2)
    mord = np.exp(-t / 0.6)
    cuivres = np.tanh(1.6 * (ouvert * mord + ferme * (1 - mord)) / 3)
    grondement = filtre(bruit(5.0), 120, "lowpass", 3) * 0.6
    x = 1.2 * coup + 0.5 * claque + cuivres + grondement * (0.4 + 0.6 * mord)
    return x * enveloppe(n, 0.004, 1.6)

@son
def lawin():
    """Sauce Lawin : un « PFOUAH » d'allumage, puis cinq secondes de lance-flammes qui gronde et crépite."""
    duree = 5.0
    n = int(duree * SR)
    t = axe(duree)
    allumage = souffle(0.45, 250, 3200) * enveloppe(int(0.45 * SR), 0.01, 0.3)
    # Le grondement vacille comme une flamme : deux bandes de bruit dont le volume tremble.
    vacille = 1 + 0.35 * filtre(alea.normal(0, 1, n), 9, "lowpass", 1) / 0.05
    grave = filtre(bruit(duree), [90, 600], "bandpass", 2)
    souffle_haut = filtre(bruit(duree), [900, 4200], "bandpass", 1)
    flammes = (grave / np.abs(grave).max() + 0.35 * souffle_haut / np.abs(souffle_haut).max())
    flammes *= np.clip(vacille, 0.3, 2.0) * enveloppe(n, 0.08, 0.5)
    # Crépitements : petits claquements secs semés au hasard.
    crepite = np.zeros(n)
    for debut in alea.uniform(0.1, duree - 0.1, 70):
        i = int(debut * SR)
        claque = bruit(0.012) * np.exp(-axe(0.012) / 0.002) * alea.uniform(0.4, 1.0)
        crepite[i:i + len(claque)] += claque
    crepite = filtre(crepite, 1800, "highpass", 1)
    return suite((0, allumage, 1.1), (0.08, flammes, 0.3), (0.08, crepite, 0.4))


def ecrire(nom, x):
    """Égalise le volume ressenti (passage de 50 ms le plus fort) et adoucit les crêtes."""
    import soundfile as sf
    x = filtre(np.asarray(x, float), 45, "highpass", 1) if nom not in ("moteur", "crissement") else x - x.mean()
    puissance = np.convolve(x ** 2, np.ones(2205) / 2205, "full")
    x = np.tanh(x * 0.30 / np.sqrt(puissance.max()))
    if nom not in ("moteur", "crissement"):
        x[-220:] *= np.linspace(1, 0, 220)
    chemin = DOSSIER / f"{nom}.ogg"
    with sf.SoundFile(chemin, "w", SR, 1, format="OGG", subtype="VORBIS", compression_level=0.6) as f:
        for i in range(0, len(x), 4096):
            f.write(x[i:i + 4096])
    centre = np.abs(np.fft.rfft(x)) ** 2
    print(f"{nom:15s} {len(x) / SR:4.2f} s  {chemin.stat().st_size // 1024:3d} Kio  crête {np.abs(x).max():.2f}"
          f"  centre {np.sum(centre * np.fft.rfftfreq(len(x), 1 / SR)) / centre.sum():5.0f} Hz")


if __name__ == "__main__":
    DOSSIER.mkdir(exist_ok=True)
    for nom, f in SONS.items():
        if not sys.argv[1:] or nom in sys.argv[1:]:
            ecrire(nom, f())
