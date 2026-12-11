#!/usr/bin/env python3
"""Musique de la Mine de braise : grave, tendue… et idiote.

    uv run --with numpy --with scipy --with soundfile outils/generer_musique_mine.py

48 mesures à 132 bpm (87 s), en boucle, en mi mineur : des moines, un basson sournois (A A),
un thérémine (B), un wagonnet fou (C), de la dynamite qui fait long feu, puis A en fa.
"""
from pathlib import Path

import numpy as np

import generer_musique as g
from generer_musique import (SR, axe, bloc, bulle, caisse_grave, enveloppe, filtre, formants, gou, hz,
                             marimba, note, phase, poser, tuba, wah)
from generer_musique_bouing import balai, canard, cymbale, kazoo, saut
from generer_musique_docks import bidon, couic

g.BPM = 132
g.TEMPS = TEMPS = 60 / g.BPM
g.MESURES = MESURES = 48
g.N = round(MESURES * 4 * TEMPS * SR)
g.SWING = 0.5  # tout droit, comme des rails
g.REVERB = dict(basson=0.14, basse=0.06, moines=0.40, cuivres=0.22, trombone=0.15, kazoo=0.10, cordes=0.25,
                theremine=0.35, os=0.22, voix=0.45, batterie=0.10, pioche=0.35, rails=0.12, lave=0.25,
                bruitages=0.18, boum=0.35)
g.NIVEAU = {nom: 1.0 for nom in g.REVERB} | dict(basson=1.8, trombone=2.0, basse=0.85, moines=0.65, rails=2.0, os=0.7,
                                                 lave=0.65, pioche=0.85, cuivres=1.35, voix=0.75, batterie=0.9)
SORTIE = Path(__file__).resolve().parents[1] / "goo-goo-kart/ui/musique/mine.ogg"
alea = np.random.default_rng(31)

INTRO, A1, A2, B, C, DYNAMITE, A3 = 0, 4, 12, 20, 28, 36, 40


def caverne(x):
    """Grande galerie sombre, par convolution circulaire."""
    n = int(2.6 * SR)
    t = np.arange(n) / SR
    alea_piece = np.random.default_rng(5)
    sortie = np.zeros_like(x)
    for canal in range(2):
        rep = filtre(alea_piece.normal(0, 1, n), 3200, "lowpass", 1) * np.exp(-t / 0.55)
        rep = filtre(rep, 200, "highpass", 1)
        rep[:int(0.025 * SR)] = 0
        rep /= np.sqrt(np.sum(rep ** 2))
        sortie[:, canal] = np.fft.irfft(np.fft.rfft(x[:, canal]) * np.fft.rfft(rep, g.N), g.N)
    return sortie


g.reverberer = caverne


# ------------------------------------------------------ instruments de la mine

def basson(m, duree):
    """Le méchant de dessin animé qui marche sur la pointe des pieds."""
    t = axe(duree + 0.03)
    f = hz(m - 0.9 * np.exp(-t / 0.02) + 0.12 * np.clip((t - 0.2) / 0.2, 0, 1) * np.sin(2 * np.pi * 5.5 * t))
    son = formants(f, [(hz(m), 60, 0.5), (470, 130, 1.0), (1150, 220, 0.55), (2500, 450, 0.15)], 30)
    anche = filtre(alea.normal(0, 1, len(t)), [700, 2200], "bandpass", 1) * np.exp(-t / 0.012)
    return np.tanh(son + 0.35 * anche) * enveloppe(len(t), 0.014, 0.05) * (0.7 + 0.3 * np.exp(-t / 0.12))


def moine(m, duree):
    """Chant grégorien dont le seul mot serait « gou »."""
    t = axe(duree)
    k = np.exp(-t / 0.05)
    f = hz(m - 1.2 * k + 0.10 * np.sin(2 * np.pi * 4.6 * t + m))
    son = formants(f, [(330 - 90 * k, 80, 1.0), (760 + 700 * k, 130, 0.5), (2350, 300, 0.08)], 34)
    return son * enveloppe(len(t), 0.05, 0.16)


