#!/usr/bin/env python3
"""Musique des Toits du néon : synthwave de dessin animé, jouée par des robots un peu bêtes.

    uv run --with numpy --with scipy --with soundfile outils/generer_musique_toits.py

48 mesures à 124 bpm (93 s), en boucle, en la mineur : un néon s'allume mal, couplet, refrain,
couplet au kazoo, dispute de robots, panne de courant, puis refrain un ton plus haut.
"""
from functools import lru_cache
from pathlib import Path

import numpy as np

import generer_musique as g
from generer_musique import (SR, axe, boing, bulle, enveloppe, filtre, flute_a_coulisse, formants, gou,
                             hz, note, phase, poser, siffle)
from generer_musique_bouing import canard, cymbale, kazoo, ressort, saut

g.BPM = 124
g.TEMPS = TEMPS = 60 / g.BPM
g.MESURES = MESURES = 48
g.N = round(MESURES * 4 * TEMPS * SR)
g.SWING = 0.54
g.REVERB = dict(basse=0.02, arpege=0.16, nappe=0.28, meneur=0.20, kazoo=0.12, sifflet=0.30, robots=0.16,
                chorale=0.28, voix=0.30, batterie=0.10, caisse=0.12, toms=0.22, neon=0.18, gadgets=0.22,
                ressort=0.14)
g.NIVEAU = {nom: 1.0 for nom in g.REVERB} | dict(basse=0.52, batterie=0.8, caisse=1.4, arpege=1.7, chorale=1.4,
                                                 gadgets=1.3, nappe=1.15, robots=0.9, neon=0.85)
SORTIE = Path(__file__).resolve().parents[1] / "goo-goo-kart/ui/musique/toits.ogg"
alea = np.random.default_rng(47)

INTRO, A1, B1, A2, ROBOTS, PANNE, B2 = 0, 4, 12, 20, 28, 36, 40


def ville(x):
    """Grands toits la nuit : réverbération claire et large, par convolution circulaire."""
    n = int(2.2 * SR)
    t = np.arange(n) / SR
    alea_piece = np.random.default_rng(9)
    sortie = np.zeros_like(x)
    for canal in range(2):
        rep = filtre(alea_piece.normal(0, 1, n), 6500, "lowpass", 1) * np.exp(-t / 0.42)
        rep = filtre(rep, 300, "highpass", 1)
        rep[:int(0.020 * SR)] = 0
        rep /= np.sqrt(np.sum(rep ** 2))
        sortie[:, canal] = np.fft.irfft(np.fft.rfft(x[:, canal]) * np.fft.rfft(rep, g.N), g.N)
    return sortie


g.reverberer = ville


# ------------------------------------------------------------ synthétiseurs

def scie(f, depart=0.0):
    """Dent de scie sans repliement (PolyBLEP)."""
    pas = f / SR
    p = (np.cumsum(pas) + depart) % 1
    y = 2 * p - 1
    debut, fin = p < pas, p > 1 - pas
    x = p[debut] / pas[debut]
    y[debut] -= 2 * x - x * x - 1
    x = (p[fin] - 1) / pas[fin]
    y[fin] -= x * x + 2 * x + 1
    return y


def balayage(x, coupure):
    """Passe-bas dont la coupure bouge, par fondu entre des filtres fixes."""
    coupures = np.geomspace(200, 12000, 9)
    place = np.interp(np.log(coupure), np.log(coupures), np.arange(9))
    return sum(filtre(x, fc, "lowpass") * np.clip(1 - np.abs(place - i), 0, 1) for i, fc in enumerate(coupures))


def broyer(x, pas=4):
    """Vieille puce électronique : un échantillon sur « pas »."""
    return filtre(np.repeat(x[::pas], pas)[:len(x)], 7500, "lowpass")


def meneur(m, duree, de=None):
    """Synthé carré qui glisse d'une note à l'autre."""
    t = axe(duree + 0.05)
    de = m - 2 if de is None else np.clip(de, m - 7, m + 7)
    vibrato = 0.22 * np.clip((t - 0.18) / 0.15, 0, 1) * np.sin(2 * np.pi * 5.8 * t)
    f = hz(m + (de - m) * np.exp(-t / 0.022) + vibrato)
    son = scie(f) - scie(f, 0.36 + 0.12 * np.sin(2 * np.pi * 0.9 * t))
    son += 0.5 * scie(f * 1.006, 0.3) + 0.5 * np.sin(phase(f / 2))
    return balayage(son, 1400 + 4200 * np.exp(-t / 0.16)) * enveloppe(len(t), 0.006, 0.05) * (0.7 + 0.3 * np.exp(-t / 0.15))


