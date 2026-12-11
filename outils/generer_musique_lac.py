#!/usr/bin/env python3
"""Musique du Lac gelé : valse de patineurs cristalline, magique… et maladroite.

    uv run --with numpy --with scipy --with soundfile outils/generer_musique_lac.py

96 mesures à trois temps, 64 à la minute (90 s), en boucle, en ré : on remonte la boîte à musique,
A A, une rêverie de verre (B), une glissade qui finit sous la glace, A en fa, B en fanfare…
et la boîte à musique se vide.
"""
from functools import lru_cache
from pathlib import Path

import numpy as np

import generer_musique as g
from generer_musique import (SR, axe, bloc, bulle, caisse_grave, claquement, corde, enveloppe, filtre,
                             flute_a_coulisse, formants, gou, hz, note, phase, poser, pouet,
                             siffle, tuba, wah)
from generer_musique_bouing import balai, canard, cymbale, kazoo, ressort, saut
from generer_musique_docks import bidon

# Pour « poser », un temps dure ici une mesure de valse entière.
g.BPM = 64
g.TEMPS = VALSE = 60 / g.BPM
g.MESURES = 24
g.N = round(g.MESURES * 4 * VALSE * SR)
g.SWING = 0.5
NOIRE = VALSE / 3
g.REVERB = dict(celesta=0.30, boite=0.30, verre=0.45, harpe=0.32, carillon=0.50, choeur=0.40, sifflet=0.30,
                kazoo=0.12, trombone=0.16, pizz=0.10, tuba=0.04, batterie=0.10, grelots=0.18, patins=0.22,
                voix=0.25, glace=0.50, pingouins=0.18, ressort=0.14, bruitages=0.20)
g.NIVEAU = {nom: 1.0 for nom in g.REVERB} | dict(celesta=0.72, verre=0.75, sifflet=0.9, tuba=1.35, pizz=1.9, harpe=2.4,
                                                 choeur=1.5, glace=1.8, pingouins=1.5, trombone=1.8, ressort=1.5,
                                                 grelots=1.3, carillon=1.4, batterie=1.15, voix=1.1)
SORTIE = Path(__file__).resolve().parents[1] / "goo-goo-kart/ui/musique/lac.ogg"
alea = np.random.default_rng(47)

INTRO, A1, A2, B1, GLISSADE, A3, B2, FIN = 0, 8, 24, 40, 56, 64, 80, 96


def palais_de_glace(x):
    """Grande salle claire et brillante, par convolution circulaire."""
    n = int(2.8 * SR)
    t = np.arange(n) / SR
    piece = np.random.default_rng(9)
    sortie = np.zeros_like(x)
    for canal in range(2):
        rep = filtre(piece.normal(0, 1, n), 7500, "lowpass", 1) * np.exp(-t / 0.50)
        rep = filtre(rep, 350, "highpass", 1)
        rep[:int(0.018 * SR)] = 0
        rep /= np.sqrt(np.sum(rep ** 2))
        sortie[:, canal] = np.fft.irfft(np.fft.rfft(x[:, canal]) * np.fft.rfft(rep, g.N), g.N)
    return sortie


g.reverberer = palais_de_glace


# ---------------------------------------------------------- instruments du lac

def partiels(m, duree, liste):
    """Somme de partiels (rapport, gain, déclin), sans dépasser 15 kHz."""
    t = axe(duree)
    f = hz(m)
    return sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / d) for r, a, d in liste if f * r < 15000)


@lru_cache(None)
def celesta(m):
    """La fée Dragée."""
    long = 2 ** ((76 - m) / 24)  # les graves résonnent plus
    son = partiels(m, 1.6, ((1, 1, .42 * long), (1.004, .35, .40 * long), (2, .10, .22), (3.98, .30, .11), (9.2, .06, .02)))
    return son * enveloppe(len(son), 0.002, 0.3)