def cuivre(m, duree):
    """« Bwaaam ! »"""
    t = axe(duree)
    u = np.clip(t / 0.06, 0, 1)
    brillance = 2 + 9 * u * np.exp(-t / 0.35)
    son = np.zeros(len(t))
    for ecart in (-0.08, 0.08):
        p = phase(hz(m + ecart - 0.8 * np.exp(-t / 0.03)))
        for h in range(1, 22):
            son += np.sin(h * p + h) / h ** 0.5 * np.exp(-(h - 1) / brillance)
    return np.tanh(son * 0.35) * enveloppe(len(t), 0.02, 0.08)


def tremolo(m, duree, gonfle=False):
    """Violons qui tremblent de peur."""
    t = axe(duree)
    son = np.zeros(len(t))
    for ecart in (-0.07, 0.0, 0.08):
        p = phase(hz(np.full(len(t), m + ecart)))
        for h in range(1, int(min(14, 6000 / hz(m))) + 1):
            son += np.sin(h * p + h * h) / h ** 1.1
    son *= 0.55 + 0.45 * np.sin(2 * np.pi * 2 * 4 / TEMPS / 2 * t)
    if gonfle:
        son *= (t / duree) ** 1.5
    return son * enveloppe(len(t), 0.08, 0.08)


def theremine(m, duree, de):
    """« Ouuuuiiiiouuu », le fantôme du contremaître."""
    t = axe(duree + 0.06)
    f = hz(m + (de - m) * np.exp(-t / 0.085) + 0.38 * np.sin(2 * np.pi * 6.1 * t))
    p = phase(f)
    son = np.sin(p) + 0.22 * np.sin(2 * p) + 0.10 * np.sin(3 * p)
    return son * enveloppe(len(t), 0.05, 0.06)


def timbale(m=40, duree=0.9):
    t = axe(duree)
    f = hz(m + 1.5 * np.exp(-t / 0.03))
    p = phase(f)
    son = np.sin(p) * np.exp(-t / 0.28) + 0.6 * np.sin(1.5 * p) * np.exp(-t / 0.20) + 0.35 * np.sin(1.99 * p) * np.exp(-t / 0.14)
    son += 0.5 * filtre(alea.normal(0, 1, len(t)), [150, 900], "bandpass", 1) * np.exp(-t / 0.02)
    return son * enveloppe(len(t), 0.001, 0.2)


def pioche():
    """« Cling ! » contre la roche."""
    t = axe(0.5)
    son = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in (
        (1245, .5, .10), (2093, 1, .13), (3340, .7, .10), (4710, .45, .07), (6200, .3, .04)))
    gravats = filtre(alea.normal(0, 1, len(t)), [500, 2500], "bandpass", 1) * np.exp(-t / 0.03)
    return (son + 0.8 * gravats) * enveloppe(len(t), 0.001, 0.1)


def enclume():
    t = axe(0.7)
    return sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in (
        (329.6, .8, .10), (797, 1, .22), (1290, .8, .18), (2150, .5, .12), (3470, .35, .08))) * enveloppe(len(t), 0.001, 0.2)


def rail(fort=1.0):
    """Une roue de wagonnet sur un joint de rail."""
    t = axe(0.09)
    son = filtre(alea.normal(0, 1, len(t)), [350, 1900], "bandpass", 1) * np.exp(-t / 0.014)
    son += 0.7 * np.sin(2 * np.pi * 185 * t) * np.exp(-t / 0.03)
    return fort * son


def blop(grave=110, aigu=340, duree=0.17):
    """Grosse bulle de lave."""
    t = axe(duree)
    p = phase(grave * (aigu / grave) ** ((t / duree) ** 2))
    return (np.sin(p) + 0.4 * np.sin(2 * p) + 0.2 * np.sin(3 * p)) * enveloppe(len(t), 0.015, 0.02)