def nappe(m, duree, graine):
    """Cinq scies désaccordées."""
    t = axe(duree + 0.1)
    tirage = np.random.default_rng(graine * 100 + m)
    f = hz(np.full(len(t), float(m)))
    son = sum(scie(f * 2 ** (e / 12), tirage.uniform()) for e in (-0.14, -0.06, 0, 0.07, 0.15))
    return filtre(son, 3200, "lowpass") * enveloppe(len(t), 0.05, 0.12)


@lru_cache(None)
def perle(m, coupure):
    """Petite note d'arpégiateur."""
    t = axe(0.26)
    f = hz(np.full(len(t), float(m)))
    son = scie(f) - scie(f, 0.25)
    return balayage(son, 300 + coupure * np.exp(-t / 0.05)) * np.exp(-t / 0.09) * enveloppe(len(t), 0.002, 0.06)


@lru_cache(None)
def elastique(m, duree):
    """Basse en caoutchouc : « bwoup »."""
    t = axe(duree + 0.04)
    f = hz(m + 7 * np.exp(-t / 0.014) - 1.2 * np.clip(t / duree * 2 - 1, 0, 1))
    ouvert = np.exp(-t / 0.075)
    son = formants(f, [(160 + 1150 * ouvert, 130, 1.0), (hz(m), 70, 0.8)], 24)
    return np.tanh(1.4 * son + 0.7 * np.sin(phase(f))) * enveloppe(len(t), 0.004, 0.04)


# ------------------------------------------------------- robots et gadgets

VOYELLES = {"ou": (330, 780, 2300), "a": (760, 1280, 2600), "i": (310, 2250, 3000), "o": (470, 880, 2500)}
MOTS = {"gou": ("ou", "ou"), "wa": ("ou", "a"), "wi": ("ou", "i"), "ya": ("i", "a"), "wo": ("a", "o")}


def robot(m, duree, mot="gou", monte=0.0):
    """Robot qui ne connaît que des mots idiots. monte : demi-tons gagnés, par marches."""
    t = axe(duree)
    u = t / duree
    de, vers = (VOYELLES[v] for v in MOTS[mot])
    passe = np.clip(u / 0.45, 0, 1) ** 1.5
    f1, f2, f3 = (a + (b - a) * passe for a, b in zip(de, vers))
    attaque = np.exp(-t / 0.03)
    f = hz(m + np.floor(u * 4) / 3 * monte)
    son = formants(f, [(f1 - 90 * attaque, 75, 1.0), (f2 + (900 * attaque if mot == "gou" else 0), 120, 0.7),
                       (f3, 220, 0.25)], int(np.clip(5000 / hz(m), 8, 44)))
    son *= 0.8 + 0.2 * np.sign(np.sin(2 * np.pi * 62 * t))  # ferraille
    return broyer(np.tanh(1.6 * son)) * enveloppe(len(t), 0.010, 0.04)


def bip(de, a, duree):
    t = axe(duree)
    p = phase(de * (a / de) ** (t / duree))
    return (np.sin(p) + 0.25 * np.sin(3 * p)) * enveloppe(len(t), 0.004, 0.012)


def laser():
    """« Piou ! »"""
    t = axe(0.32)
    p = phase(220 + 3600 * np.exp(-t / 0.055))
    return (np.sin(p) + 0.35 * np.sin(2 * p)) * np.exp(-t / 0.10) * enveloppe(len(t), 0.002, 0.06)