@lru_cache(None)
def boite(m):
    """Lame de boîte à musique, avec son petit cliquetis."""
    son = partiels(m, 1.4, ((1, 1, .34), (2.01, .22, .20), (3.0, .12, .12), (6.27, .22, .035), (11.5, .08, .012)))
    t = axe(1.4)
    cliquetis = filtre(np.random.default_rng(int(m)).normal(0, 1, len(t)), [3000, 8000], "bandpass", 1)
    return (son + 0.18 * cliquetis * np.exp(-t / 0.004)) * enveloppe(len(son), 0.001, 0.3)


@lru_cache(None)
def glacon(m):
    """« Tink ! »"""
    son = partiels(m, 0.9, ((1, 1, .20), (2.76, .45, .09), (5.4, .22, .04)))
    return son * enveloppe(len(son), 0.001, 0.2)


def verre(m, duree, de=None):
    """Harmonica de verre : un doigt mouillé sur le bord d'un verre."""
    t = axe(duree + 0.35)
    glisse = 0 if de is None else np.clip(de - m, -4, 4)
    hauteur = m + glisse * np.exp(-t / 0.05) + 0.10 * np.sin(2 * np.pi * 4.6 * t) * np.clip(t / 0.4, 0, 1)
    son = np.zeros(len(t))
    for ecart, gain in ((-0.05, 0.7), (0.05, 0.7)):
        p = phase(hz(hauteur + ecart))
        son += gain * (np.sin(p) + 0.22 * np.sin(2 * p) + 0.14 * np.sin(3 * p) + 0.05 * np.sin(5 * p))
    frotte = filtre(alea.normal(0, 1, len(t)), [hz(m) * 1.9, hz(m) * 2.1], "bandpass", 1)
    son += 0.05 * frotte / np.std(frotte)
    return son * (1 + 0.12 * np.sin(2 * np.pi * 5.1 * t)) * enveloppe(len(t), 0.07, 0.35)


def grelots(duree=0.16):
    """Un traîneau passe."""
    t = axe(duree)
    son = np.zeros(len(t))
    for i, f in enumerate(alea.uniform(3800, 9500, 9)):
        k = int(abs(alea.normal(0, 0.010)) * SR)
        son[k:] += np.sin(2 * np.pi * f * t[:len(t) - k] + i) * np.exp(-t[:len(t) - k] / 0.035)
    return son * 0.35 * enveloppe(len(t), 0.001, 0.04)


def patin(duree=0.5):
    """« Chhhwing » : un coup de patin."""
    t = axe(duree)
    u = t / duree
    souffle = filtre(alea.normal(0, 1, len(t)), [2200, 7500], "bandpass", 1)
    lame = np.sin(phase(2600 + 2200 * u)) * 0.05
    return (souffle + lame) * np.sin(np.pi * u ** 0.6) ** 2


def piou(de=5200, a=230, duree=0.5):
    """La glace d'un lac chante vraiment comme ça : les aigus arrivent avant les graves."""
    t = axe(duree)
    f = a + (de - a) * (0.03 / (t + 0.03)) ** 1.5
    p = phase(f)
    son = np.sin(p) + 0.3 * np.sin(2 * p) + 0.12 * np.sin(3 * p)
    return son * np.exp(-t / 0.15) * enveloppe(len(t), 0.002, 0.15)


def crac(force=1.0):
    t = axe(0.35)
    son = np.zeros(len(t))
    for k in np.sort(alea.uniform(0, 0.11 * force, int(9 * force))):
        i = int(k * SR)
        u = t[:len(t) - i]
        son[i:] += alea.uniform(0.4, 1) * alea.normal(0, 1, len(u)) * np.exp(-u / alea.uniform(0.002, 0.010))
    return (filtre(son, [600, 7000], "bandpass", 1) + 0.4 * filtre(son, 600, "lowpass", 1)) * enveloppe(len(t), 0.001, 0.1)


def brrr(m, duree):
    """Quelqu'un a très froid."""
    t = axe(duree)
    tremble = np.sin(2 * np.pi * 21 * t)
    f = hz(m + 0.7 * tremble + 2 * np.sin(np.pi * t / duree))
    son = formants(f, [(330, 80, 1.0), (850, 130, 0.5), (2400, 250, 0.15)], 24)
    return son * (0.6 + 0.4 * tremble) * enveloppe(len(t), 0.03, 0.10)