def rot(duree=0.55):
    """La lave digère mal."""
    t = axe(duree)
    u = t / duree
    grains = np.interp(t, np.linspace(0, duree, int(duree * 45)), alea.normal(0, 2.0, int(duree * 45)))
    f = hz(36 + 5 * np.sin(np.pi * u) + grains)
    ouvert = np.sin(np.pi * u ** 0.7)
    son = formants(f, [(350 + 450 * ouvert, 120, 1.0), (900 + 500 * ouvert, 180, 0.7), (2300, 400, 0.2)], 36)
    return np.tanh(1.5 * son) * enveloppe(len(t), 0.04, 0.12)


def vapeur(m, duree):
    """Sifflet de locomotive, en accord diminué."""
    t = axe(duree)
    son = np.zeros(len(t))
    for ecart in (0, 3.05, 6, 8.95):
        p = phase(hz(m + ecart - 1.5 * np.exp(-t / 0.05) - 2.5 * np.clip(t / duree * 3 - 2, 0, 1) ** 2))
        son += np.sin(p) + 0.35 * np.sin(2 * p) + 0.15 * np.sin(3 * p)
    souffle = filtre(alea.normal(0, 1, len(t)), [700, 5000], "bandpass", 1)
    return (son + 0.6 * souffle) * enveloppe(len(t), 0.03, 0.10)


def freins(duree):
    """Le wagonnet pile."""
    t = axe(duree)
    f = hz(99 - 7 * (t / duree) + 0.5 * np.sin(2 * np.pi * 47 * t))
    p = phase(f)
    return (np.sin(p) + 0.6 * np.sin(1.34 * p) + 0.3 * np.sin(2 * p)) * enveloppe(len(t), 0.02, 0.1)


def meche(duree):
    t = axe(duree)
    crepite = np.interp(t, np.linspace(0, duree, int(duree * 60)), alea.uniform(0.2, 1, int(duree * 60)) ** 2)
    return filtre(alea.normal(0, 1, len(t)), [3000, 9000], "bandpass", 1) * crepite * enveloppe(len(t), 0.05, 0.02)


def boum():
    t = axe(2.2)
    son = 1.4 * np.sin(phase(32 + 70 * np.exp(-t / 0.07))) * np.exp(-t / 0.40)
    bruit = alea.normal(0, 1, len(t))
    son += 2.2 * filtre(bruit, 900, "lowpass", 1) * np.exp(-t / 0.28)
    son += 0.5 * filtre(bruit, [900, 5000], "bandpass", 1) * np.exp(-t / 0.08)
    return np.tanh(1.3 * son) * enveloppe(len(t), 0.002, 0.6)


# --------------------------------------------------------------- partition

# Fondamentale et accord (en demi-tons au-dessus d'elle).
ACCORDS = {"Em": ("E2", (0, 3, 7)), "F": ("F2", (0, 4, 7)), "B7": ("B1", (0, 4, 10)), "Am": ("A1", (0, 3, 7)),
           "D#o": ("D#2", (0, 3, 6)), "G": ("G1", (0, 4, 7)), "Bb7": ("Bb1", (0, 4, 10)),
           "Eo": ("E2", (0, 3, 6)), "Fo": ("F2", (0, 3, 6)), "F#o": ("F#2", (0, 3, 6)), "Go": ("G2", (0, 3, 6)),
           "G#o": ("G#2", (0, 3, 6)), "Ao": ("A2", (0, 3, 6)), "A#o": ("A#2", (0, 3, 6))}
A = ["Em", "Em F", "Em", "B7", "Em", "Am", "F B7", "Em"]
CHORAL = ["Em", "F", "Em", "D#o", "Em", "G", "F", "B7"]
FUITE = ["Eo", "Fo", "F#o", "Go", "G#o", "Ao", "A#o", "B7"]
# Le dernier si bémol, monté d'un demi-ton comme tout A3, ramène en mi.
GRILLE = ["Em"] * 4 + A + A + CHORAL + FUITE + ["Em"] * 4 + A[:-1] + ["Em Bb7"]