def tube(duree, faux_contact=True, grave=45):
    """Néon qui grésille, accordé sur le la."""
    t = axe(duree)
    p = phase(np.full(len(t), hz(grave)))
    son = sum(np.sin(h * p + h * h) / h ** 0.6 for h in range(2, 46))
    son = filtre(son, [350, 5000], "bandpass", 1)
    if faux_contact:
        k = int(duree * 28) + 2
        son *= filtre(np.repeat(alea.random(k) < 0.6, SR // 28)[:len(t)].astype(float), 400, "lowpass", 1)
    return son * 0.25 * enveloppe(len(t), 0.004, 0.015)


def tink():
    """Le starter frappe le tube de verre."""
    t = axe(0.35)
    return sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in (
        (2637, 1, .09), (4186, .6, .06), (6645, .4, .04), (1320, .3, .03))) * enveloppe(len(t), 0.001, 0.1)


def montee(duree):
    """Souffle qui gonfle jusqu'au refrain."""
    t = axe(duree)
    u = t / duree
    son = balayage(alea.normal(0, 1, len(t)), 300 * 30 ** u) + 0.5 * balayage(scie(hz(45 + 24 * u ** 2)), 300 * 25 ** u)
    return son * u ** 2 * enveloppe(len(t), 0.02, 0.01)


def grosse_caisse():
    t = axe(0.3)
    son = np.sin(phase(48 + 150 * np.exp(-t / 0.018))) * np.exp(-t / 0.11)
    son += 0.25 * filtre(alea.normal(0, 1, len(t)), 2500, "highpass", 1) * np.exp(-t / 0.004)
    return np.tanh(1.5 * son) * enveloppe(len(t), 0.001, 0.08)


def caisse_claire():
    """Caisse claire des années 80 : réverbération coupée net."""
    t = axe(0.26)
    bruit = alea.normal(0, 1, len(t))
    son = filtre(bruit, [700, 5000], "bandpass", 1) * (np.exp(-t / 0.03) + 0.45 * (t < 0.17))
    son += 0.9 * np.sin(phase(185 + 90 * np.exp(-t / 0.01))) * np.exp(-t / 0.06)
    return np.tanh(son) * enveloppe(len(t), 0.001, 0.07)


def charleston(ouvert=False):
    t = axe(0.2)
    return filtre(alea.normal(0, 1, len(t)), 7500, "highpass") * np.exp(-t / (0.06 if ouvert else 0.016))


def tom(m):
    """« Pouuu » : tom électronique hexagonal."""
    t = axe(0.45)
    f = hz(m - 7 * np.clip(t / 0.3, 0, 1) + 12 * np.exp(-t / 0.018))
    son = np.sin(phase(f)) + 0.25 * filtre(alea.normal(0, 1, len(t)), 3000, "lowpass", 1) * np.exp(-t / 0.02)
    return np.tanh(1.4 * son) * np.exp(-t / 0.17) * enveloppe(len(t), 0.001, 0.1)


# --------------------------------------------------------------- partition

# Fondamentale et accord (en demi-tons au-dessus d'elle).
ACCORDS = {"Am": ("A1", (0, 3, 7)), "F": ("F1", (0, 4, 7)), "G": ("G1", (0, 4, 7)), "C": ("C2", (0, 4, 7)),
           "Em": ("E1", (0, 3, 7)), "Dm": ("D2", (0, 3, 7)), "E7": ("E1", (0, 4, 10)), "D7": ("D2", (0, 4, 10)),
           "D": ("D2", (0, 4, 7))}
COUPLET_ACCORDS = ["Am", "Am", "F", "G", "Am", "Am", "Dm G", "E7"]
REFRAIN_ACCORDS = ["F", "G", "Em", "Am", "F", "G", "C", "C E7"]
DISPUTE = ["Am", "Am", "D7", "D7", "Am", "Am", "F", "E7"]
# Le dernier refrain sonne un ton plus haut : son « D D7 » devient mi 7 et ramène en la mineur.
GRILLE = (["Am", "Am", "F", "E7"] + COUPLET_ACCORDS + REFRAIN_ACCORDS + COUPLET_ACCORDS + DISPUTE
          + ["Am", "Am", "D7", "D7"] + REFRAIN_ACCORDS[:-1] + ["D D7"])

# Une ligne par mesure, seize cases : « note:cases », R pour un silence.
COUPLET = """
A4:2 A4:1 R:1 C5:2 A4:2 E5:3 R:1 D5:2 C5:2
D5:2 C5:2 A4:2 G4:2 A4:3 R:5
A4:2 A4:1 R:1 C5:2 A4:2 F5:3 R:1 E5:2 C5:2
D5:2 E5:2 D5:2 B4:2 G4:3 R:5
A4:2 A4:1 R:1 C5:2 A4:2 E5:3 R:1 G5:2 E5:2
A5:2 G5:2 E5:2 C5:2 D5:2 D#5:2 E5:2 R:2
F5:2 E5:1 F5:1 A5:2 F5:2 G5:2 F5:1 G5:1 B5:2 D5:2
E5:2 G#5:2 B5:2 G#5:2 E5:3 R:5
"""
REFRAIN = """
C5:3 C5:1 F5:4 A5:6 G5:2
G5:3 F5:1 G5:4 B5:4 A5:2 G5:2
E5:3 E5:1 G5:4 B5:6 A5:2
A5:3 G5:1 E5:4 C5:4 R:4
C5:3 C5:1 F5:4 A5:6 C6:2
B5:3 A5:1 G5:4 D5:4 G5:4
E5:2 G5:2 C6:3 B5:1 C6:2 G5:2 E5:2 G5:2
"""
FIN_1 = REFRAIN + "C6:6 R:2 B4:2 G#4:2 B4:2 D5:2"
FIN_2 = REFRAIN + "A5:2 F#5:2 D5:4 C5:2 A4:2 F#4:2 D4:2"
# Les deux robots ne sont d'accord sur rien.
ROBOT_GRAVE = """
A3:2 R:1 A3:1 C4:2 A3:2 R:8
R:16
D4:2 R:1 D4:1 F#4:2 D4:2 C4:2 A3:2 R:4
R:16
A3:2 C4:2 R:4 A3:2 C4:2 R:4
A3:2 R:2 A3:2 R:2 C4:2 R:2 C4:2 R:2
F3:4 A3:4 C4:4 A3:4
E3:2 R:2 E3:2 R:2 E3:1 E3:1 E3:1 E3:1 E3:4
"""
ROBOT_AIGU = """
R:16
A4:2 C5:2 E5:2 G5:2 A5:4 R:4
R:16
R:2 A5:1 R:1 F#5:1 R:1 D5:1 R:1 C5:4 D5:4
R:4 E5:2 A5:2 R:4 G5:2 A5:2
R:2 E5:2 R:2 E5:2 R:2 G5:2 R:2 G5:2
A5:4 F5:4 A5:4 C6:4
R:2 G#5:2 R:2 G#5:2 B5:1 B5:1 B5:1 B5:1 B5:4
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
    return 2 if mesure % MESURES >= B2 else 0


def accord(mesure, temps):
    """Fondamentale grave, puis notes de l'accord à partir de fa 3."""
    mesure %= MESURES
    noms = GRILLE[mesure].split()
    racine, intervalles = ACCORDS[noms[min(int(temps // 2), len(noms) - 1)]]
    racine = note(racine) + ton(mesure)
    return racine, sorted(53 + (racine + i - 53) % 12 for i in intervalles)


def chanter(piste, instrument, partie, debut, octave=0, volume=0.2, pan=0.0, tenue=0.85, echo=0.0):
    """instrument(midi, secondes, note précédente) rend un son."""
    precedente = None
    for mesure, temps, m, duree in lire(partie):
        m += ton(debut) + 12 * octave
        son = instrument(m, duree * TEMPS * tenue, precedente)
        poser(piste, son, debut + mesure, temps, volume, pan, 0)
        if echo:
            poser(piste, son, debut + mesure, temps + 0.75, volume * echo, pan - 0.6, 0)
            poser(piste, son, debut + mesure, temps + 1.5, volume * echo ** 2, pan + 0.6, 0)
        precedente = m


def basse(mesure, force=1.0):
    """« Bwoup-bwip » : fondamentale, octave, et une pirouette en fin de mesure."""
    for i in range(8):
        racine = accord(mesure, i / 2)[0]
        saut_de = (0, 12, 0, 12, 0, 12, 7, 12)[i]
        poser("basse", elastique(racine + saut_de, 0.15 if i % 2 else 0.19), mesure, i / 2, 0.36 * force, 0, 0)


def arpege(mesure, volume=0.10, coupure=4000):
    for i in range(16):
        notes = accord(mesure, i / 4)[1]
        notes = notes + [n + 12 for n in notes]
        poser("arpege", perle(notes[(0, 2, 4, 3, 5, 4, 2, 1)[i % 8]] + 12, coupure), mesure, i / 4,
              volume * (1.25 if i % 4 == 0 else 1), (-0.5, 0.5)[i % 2], 0)


def nappes(mesure, volume=0.03):
    temps = (0, 2) if " " in GRILLE[mesure % MESURES] else (0,)
    for debut in temps:
        for m in accord(mesure, debut)[1]:
            for pan in (-0.7, 0.7):
                poser("nappe", nappe(m, 4 / len(temps) * TEMPS, 1 if pan < 0 else 2), mesure, debut, volume, pan, 0)


def batterie(mesure, quatre=False, caisse=True, roulement=False):
    for temps in (0, 1, 2, 3) if quatre else (0, 1.75, 2, 2.5):
        poser("batterie", grosse_caisse(), mesure, temps, 0.50 if temps == int(temps) else 0.32, 0, 0)
    if caisse:
        for temps in (1,) if roulement else (1, 3):
            poser("caisse", caisse_claire(), mesure, temps, 0.34, 0, 0)
    for i in range(8):
        poser("batterie", charleston(i % 2 == 1 and quatre), mesure, i / 2, 0.15 if i % 2 else 0.08, 0.3, 0)
    if roulement:  # pouuu pouuu pouuu
        for i, m in enumerate((64, 64, 59, 59, 54, 49)):
            poser("toms", tom(m), mesure, 2.5 + i / 4, 0.28, -0.6 + 0.24 * i, 0)


def gougou(mesure, temps, bas, haut, volume=1.0):
    """« Gou-gou ! » en accord, par toute la chaîne de montage."""
    t = ton(mesure)
    for m, decalage, duree, monte in ((note(bas), 0, 0.17, 0), (note(haut), 0.5, 0.36, 2)):
        for ecart, pan in ((0, 0), (-5, -0.6), (-12, 0.6)):
            poser("chorale", robot(m + t + ecart, duree, "gou", monte), mesure, temps + decalage, 0.17 * volume, pan, 0)


def bavardage(mesure, temps, nombre=6, pan=0.5, volume=0.09):
    """« Bip-bidou-bip » : un petit robot commente."""
    gamme = [hz(note(n)) for n in ("A5", "C6", "D6", "E6", "G6", "A6")]
    for i in range(nombre):
        de, a = alea.choice(gamme, 2)
        poser("gadgets", bip(de, a, 0.075), mesure, temps + i / 4, volume, pan, 0)


def composer():
    # Le néon s'allume. Mal.
    for temps, duree, faux in ((0, 0.10, False), (0.75, 0.06, False), (1.5, 0.30, True), (3, 0.08, False),
                               (3.5, 0.06, False), (4, 0.9, True), (6.5, 0.07, False), (7, 3.0, False)):
        poser("neon", tube(duree, faux), INTRO, temps, 0.30, -0.35, 0)
        poser("neon", tink(), INTRO, temps, 0.10, -0.35, 0)
    for mesure in range(INTRO, A1):
        arpege(mesure, 0.06 + 0.015 * mesure, 700 * 1.8 ** mesure)
        for temps in (0, 1, 2, 3):
            poser("batterie", grosse_caisse(), mesure, temps, 0.28 + 0.06 * mesure, 0, 0)
        if mesure >= 1:
            nappes(mesure, 0.010 * mesure)
        if mesure >= 2:
            basse(mesure, 0.8)
    for ecart, pan in ((0, -0.4), (0.1, 0.4)):
        poser("voix", gou(note("A3") + ecart, 0.22, 3), INTRO + 1, 2, 0.22, pan)
    bavardage(INTRO + 2, 2)
    for i, m in enumerate((64, 64, 59, 59, 54, 54, 49, 49)):
        poser("toms", tom(m), A1 - 1, 2 + i / 4, 0.26, -0.7 + 0.2 * i, 0)

    # Couplet : le synthé sautille, les robots répondent « gou-gou ».
    for mesure in range(8):
        basse(A1 + mesure)
        arpege(A1 + mesure, 0.065, 2200)
        batterie(A1 + mesure, roulement=mesure == 7)
    chanter("meneur", meneur, COUPLET, A1, 0, 0.16, 0.0, 0.7)
    gougou(A1 + 1, 3, "E4", "A4")
    for temps in (3, 3.5):
        poser("gadgets", laser(), A1 + 3, temps, 0.14, -0.5 if temps == 3 else 0.5, 0)
    gougou(A1 + 5, 3.5, "E4", "A4", 0.7)

    # Refrain : toutes les enseignes allumées.
    refrain(B1, FIN_1, ("meneur",))

    # Couplet : le kazoo prend la main, un ressort a grillé.
    for mesure in range(8):
        basse(A2 + mesure)
        arpege(A2 + mesure, 0.085, 3200)
        batterie(A2 + mesure, quatre=mesure >= 4, roulement=mesure == 7)
        if mesure >= 4:
            nappes(A2 + mesure, 0.018)
        poser("ressort", saut(69 if mesure % 2 else 64), A2 + mesure, 1.5, 0.13, (-0.6, 0.6)[mesure % 2], 0)
    chanter("kazoo", lambda m, d, _: kazoo(m, d), COUPLET, A2, -1, 0.15, -0.1, 0.8)
    chanter("meneur", meneur, COUPLET, A2, 0, 0.08, 0.3, 0.55, 0.35)
    gougou(A2 + 1, 3, "E4", "A4")
    poser("ressort", ressort(note("G3"), 0.6), A2 + 3, 3, 0.34, 0.3)
    bavardage(A2 + 5, 3, 4, -0.5)
    poser("gadgets", broyer(canard(60, 0.16), 6), A2 + 7, 3, 0.22, 0.5)
    poser("gadgets", broyer(canard(64, 0.20), 6), A2 + 7, 3.5, 0.22, -0.5)

    # La dispute. Le grand dit « gou », le petit dit « wi-wa ».
    for mesure in range(8):
        basse(ROBOTS + mesure)
        batterie(ROBOTS + mesure, quatre=mesure >= 4, caisse=mesure < 7)
        if mesure >= 4:
            arpege(ROBOTS + mesure, 0.04 + 0.015 * (mesure - 4), 1200 + 900 * (mesure - 4))
        if mesure % 4 == 1:
            poser("gadgets", boing(note("A2"), 0.5), ROBOTS + mesure, 3, 0.24, -0.4)
    for mesure, temps, m, duree in lire(ROBOT_GRAVE):
        mot = "wo" if duree >= 1 else "gou"
        for ecart, pan in ((0, -0.35), (-12, -0.25)):
            poser("robots", robot(m + ecart, duree * TEMPS * 0.85, mot), ROBOTS + mesure, temps, 0.20, pan, 0)
    for i, (mesure, temps, m, duree) in enumerate(lire(ROBOT_AIGU)):
        poser("robots", robot(m - 12, duree * TEMPS * 0.85, ("wi", "wa", "ya")[i % 3], 3 if duree >= 1 else 0),
              ROBOTS + mesure, temps, 0.26, 0.4, 0)
    for mesure in (0, 2):  # réflexion intense
        bavardage(ROBOTS + mesure, 2.5 if mesure == 0 else 3, 5 if mesure == 0 else 4, 0.5, 0.06)
    for i in range(16):
        poser("caisse", caisse_claire(), ROBOTS + 7, i / 4, 0.08 + 0.014 * i, 0, 0)
    poser("gadgets", montee(4 * TEMPS), ROBOTS + 7, 0, 0.07, 0, 0)

    # Panne de courant : la musique ralentit comme une bande qu'on lâche.
    basse(PANNE)
    arpege(PANNE, 0.10)
    nappes(PANNE, 0.03)
    batterie(PANNE, quatre=True)
    poser("robots", robot(note("A3"), 1.9, "wo"), PANNE, 0, 0.22, 0, 0)
    poser("batterie", cymbale(), PANNE, 0, 0.16, 0, 0)
    couper_le_courant()
    poser("neon", tink(), PANNE + 1, 0, 0.16, 0.3, 0)
    for ecart, pan in ((0, -0.3), (0.12, 0.3)):  # quelqu'un dans le noir
        poser("voix", gou(note("E4") + ecart, 0.30, 4), PANNE + 1, 1, 0.30, pan)
    poser("gadgets", broyer(canard(57, 0.16), 6), PANNE + 1, 2.5, 0.20, 0.6)
    poser("robots", robot(note("A2"), 0.5, "gou"), PANNE + 1, 3, 0.26, -0.5, 0)
    # On secoue le néon.
    for temps, duree, faux in ((0, 0.07, False), (0.5, 0.07, False), (1, 0.35, True), (2, 0.07, False),
                               (2.25, 0.07, False), (2.5, 0.6, True), (4, 1.93, False)):
        poser("neon", tube(duree, faux, 38), PANNE + 2, temps, 0.34, 0.2, 0)
        poser("neon", tink(), PANNE + 2, temps, 0.13, 0.2, 0)
    poser("gadgets", bulle(500, 1500), PANNE + 2, 3.5, 0.16, -0.4)
    poser("gadgets", montee(4 * TEMPS), PANNE + 3, 0, 0.09, 0, 0)
    poser("gadgets", flute_a_coulisse(note("D4"), note("D6"), 3.6 * TEMPS), PANNE + 3, 0, 0.07, -0.3, 0)
    arpege(PANNE + 3, 0.10, 2500)
    for i in range(8):
        poser("batterie", grosse_caisse(), PANNE + 3, i / 2, 0.24 + 0.03 * i, 0, 0)
    for i, m in enumerate((66, 66, 61, 61, 56, 56, 51, 51)):
        poser("toms", tom(m), PANNE + 3, 2 + i / 4, 0.30, -0.7 + 0.2 * i, 0)
    for i in range(4):
        poser("chorale", robot(note("D4") + (0, 4, 7, 12)[i], 0.2, "gou"), PANNE + 3, i, 0.17, (-0.5, 0.5)[i % 2], 0)

    # Refrain un ton plus haut : kazoo, sifflet, toute la ville.
    refrain(B2, FIN_2, ("meneur", "kazoo", "sifflet"))


def refrain(debut, partie, meneurs):
    t = ton(debut)
    poser("batterie", cymbale(), debut, 0, 0.20, 0, 0)
    for mesure in range(8):
        basse(debut + mesure)
        arpege(debut + mesure, 0.085, 4500)
        nappes(debut + mesure, 0.034)
        batterie(debut + mesure, quatre=True, roulement=mesure == 7 or (mesure == 3 and debut == B2))
        racine, notes = accord(debut + mesure, 0)
        if mesure not in (3, 7):  # la chorale ponctue
            for temps, duree in ((1.5, 0.15), (3.5, 0.15)):
                for m, pan in zip(notes, (-0.6, 0.6, 0)):
                    poser("chorale", robot(m, duree, "gou"), debut + mesure, temps, 0.10, pan, 0)
    chanter("meneur", meneur, partie, debut, 0, 0.16, 0.0, 0.92, 0.28)
    if "kazoo" in meneurs:
        chanter("kazoo", lambda m, d, _: kazoo(m, d), partie, debut, -1, 0.12, -0.2, 0.85)
    if "sifflet" in meneurs:
        chanter("sifflet", siffle, partie, debut, 0, 0.13, 0.25, 0.95)
    gougou(debut + 3, 3, "E4", "A4")
    for i, temps in enumerate((2.5, 3, 3.5)):
        poser("gadgets", laser(), debut + 5, temps, 0.10, (-0.6, 0, 0.6)[i], 0)
    if t:
        for temps, m in ((2, 69), (2.5, 74)):
            poser("ressort", ressort(m - 12, 0.4), debut + 1, temps + 1, 0.22, -0.5)
        bavardage(debut + 6, 2, 8, -0.6, 0.06)


def couper_le_courant():
    """Arrêt de bande sur la première mesure de la panne, puis silence complet."""
    d, n = int(g.instant(PANNE, 0)), int(4 * TEMPS * SR)
    u = np.arange(n) / n
    source = n * (u - u * u / 2)
    for piste in g.pistes.values():
        morceau = piste[d:d + n].copy()
        for canal in range(2):
            piste[d:d + n, canal] = np.interp(source, np.arange(n), morceau[:, canal]) * (1 - u ** 4)
        piste[d + n:d + 2 * n] = 0  # les queues de notes qui débordaient


def pomper():
    """Nappes et arpèges s'écrasent sous chaque coup de grosse caisse."""
    position = np.arange(g.N) / SR / TEMPS
    creux = np.exp(-(position % 1) * TEMPS / 0.10) * ((position // 4 < PANNE) | (position // 4 >= B2))
    for nom, force in (("nappe", 0.75), ("arpege", 0.45), ("meneur", 0.20), ("basse", 0.35)):
        g.pistes[nom] *= 1 - force * creux[:, None]


if __name__ == "__main__":
    composer()
    pomper()
    g.exporter(SORTIE)