def dents(duree):
    """… et claque des dents."""
    son = np.zeros(int((duree + 0.15) * SR))
    for i, k in enumerate(np.arange(0, duree, 0.058)):
        clic = bloc((1900, 2300)[i % 2]) * alea.uniform(0.6, 1)
        j = int((k + alea.uniform(0, 0.008)) * SR)
        son[j:j + len(clic)] += clic
    return son


def cliquet(cran):
    """Un cran de la manivelle."""
    t = axe(0.06)
    son = filtre(alea.normal(0, 1, len(t)), [1800, 5500], "bandpass", 1) * np.exp(-t / 0.005)
    return son + 0.5 * np.sin(2 * np.pi * (1150 + 60 * cran) * t) * np.exp(-t / 0.010)


def toupie(duree, de=72, a=90):
    """Pirouette incontrôlée, de plus en plus vite."""
    t = axe(duree)
    u = t / duree
    p = phase(hz(de + (a - de) * u ** 1.3 + 2.2 * np.sin(phase(2.5 + 11 * u ** 1.5))))
    return (np.sin(p) + 0.15 * np.sin(3 * p)) * enveloppe(len(t), 0.08, 0.04)


def plouf():
    t = axe(0.9)
    bruit = alea.normal(0, 1, len(t))
    son = 1.6 * filtre(bruit, [180, 1300], "bandpass", 1) * np.exp(-t / 0.13)
    son += 0.7 * filtre(bruit, [1500, 6000], "bandpass", 1) * np.exp(-t / 0.22) * np.clip(t / 0.05, 0, 1)
    son += 0.9 * np.sin(phase(70 + 260 * np.exp(-((t - 0.16) / 0.07) ** 2))) * np.exp(-t / 0.18)
    return son * enveloppe(len(t), 0.002, 0.3)


# --------------------------------------------------------------- partition

# Basse, contre-basse et accord (en demi-tons au-dessus de la basse).
ACCORDS = {"D": ("D3", "A2", (0, 4, 7)), "E": ("E2", "B2", (0, 4, 7)), "E7": ("E2", "B2", (0, 4, 7, 10)),
           "Gm": ("G2", "D3", (0, 3, 7)), "G": ("G2", "D3", (0, 4, 7, 11)), "A7": ("A2", "E3", (0, 4, 7, 10)),
           "Bb": ("Bb2", "F2", (0, 4, 7)), "BbM": ("Bb2", "F2", (0, 4, 7, 11)), "C": ("C3", "G2", (0, 4, 7)),
           "F#m": ("F#2", "C#3", (0, 3, 7)), "Asus": ("A2", "E3", (0, 5, 7, 10)), "C7": ("C3", "G2", (0, 4, 7, 10)),
           "Dt": ("D3", "A2", (0, 4, 8))}
A = "D D E E Gm Gm D A7  D D E E Bb C D D".split()
B = "BbM BbM D D BbM BbM F#m F#m  G G Gm Gm E7 E7 Asus A7".split()
GRILLE = "D E D E Bb C Asus A7".split() + A + A + B + ["A7"] * 4 + ["Dt"] * 2 + ["C7"] * 2 + A + B

# Six cases (croches) par mesure : « note:cases », R pour un silence.
PATINEURS = """
F#5:2 A5:2 D6:2 | C#6:4 A5:2 | G#5:2 B5:2 E6:2 | D6:4 B5:2
Bb5:2 D6:2 G6:2 | F#6:1 G6:1 F6:2 D6:2 | A5:2 D6:2 F#6:2 | E6:3 R:3
F#5:2 A5:2 D6:2 | C#6:4 A5:2 | G#5:2 B5:2 E6:2 | F#6:1 E6:1 D#6:1 E6:1 D6:1 B5:1
F6:3 D6:1 Bb5:2 | G6:3 E6:1 C6:2 | F#6:1 A6:1 F#6:1 D6:1 E6:1 C#6:1 | D6:2 R:4
"""
AURORE = """
F5:4 A5:2 | D6:4 C6:2 | A5:6 | F#5:4 A5:2
F5:4 A5:2 | D6:4 E6:2 | C#6:6 | A5:4 C#6:2
B5:4 D6:2 | G6:4 F#6:2 | Bb5:4 D6:2 | G6:4 F6:2
E6:4 D6:2 | B5:4 G#5:2 | A5:2 D6:2 E6:2 | C#6:4 R:2
"""