# Une ligne par mesure, seize cases : « note:cases », R pour un silence.
SOURNOIS = """
E3:2 R:2 G3:2 R:2 B3:2 Bb3:2 A3:2 G3:2
F#3:2 R:2 E3:2 R:2 F3:3 R:1 C4:2 A3:2
E3:2 R:2 G3:2 R:2 B3:2 Bb3:2 B3:2 E4:2
D#4:5 R:1 C4:2 B3:3 R:5
E3:2 R:2 G3:2 R:2 B3:2 Bb3:2 A3:2 G3:2
A3:2 R:2 C4:2 R:2 E4:2 Eb4:2 D4:2 C4:2
A3:2 C4:2 F4:2 E4:2 D#4:2 B3:2 A3:2 F#3:2
G3:2 E3:2 R:4 E2:4 R:4
"""
MOINES = """
E3:8 G3:8
F3:8 A3:8
G3:8 E3:8
F#3:8 D#3:8
E3:8 G3:8
B3:8 D4:8
C4:8 A3:8
B3:12 R:4
"""
FANTOME = """
B4:12 E5:4
C5:12 A4:4
B4:8 G4:8
A4:8 C5:8
B4:12 E5:4
D5:8 G5:8
F5:8 A5:8
D#5:14 R:2
"""


def lire(partie):
    for mesure, ligne in enumerate(partie.strip().splitlines()):
        case = 0
        for evenement in ligne.split():
            nom, cases = evenement.split(":")
            if nom != "R":
                yield mesure, case / 4, note(nom), int(cases) / 4
            case += int(cases)
        assert case == 16, ligne


def ton(mesure):
    return 1 if mesure % MESURES >= A3 else 0


def accord(mesure, temps):
    """Fondamentale grave, puis notes de l'accord dans l'octave au-dessus de mi 3."""
    mesure %= MESURES
    noms = GRILLE[mesure].split()
    racine, intervalles = ACCORDS[noms[min(int(temps // 2), len(noms) - 1)]]
    racine = note(racine) + ton(mesure)
    return racine, intervalles, sorted(52 + (racine + i - 52) % 12 for i in intervalles)


def chanter(piste, instrument, partie, debut, octave=0, volume=0.2, pan=0.0, tenue=0.7):
    for mesure, temps, m, duree in lire(partie):
        poser(piste, instrument(m + ton(debut) + 12 * octave, duree * TEMPS * tenue), debut + mesure, temps, volume, pan)


def moines(mesure, temps, m, duree, volume=1.0):
    for ecart, pan in ((0, -0.5), (0.11, 0.5), (-12, -0.15), (-11.93, 0.2)):
        poser("moines", moine(m + ton(mesure) + ecart, duree * TEMPS), mesure, temps, 0.15 * volume, pan, 0.015)


def riff(mesure, volume=1.0):
    """La basse rampe : mi… mi-sol… si bémol-si."""
    racine, (_, tierce, _), _ = accord(mesure, 0)
    if " " in GRILLE[mesure]:
        racine2 = accord(mesure, 2)[0]
        notes = [(0, racine, .35), (1, racine + 7, .2), (1.5, racine, .2), (2, racine2, .35), (3, racine2 + 7, .2), (3.5, racine2 + 12, .2)]
    else:
        notes = [(0, racine, .45), (1.5, racine, .2), (2, racine + tierce, .3), (3, racine + 6, .2), (3.5, racine + 7, .2)]
    for temps, m, duree in notes:
        poser("basse", tuba(m, duree * 0.8), mesure, temps, 0.40 * volume)


def batterie(mesure, rails=0.0, forge=True):
    for temps in (0, 2.5):
        poser("batterie", caisse_grave(), mesure, temps, 0.55)
    poser("batterie", timbale(40 + ton(mesure)), mesure, 0, 0.22, -0.2)
    if forge:
        poser("pioche", pioche(), mesure, 1, 0.16, 0.45)
        poser("pioche", enclume(), mesure, 3, 0.20, -0.45)
    for i in range(8):
        poser("batterie", balai(), mesure, i / 2, 0.16 if i % 2 else 0.07, -0.2, 0.002)
    if rails:  # tacatac… tacatac…
        for i in range(16):
            if i % 4 != 3:
                poser("rails", rail(1 if i % 4 == 0 else 0.6), mesure, i / 4, rails, 0.25, 0.002)


def theme(debut, meneurs):
    for instrument in meneurs:
        if instrument == "basson":
            chanter("basson", basson, SOURNOIS, debut, 0, 0.26, -0.1)
        elif instrument == "trombone":
            chanter("trombone", lambda m, d: wah(m, max(d, 0.16)), SOURNOIS, debut, 0, 0.20, 0.2)
        elif instrument == "kazoo":
            chanter("kazoo", kazoo, SOURNOIS, debut, 0, 0.09, 0.0)
        elif instrument == "os":  # un squelette double tout à l'octave
            chanter("os", lambda m, d: marimba(m), SOURNOIS, debut, 2, 0.16, 0.35)


def os_qui_claquent(debut):
    """Contrechant de squelette : le chromatisme en doubles croches entre deux pas."""
    t = ton(debut)
    for mesure in (0, 2, 4):
        for temps in (0.5, 1.5):
            for i, k in enumerate((0, 1)):
                poser("os", marimba(note("E5") + t + k), debut + mesure, temps + i / 4, 0.16, 0.5, 0.002)
    for mesure in (3, 7):  # dégringolade
        for i in range(6):
            poser("os", marimba(note("B5") + t - i), debut + mesure, 2.5 + i / 4, 0.18, 0.6 - 0.2 * i, 0.002)


def composer():
    # Au fond de la mine, des moines et des coups de pioche.
    for mesure, nom in ((0, "E3"), (1, "F3"), (2, "E3"), (3, "D#3")):
        moines(INTRO + mesure, 0, note(nom), 3.2, 1.1)
        poser("batterie", timbale(40), mesure, 0, 0.45, -0.2)
        poser("batterie", timbale(40), mesure, 3.5, 0.22, -0.2)
        for temps in (1, 3):
            poser("pioche", pioche(), INTRO + mesure, temps, 0.13 if temps == 1 else 0.18, (-0.5, 0.5)[temps == 1])
        if mesure >= 2:
            riff(mesure, 0.9)
    for mesure, temps in ((0, 2), (1, 2.5), (1, 3.25), (2, 1.5)):
        poser("lave", blop(95 + 25 * mesure, 300 + 60 * mesure), INTRO + mesure, temps, 0.22, 0.5 - 0.5 * mesure)
    poser("cordes", tremolo(note("B4"), 4 * TEMPS, True), INTRO + 3, 0, 0.07, 0.4)
    poser("bruitages", canard(64, 0.12), INTRO + 3, 2.5, 0.13, 0.5)  # quelqu'un n'est pas rassuré

    # A : le basson sur la pointe des pieds.
    for mesure in range(A1, B):
        riff(mesure)
        batterie(mesure, 0.0 if mesure < A2 else 0.09, forge=mesure >= A1 + 2)
        if mesure % 2:
            poser("lave", blop(100, 300), mesure, 3.5, 0.18, (-0.6, 0.6)[mesure % 4 == 1])
    theme(A1, ("basson",))
    for i in range(4):  # l'écho du squelette
        poser("os", marimba(note("B4") + (0, 1, 0, -2)[i]), A1 + 3, 3 + i / 4, 0.22, 0.5)
    poser("lave", rot(), A1 + 7, 3, 0.26, -0.3)

    # A : le trombone s'en mêle, les violons tremblent.
    theme(A2, ("basson", "trombone"))
    os_qui_claquent(A2)
    for mesure in range(8):
        for m in accord(A2 + mesure, 0)[2][:2]:
            if " " not in GRILLE[A2 + mesure]:
                poser("cordes", tremolo(m + 12, 4 * TEMPS * 0.95), A2 + mesure, 0, 0.022, 0.4)
    for ecart, pan in ((0, -0.5), (0.1, 0.5)):
        poser("voix", gou(note("B3") + ecart, 0.2, 2), A2 + 3, 3, 0.18, pan)
    poser("cuivres", cuivre(note("E1") + 12, 0.8), A2 + 7, 2, 0.30, 0.2)
    poser("bruitages", canard(62, 0.12), A2 + 7, 3.5, 0.15, 0.5)

    # B : chœur des moines et thérémine.
    for mesure, temps, m, duree in lire(MOINES):
        moines(B + mesure, temps, m, duree * 0.95, 1.25)
    precedente = note("E4")
    for mesure, temps, m, duree in lire(FANTOME):
        poser("theremine", theremine(m, duree * TEMPS, precedente), B + mesure, temps, 0.16, 0.15, 0)
        precedente = m
    for mesure in range(B, C):
        n = mesure - B
        racine, _, notes = accord(mesure, 0)
        for temps in (0, 1.5, 3) if n < 4 else (0, 1, 1.5, 2, 3, 3.5):
            poser("basse", tuba(racine, 0.2), mesure, temps, 0.36)
        poser("batterie", timbale(40), mesure, 0, 0.40, -0.2)
        poser("batterie", caisse_grave(), mesure, 2.5, 0.45)
        poser("pioche", enclume(), mesure, 2, 0.18, -0.45)
        for i in range(16):  # un wagonnet approche
            if i % 4 != 3:
                poser("rails", rail(1 if i % 4 == 0 else 0.6), mesure, i / 4, 0.05 + 0.014 * n, 0.6 - 0.15 * n, 0.002)
        for m in notes:
            poser("cordes", tremolo(m + 12, 4 * TEMPS * 0.95), mesure, 0, 0.012 + 0.002 * n, -0.4)
    for i in range(16):
        poser("batterie", timbale(47), C - 1, i / 4, 0.06 + 0.014 * i, 0.2, 0.002)
    poser("bruitages", couic(90, 0.3), C - 1, 3, 0.07, 0.5)

    # C : le wagonnet fou. Un demi-ton de plus par mesure, sans jamais freiner.
    for mesure in range(C, DYNAMITE):
        n = mesure - C
        racine, intervalles, _ = accord(mesure, 0)
        for i in range(8):
            poser("basse", tuba(racine + (0, 0, 12, 0, 0, 12, 0, 6)[i] - (12 if racine > 44 else 0), 0.11), mesure, i / 2, 0.36)
        batterie(mesure, 0.20)
        for temps in (1.75, 3.25, 3.75):
            poser("batterie", caisse_grave(), mesure, temps, 0.35)
        for temps, duree in ((0, 0.3), (1.5, 0.16), (3, 0.16)):
            for k in intervalles:
                poser("cuivres", cuivre(52 + (racine - 52) % 12 + k, duree), mesure, temps, 0.11, 0.3 - 0.2 * (k > 4))
        arpege = [0, 3, 6, 9, 12, 9, 6, 3] * 2 if n % 2 == 0 else [12, 9, 6, 3, 0, 3, 6, 9] * 2
        for i, k in enumerate(arpege):
            m = 64 + (racine - 64) % 12 + k
            poser("os", marimba(m), mesure, i / 4, 0.17 if i % 4 else 0.25, 0.4, 0.002)
            if i % 2 == 0:
                poser("basson", basson(m - 12, 0.11), mesure, i / 4, 0.17, -0.3, 0.002)
    for mesure in (2, 6):
        poser("bruitages", vapeur(note("C5") + mesure, 0.16), C + mesure, 2, 0.06, -0.4)
        poser("bruitages", vapeur(note("C5") + mesure, 0.55), C + mesure, 2.75, 0.06, -0.4)
    for mesure, base in ((1, 57), (5, 61)):  # les passagers
        for ecart, pan in ((0, -0.6), (4, 0.6), (7.1, 0.0)):
            poser("voix", gou(base + ecart, 3.2 * TEMPS, 9), C + mesure, 0.5, 0.11, pan, 0.02)
    poser("batterie", cymbale(), C, 0, 0.18)
    poser("bruitages", freins(2 * TEMPS), DYNAMITE - 1, 2, 0.05, 0.2)

    # Silence. « Gou ? » demande l'écho… qui répond une octave trop bas.
    poser("batterie", bidon(45), DYNAMITE, 0, 0.30)
    poser("bruitages", saut(60), DYNAMITE, 0.25, 0.16, 0.3)
    for i in range(5):
        poser("voix", gou(note("E4"), 0.30, 3), DYNAMITE + (1 + i) // 4, (1 + i) % 4, 0.30 * 0.55 ** i, (-0.5, 0.5)[i % 2], 0)
    for ecart, pan in ((0, -0.3), (0.12, 0.3), (12, 0)):
        poser("voix", gou(note("E2") + ecart, 0.75, -1), DYNAMITE + 1, 2, 0.36, pan)
    poser("bruitages", canard(69, 0.10), DYNAMITE + 1, 3.5, 0.20, 0.6)
    # La mèche… la mèche… pschit. Puis BOUM.
    poser("bruitages", meche(4.6 * TEMPS), DYNAMITE + 1, 3, 0.10, 0.4)
    for i in range(8):
        poser("batterie", bloc((1250, 940)[i % 2]), DYNAMITE + 2, i / 2, 0.14 + 0.012 * i, 0.4)
        if i % 2 == 0:
            poser("basson", basson(note("E2") + i // 2, 0.12), DYNAMITE + 2, i / 2, 0.24)
    poser("cordes", tremolo(note("F4"), 3.6 * TEMPS, True), DYNAMITE + 2, 0, 0.07, -0.4)
    poser("cordes", tremolo(note("E4"), 3.6 * TEMPS, True), DYNAMITE + 2, 0, 0.07, 0.4)
    poser("bruitages", bulle(500, 1300), DYNAMITE + 3, 0, 0.28, 0.4)
    poser("voix", gou(note("G4"), 0.22, 3), DYNAMITE + 3, 1, 0.20, -0.5)
    poser("boum", boum(), DYNAMITE + 3, 2, 0.55)
    poser("batterie", timbale(36, 1.2), DYNAMITE + 3, 2, 0.5)
    for i in range(6):  # les gravats
        poser("batterie", bidon(56 - 3 * i), DYNAMITE + 3, 2.75 + i / 5, 0.14, -0.6 + 0.24 * i)

    # A un demi-ton plus haut : toute la mine s'y met.
    theme(A3, ("basson", "trombone", "kazoo", "os"))
    for mesure in range(A3, MESURES):
        n = mesure - A3
        riff(mesure)
        batterie(mesure, 0.14)
        for temps in (0, 2):
            racine = accord(mesure, temps)[0]
            if " " in GRILLE[mesure] or temps == 0:
                duree = 1.8 if " " in GRILLE[mesure] else 3.6
                moines(mesure, temps, 40 + (racine - 40) % 12 + 12 - ton(mesure), duree, 0.8)
        for k in accord(mesure, 0)[1]:
            poser("cuivres", cuivre(40 + (accord(mesure, 0)[0] - 40) % 12 + 12 + k, 0.22), mesure, 0, 0.08, 0.3)
        poser("lave", blop(90 + 10 * n, 280 + 20 * n), mesure, 3.5, 0.18, (-0.6, 0.6)[n % 2])
    poser("batterie", cymbale(), A3, 0, 0.16)
    poser("lave", rot(0.45), A3 + 3, 3, 0.24, 0.3)
    poser("cuivres", cuivre(note("F2"), 0.7), A3 + 7, 2, 0.24)


if __name__ == "__main__":
    composer()
    g.exporter(SORTIE)