def lire(partie):
    """Mesure, temps, note MIDI et durée (en noires)."""
    for mesure, texte in enumerate(partie.strip().replace("\n", "|").split("|")):
        case = 0
        for evenement in texte.split():
            nom, cases = evenement.split(":")
            if nom != "R":
                yield mesure, case / 2, note(nom), int(cases) / 2
            case += int(cases)
        assert case == 6, texte


def ton(mesure):
    return 3 if A3 <= mesure < B2 else 0


def accord(mesure, plancher=57):
    """Basse, contre-basse, et l'accord dans l'octave au-dessus de « plancher »."""
    basse, quinte, intervalles = ACCORDS[GRILLE[mesure % FIN]]
    t = ton(mesure % FIN)
    notes = sorted(plancher + (note(basse) + t + i - plancher) % 12 for i in intervalles)
    return note(basse) + t, note(quinte) + t, notes


def jouer(piste, son, mesure, noire=0.0, volume=0.2, pan=0.0, flou=0.004):
    poser(piste, son, 0, mesure + noire / 3, volume, pan, flou)


def miroiter(piste, son, mesure, noire, volume, pan=0.0):
    """La note puis deux reflets sur la glace."""
    jouer(piste, son, mesure, noire, volume, pan)
    jouer(piste, son, mesure, noire + 1, volume * 0.26, -0.7 if pan >= 0 else 0.7)
    jouer(piste, son, mesure, noire + 2, volume * 0.09, pan)


def chanter(piste, instrument, partie, debut, octave=0, volume=0.2, pan=0.0, tenue=0.9, mesures=range(99)):
    for mesure, noire, m, duree in lire(partie):
        if mesure in mesures:
            jouer(piste, instrument(m + ton(debut) + 12 * octave, duree * NOIRE * tenue), debut + mesure, noire, volume, pan)


def scintiller(instrument, piste, partie, debut, octave=0, volume=0.2, pan=0.0):
    for mesure, noire, m, duree in lire(partie):
        m += ton(debut) + 12 * octave
        miroiter(piste, instrument(m), debut + mesure, noire, volume, pan)
        if duree >= 2 and instrument is celesta:  # petit trémolo sur les notes tenues
            for i in range(2, int(duree * 2)):
                jouer(piste, instrument(m), debut + mesure, noire + i / 2, volume * 0.35, pan)


def carillon(mesure, noire, monte=True, nombre=14, volume=0.06):
    """Une poignée de glaçons, d'un bord à l'autre."""
    for i in range(nombre):
        k = i if monte else nombre - 1 - i
        jouer("carillon", glacon(86 + (0, 2, 4, 7, 9)[k % 5] + 12 * (k // 5)), mesure, noire + i * 0.13,
              volume * (1 - 0.4 * i / nombre), -0.8 + 1.6 * i / nombre, 0.006)


def glissando(mesure, noire, duree, volume=0.12):
    """Harpe qui balaie l'accord vers l'aigu."""
    _, _, notes = accord(mesure, 57)
    toutes = [m + 12 * o for o in range(3) for m in notes]
    for i, m in enumerate(toutes):
        jouer("harpe", corde(m, 1.1), mesure, noire + duree * i / len(toutes), volume * (0.6 + 0.4 * i / len(toutes)), -0.5 + i / len(toutes), 0.002)


def gougou(mesure, noire, bas, haut, volume=1.0):
    for m, monte, decalage, duree in ((bas, 0, 0, 0.14), (haut, 1.5, 1, 0.30)):
        for ecart, pan in ((0, -0.4), (0.1, 0.4), (12.05, 0)):
            jouer("voix", gou(note(m) + ton(mesure) + ecart, duree, monte), mesure, noire + decalage,
                  (0.20 if ecart < 5 else 0.08) * volume, pan, 0.007)


def pingouins(mesure, noire, m=62, volume=0.15, pan=0.4):
    jouer("pingouins", canard(m + ton(mesure), 0.11), mesure, noire, volume, pan)
    jouer("pingouins", canard(m + ton(mesure) - 3, 0.18), mesure, noire + 0.5, volume, pan)


def change(mesure):
    return GRILLE[mesure % FIN] != GRILLE[mesure - 1]


def chorale(mesure, volume):
    """Le chœur tient chaque accord tant qu'il ne change pas (deux mesures au plus)."""
    if mesure % 2 and not change(mesure):
        return
    duree = 0.95 if mesure % 2 or change(mesure + 1) else 1.9
    for m in accord(mesure)[2][-3:]:
        for ecart, pan in ((0, -0.5), (0.09, 0.5), (-0.07, 0)):
            jouer("choeur", gou(m + ecart, duree * VALSE), mesure, 0, volume, pan, 0.012)


def valser(mesure, douce=False, fete=False):
    """Poum, tchic, tchic, comme sur la patinoire du village."""
    basse, quinte, notes = accord(mesure)
    m = basse if change(mesure) or mesure % 2 == 0 else quinte
    jouer("tuba", tuba(m, 0.5 if douce else 0.24), mesure, 0, 0.30 if douce else 0.38)
    jouer("patins", patin(), mesure, 0, 0.11 if douce else 0.085, (-0.7, 0.7)[mesure % 2])
    if douce:
        jouer("grelots", grelots(), mesure, 0, 0.10, 0.3)
        jouer("grelots", grelots(), mesure, 2, 0.06, 0.3)
        return
    jouer("batterie", caisse_grave(), mesure, 0, 0.48)
    for noire in (0.95, 2):  # le deuxième temps arrive un peu trop tôt, à la viennoise
        for i, n in enumerate(notes):
            son = corde(n, 0.6, i)[:int(0.2 * SR)]
            jouer("pizz", son * enveloppe(len(son), 0.001, 0.1), mesure, noire + i * 0.05, 0.17, 0.4, 0.002)
            jouer("celesta", celesta(n + 12), mesure, noire, 0.030, -0.4)
        jouer("batterie", claquement(), mesure, noire, 0.20, 0.15)
        jouer("batterie", balai(), mesure, noire, 0.17, -0.1)
        jouer("grelots", grelots(), mesure, noire, 0.14, 0.35)
    if fete:
        for noire in (0, 0.5, 1.5, 2.5):
            jouer("grelots", grelots(), mesure, noire, 0.12 if noire else 0.16, -0.3)
    if mesure % 4 == 3:
        for i in range(3):
            jouer("batterie", bloc((1300, 1000, 1550)[i]), mesure, 2 + i / 3, 0.11, -0.5 + 0.5 * i)


def broder(mesure, piste, instrument, volume, pan):
    """Arpège de croches, qui monte puis redescend."""
    _, _, notes = accord(mesure, 74)
    notes = (notes + [notes[0] + 12])[:4]
    for i, k in enumerate((0, 1, 2, 3, 2, 1)):
        jouer(piste, instrument(notes[k]), mesure, i / 2, volume, pan * (1 if i % 2 else -1), 0.002)


def composer():
    # On remonte la boîte à musique (cric, cric, cric) ; le givre scintille.
    for tour in range(3):
        for i in range(6):
            jouer("bruitages", cliquet(i), INTRO + tour, 0.2 + i * 0.22, 0.13, -0.25)
    for mesure in range(INTRO, A1):
        _, _, notes = accord(mesure, 74)
        for i, m in enumerate(notes[:3]):
            if mesure >= 2 or i == 0:
                miroiter("boite", boite(m), mesure, i, 0.17, (-0.3, 0.3, 0)[i])
        if mesure >= 4 or mesure % 2 == 0:  # le ré tient sous le mi : c'est ça, la magie
            for m in accord(mesure, 62)[2]:
                jouer("verre", verre(m, (1.9 if mesure < 4 else 0.85) * VALSE), mesure, 0, 0.055, 0.2)
        if mesure >= 4:
            valser(mesure, douce=mesure < 6)
    carillon(INTRO, 0)
    jouer("glace", piou(), INTRO + 1, 2, 0.13, 0.6)
    jouer("voix", brrr(60, 0.75), INTRO + 3, 0.5, 0.20, -0.3)
    jouer("batterie", dents(0.55), INTRO + 4, 0, 0.13, -0.3)
    jouer("bruitages", bulle(600, 1500), INTRO + 5, 1.5, 0.12, 0.5)
    glissando(INTRO + 7, 0, 2.8)

    # A : le célesta patine avec grâce, ou presque.
    for mesure in range(A1, B1):
        valser(mesure)
    scintiller(celesta, "celesta", PATINEURS, A1, 0, 0.27, 0.1)
    scintiller(boite, "boite", PATINEURS, A1, 0, 0.11, -0.2)
    for mesure, m in ((1, 69), (9, 71)):  # petites glissades rattrapées de justesse
        jouer("ressort", saut(m), A1 + mesure, 1, 0.20, 0.5)
        jouer("ressort", saut(m + 5), A1 + mesure, 1.5, 0.20, -0.5)
    jouer("glace", piou(), A1 + 3, 1, 0.15, -0.6)
    gougou(A1 + 7, 1.5, "C#5", "E5")
    carillon(A1 + 11, 1.5, False, 10, 0.045)
    for i in range(2):
        jouer("bruitages", pouet(62, 0.10 + 0.07 * i), A1 + 15, 1 + i, 0.18, 0.3)

    # A : le sifflet prend la main, les pingouins commentent, le trombone a froid aux pieds.
    chanter("sifflet", siffle, PATINEURS, A2, 0, 0.17, -0.12)
    chanter("kazoo", kazoo, PATINEURS, A2, -1, 0.085, 0.12, 0.8)
    for mesure in range(A2, B1 - 1):
        broder(mesure, "celesta", celesta, 0.085, 0.5)
    for mesure, m in ((1, 62), (3, 64), (9, 62)):
        pingouins(A2 + mesure, 1, m, 0.16, (-0.5, 0.5)[mesure == 3])
    for mesure, nom in ((0, "F#3"), (2, "G#3"), (4, "Bb3"), (5, "G3"), (8, "F#3"), (10, "G#3"), (12, "Bb3"), (13, "C4")):
        for noire in (1, 2):
            jouer("trombone", wah(note(nom), 0.26, 1.5 * (noire == 2)), A2 + mesure, noire, 0.15, 0.35)
    jouer("voix", brrr(64, 0.5), A2 + 7, 1.5, 0.22, 0.3)
    jouer("batterie", dents(0.35), A2 + 7, 2, 0.12, 0.3)
    for i, pan in enumerate((-0.7, 0.7, 0)):  # bataille de lasers sous la glace
        jouer("glace", piou(5200 + 900 * i, 230 + 90 * i, 0.4), A2 + 15, 1 + i / 2, 0.14, pan)

    # B : aurore boréale, verres et harpe. Un pingouin ne comprend pas l'ambiance.
    precedente = None
    for mesure, noire, m, duree in lire(AURORE):
        jouer("verre", verre(m, duree * NOIRE, precedente), B1 + mesure, noire, 0.19, 0.0)
        precedente = m
    for mesure in range(16):
        valser(B1 + mesure, douce=True)
        broder(B1 + mesure, "celesta", celesta, 0.055, 0.6)
        _, _, notes = accord(B1 + mesure, 57)
        arpege = (notes + [n + 12 for n in notes])[:6]
        for i, m in enumerate(arpege):
            jouer("harpe", corde(m, 1.1), B1 + mesure, i / 2, 0.15, -0.4 + 0.1 * i, 0.003)
        chorale(B1 + mesure, 0.035)
    for mesure, noire, monte in ((2, 0, True), (6, 0, False), (10, 1, True)):
        carillon(B1 + mesure, noire, monte, 12, 0.05)
    for i in range(3):
        jouer("bruitages", bulle(500 + 110 * i, 1200 + 260 * i), B1 + 3, 1.5 + i / 2, 0.10, -0.6 + 0.6 * i)
    pingouins(B1 + 7, 1, 60, 0.13, 0.6)
    gougou(B1 + 11, 1, "Bb4", "D5", 0.8)
    for mesure, noire in ((4, 1.5), (13, 1)):
        jouer("glace", piou(4200, 180, 0.7), B1 + mesure, noire, 0.09, -0.6)
    glissando(B1 + 15, 0, 2.8)

    # La pirouette s'emballe…
    debut = GLISSADE
    jouer("batterie", caisse_grave(), debut, 0, 0.6)
    jouer("tuba", tuba(note("A2"), 0.3), debut, 0, 0.36)
    jouer("bruitages", toupie(2.9 * VALSE), debut, 0, 0.14, 0)
    temps, pas = 0.0, 0.75
    for i in range(22):  # le patineur tourne de plus en plus vite, d'une oreille à l'autre
        jouer("celesta", celesta(note("A4") + 2 * (i % 12)), debut, temps, 0.16 + 0.004 * i, 0.9 * np.sin(i * 1.3), 0.001)
        if i % 2 == 0:
            jouer("patins", patin(0.22), debut, temps, 0.12 + 0.006 * i, 0.9 * np.sin(i * 1.3))
        temps += pas
        pas = max(0.2, pas * 0.92)
    jouer("voix", gou(note("E4"), 1.0, 8), debut + 2, 0, 0.24, -0.2)
    # … bonk ! La glace fait crac… crac… craaac. « Gou ? » Plouf.
    jouer("batterie", bidon(47), debut + 3, 0, 0.34)
    jouer("batterie", caisse_grave(), debut + 3, 0, 0.6)
    jouer("ressort", ressort(note("D3"), 0.5, 5, 10), debut + 3, 0, 0.24, 0.2)
    for i, noire in enumerate((1, 2, 2.8)):
        jouer("glace", crac(0.7 + 0.6 * i), debut + 3, noire, 0.22 + 0.09 * i, (-0.4, 0.4, 0)[i])
    jouer("glace", piou(6000, 160, 0.6), debut + 3, 2.8, 0.16, 0)
    jouer("voix", gou(note("G4"), 0.22, 3), debut + 4, 0.7, 0.26, 0)
    jouer("bruitages", flute_a_coulisse(note("G5"), note("D4"), 0.45), debut + 4, 1.4, 0.15)
    jouer("bruitages", plouf(), debut + 5, 0, 0.42)
    # Sous l'eau, c'est joli aussi ; et puis c'est froid.
    for m in (62, 66, 70, 74):
        jouer("verre", verre(m, 1.1 * VALSE), debut + 5, 0.3, 0.06, 0.2)
    for i in range(9):
        jouer("bruitages", bulle(240 + 45 * i, 560 + 130 * i, 0.11), debut + 5, 0.7 + i * 0.33, 0.17, 0.7 * np.sin(i * 2.1))
    pingouins(debut + 5, 2.2, 58, 0.10, 0.6)
    jouer("bruitages", bulle(700, 2300, 0.10), debut + 6, 0.8, 0.26)  # pop !
    jouer("voix", brrr(65, 0.6), debut + 6, 1.1, 0.26, -0.2)
    jouer("batterie", dents(0.5), debut + 6, 2.4, 0.15, -0.2)
    glissando(debut + 7, 0, 2.8, 0.16)
    carillon(debut + 7, 1, True, 14, 0.06)
    for i in range(12):
        jouer("batterie", balai(), debut + 7, i / 4, 0.06 + 0.02 * i, 0, 0.001)

    # A en fa : tout le lac patine.
    for mesure in range(A3, B2):
        valser(mesure, fete=True)
        if mesure < B2 - 1:
            broder(mesure, "carillon", glacon, 0.045, 0.7)
            chorale(mesure, 0.030)
    scintiller(celesta, "celesta", PATINEURS, A3, 0, 0.22, 0.15)
    chanter("sifflet", siffle, PATINEURS, A3, -1, 0.14, -0.15)
    chanter("kazoo", kazoo, PATINEURS, A3, -1, 0.10, 0.1, 0.8)
    for mesure, m in ((1, 62), (9, 62)):
        pingouins(A3 + mesure, 1, m, 0.16, -0.5)
    for i in range(3):
        jouer("ressort", saut(72 + 3 * i), A3 + 3, 1 + i / 2, 0.17, -0.5 + 0.5 * i)
    gougou(A3 + 7, 1.5, "C#5", "E5", 1.1)
    jouer("glace", piou(), A3 + 5, 1, 0.12, 0.6)
    for mesure, nom in ((4, "Bb3"), (5, "G3"), (12, "Bb3"), (13, "C4")):
        for noire in (1, 2):
            jouer("trombone", wah(note(nom) + 3, 0.26), A3 + mesure, noire, 0.15, 0.35)
    carillon(A3 + 11, 1.5, False, 10, 0.045)
    for i in range(2):
        jouer("bruitages", pouet(65, 0.10 + 0.07 * i), A3 + 15, 1 + i, 0.18, 0.3)
    jouer("batterie", cymbale(), A3, 0, 0.14)

    # B en fanfare : les « gou » chantent l'aurore à pleins poumons.
    for mesure, noire, m, duree in lire(AURORE):
        if mesure < 14:
            jouer("verre", verre(m, duree * NOIRE), B2 + mesure, noire, 0.11, 0.15)
            for ecart, pan in ((-12, -0.4), (-11.9, 0.4)):
                jouer("voix", gou(m + ecart, duree * NOIRE * 0.95), B2 + mesure, noire, 0.15, pan, 0.008)
    chanter("sifflet", siffle, AURORE, B2, 0, 0.10, -0.2, mesures=range(14))
    for mesure in range(14):
        valser(B2 + mesure, fete=mesure < 12)
        broder(B2 + mesure, "celesta", celesta, 0.12, 0.5)
        if mesure % 4 == 1:
            jouer("trombone", wah(accord(B2 + mesure, 50)[2][1], 0.5, 2), B2 + mesure, 1, 0.13, 0.4)
    jouer("batterie", cymbale(), B2, 0, 0.14)
    for mesure in (2, 6):
        pingouins(B2 + mesure, 1.5, 62, 0.12, -0.5)
        carillon(B2 + mesure + 1, 0, mesure == 2, 12, 0.045)
    for i in range(4):
        jouer("ressort", saut(67 + 2 * i), B2 + 9, 1 + i / 2, 0.14, -0.6 + 0.4 * i)
    jouer("glace", piou(), B2 + 13, 1.5, 0.13, 0.6)
    # La boîte à musique se vide : plus lent, plus faux… clic. Il faut la remonter.
    for i, (noire, nom, baisse) in enumerate(((0, "A5", 0), (0.6, "C#6", .05), (1.3, "E6", .15), (2.15, "C#6", .35),
                                              (3.15, "E6", .65), (4.4, "G6", 1.1))):
        jouer("boite", boite(note(nom) - baisse), B2 + 14, noire, 0.20, 0, 0)
        if i < 3:
            jouer("boite", boite(note("G5") - baisse), B2 + 14, noire, 0.09, 0, 0)
    for noire in (4.95, 5.5):
        jouer("voix", gou(note("D4") + 4 * (noire > 5), 0.16, 2), B2 + 14, noire, 0.18, -0.3)


if __name__ == "__main__":
    composer()
    g.exporter(SORTIE)
