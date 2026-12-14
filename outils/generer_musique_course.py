#!/usr/bin/env python3
"""Musique des courses : galop de dessin animé, pied au plancher, avec les instruments des autres musiques.

    uv run --with numpy --with scipy --with soundfile outils/generer_musique_course.py

56 mesures à 168 bpm (80 s), en boucle, en sol : le moteur démarre, thème au kazoo, thème aux
ressorts, virage en mi mineur (les pneus crissent), turbo à l'eau gazeuse, thème un ton plus haut,
carambolage, la cloche du dernier tour, puis le thème une dernière fois avant de repartir.
"""
from pathlib import Path

import numpy as np

import generer_musique as g
from generer_musique import (SR, axe, bloc, boing, caisse_grave, corde, enveloppe, filtre, flute_a_coulisse, formants,
                             gou, hz, lire, marimba, note, phase, poser, pouet, tuba, wah)

reverberer = g.reverberer  # la petite pièce chaleureuse ; les modules importés la remplacent
from generer_musique_bouing import balai, bouing, canard, cymbale, kazoo, prout, ressort, saut, vache
from generer_musique_docks import bidon, cloche_de_bord
from generer_musique_toits import grosse_caisse, montee, tom

g.BPM = 168
g.TEMPS = TEMPS = 60 / g.BPM
g.MESURES = MESURES = 56
g.N = round(MESURES * 4 * TEMPS * SR)
g.SWING = 0.5  # croches droites : ça file
g.reverberer = reverberer
g.REVERB = dict(tuba=0.04, ukulele=0.08, batterie=0.07, kazoo=0.12, xylo=0.14, ressort=0.16, voix=0.20,
                trombone=0.18, bruitages=0.16, moteur=0.06, guimbarde=0.08)
g.NIVEAU = dict(tuba=1.0, ukulele=1.0, batterie=0.85, kazoo=1.0, xylo=0.75, ressort=0.9, voix=0.85,
                trombone=1.7, bruitages=1.0, moteur=0.8, guimbarde=0.9)
SORTIE = Path(__file__).resolve().parents[1] / "goo-goo-kart/ui/musique/course.ogg"
alea = np.random.default_rng(23)

MOTEUR, A1, A2, VIRAGE, TURBO, A3, CARAMBOLAGE, DERNIER, FINAL = 0, 4, 12, 20, 28, 32, 40, 44, 52


# ------------------------------------------------------------ bruits de course

def moteur(duree, de=31, a=50, cahots=0.0):
    """« Vrrroum » : des lèvres qui vibrent, de plus en plus vite. cahots : le moteur tousse."""
    t = axe(duree)
    u = t / duree
    f = hz(de + (a - de) * u ** 0.8 + 0.4 * np.sin(2 * np.pi * 9 * t))
    p = phase(f)
    levres = np.exp(-5 * (1 - np.cos(p)) / 2) - 0.25
    son = filtre(levres, [70, 1800], "bandpass", 1)  # le pot s'ouvre en montant dans les tours :
    son += (1 - u) * 0.5 * filtre(levres, [450, 900], "bandpass", 1) + u * 0.5 * filtre(levres, [1300, 2500], "bandpass", 1)
    son *= 1 + 0.6 * np.sin(phase(f / 4))  # les cylindres pétaradent
    if cahots:
        son *= filtre((np.sin(2 * np.pi * 4.5 * t) > -cahots).astype(float), 60, "lowpass", 1)
    son /= np.max(np.abs(son)) + 1e-9
    return np.tanh(2.2 * son) * enveloppe(len(t), 0.02, 0.08)


def crissement(duree=0.45, m=90):
    """Pneu qui crisse dans le virage."""
    t = axe(duree)
    u = t / duree
    p = phase(hz(m - 3 * u + 0.5 * np.sin(2 * np.pi * 23 * t)))
    son = (np.sin(p) + 0.3 * np.sin(2 * p)) * (1 + 0.4 * np.sin(2 * np.pi * 37 * t))
    son += 0.3 * filtre(alea.normal(0, 1, len(t)), [2500, 6000], "bandpass", 1)
    return son * enveloppe(len(t), 0.03, 0.12)


def caisse():
    """Caisse claire sèche de fanfare."""
    t = axe(0.18)
    son = filtre(alea.normal(0, 1, len(t)), [1200, 7000], "bandpass", 1) * np.exp(-t / 0.045)
    son += 0.8 * np.sin(phase(190 + 60 * np.exp(-t / 0.01))) * np.exp(-t / 0.05)
    return np.tanh(1.2 * son) * enveloppe(len(t), 0.001, 0.04)


# --------------------------------------------------------------- partition

# Basse, quinte, banjo (aigu).
ACCORDS = {
    "G": ("G2", "D3", "D4 G4 B4 D5"), "D7": ("D3", "A2", "D4 F#4 A4 C5"), "C": ("C3", "G2", "C4 E4 G4 C5"),
    "A7": ("A2", "E3", "C#4 E4 G4 A4"), "Em": ("E2", "B2", "E4 G4 B4 E5"), "Am": ("A2", "E3", "C4 E4 A4 C5"),
    "B7": ("B2", "F#2", "D#4 F#4 A4 B4"), "E7": ("E2", "B2", "D4 E4 G#4 B4"),
}
A = ["G", "G", "D7", "G", "C", "G", "A7 D7", "G D7"]
GRILLE = (["G", "G", "G", "D7"] + A + A
          + ["Em", "Em", "Am", "B7", "Em", "C", "Am B7", "B7"]
          + ["E7"] * 4 + A
          + ["G", "G", "G", "D7"]
          + ["G", "C", "D7", "G", "G", "C", "A7", "D7"]
          + ["G", "G", "A7 D7", "G D7"])
assert len(GRILLE) == MESURES

FANFARE = {
    1: "0 D5 .4; .5 G5 .4; 1 B5 .4; 1.5 D6 1.4",
    3: "0 C6 .4; .5 A5 .4; 1 F#5 .4; 1.5 A5 .4; 2 D6 1.4",
}
THEME = {
    0: "0 D5 .45; .5 G5 .45; 1 B5 .45; 1.5 D6 .9; 2.5 B5 .45; 3 G5 .9",
    1: "0 A5 .45; .5 B5 .45; 1 A5 .45; 1.5 G5 .45; 2 E5 .9; 3 D5 .9",
    2: "0 C5 .45; .5 D5 .45; 1 F#5 .45; 1.5 A5 .9; 2.5 C6 .45; 3 B5 .45; 3.5 A5 .45",
    3: "0 B5 .9; 1 G5 .45; 1.5 D5 1.3",
    4: "0 E5 .45; .5 G5 .45; 1 C6 .9; 2 B5 .45; 2.5 C6 .45; 3 E6 .9",
    5: "0 D6 .45; .5 B5 .45; 1 G5 .45; 1.5 D5 .45; 2 G5 .45; 2.5 B5 .45; 3 D6 .9",
    6: "0 C#6 .45; .5 B5 .45; 1 A5 .45; 1.5 G5 .45; 2 F#5 .45; 2.5 E5 .45; 3 D5 .45; 3.5 C5 .45",
    7: "0 B4 .45; .5 D5 .45; 1 G5 .9; 2 F#4 .45; 2.5 A4 .45; 3 C5 .45; 3.5 C#5 .45",
}
VIRAGE_CHANT = {
    0: "0 E5 .5; .5 F#5 .5; 1 G5 1.4; 2.5 F#5 .5; 3 E5 .9",
    1: "0 B4 1.4; 1.5 E5 .5; 2 G5 .5; 2.5 B5 1.4",
    2: "0 A5 1.4; 1.5 G5 .5; 2 E5 .5; 2.5 C5 1.4",
    3: "0 D#5 .5; .5 E5 .5; 1 F#5 .5; 1.5 A5 .9; 2.5 F#5 .5; 3 D#5 .9",
    4: "0 E5 .5; .5 F#5 .5; 1 G5 1.4; 2.5 B5 .5; 3 E6 .9",
    5: "0 E6 .5; .5 D6 .5; 1 C6 .9; 2 G5 .5; 2.5 E5 .5; 3 C5 .9",
    6: "0 C5 .5; .5 E5 .5; 1 A5 .9; 2 B4 .5; 2.5 D#5 .5; 3 F#5 .9",
    7: "0 B5 1.9; 2 A5 .5; 2.5 G5 .5; 3 F#5 .5; 3.5 D#5 .5",
}
DERNIER_TOUR = {
    0: "0 D5 .45; .5 G5 .45; 1 B5 .45; 1.5 G5 .45; 2 D6 .45; 2.5 B5 .45; 3 G5 .45; 3.5 D5 .45",
    1: "0 E5 .45; .5 G5 .45; 1 C6 .45; 1.5 G5 .45; 2 E6 .9; 3 C6 .9",
    2: "0 C6 .45; .5 A5 .45; 1 F#5 .45; 1.5 D5 .45; 2 A5 .45; 2.5 F#5 .45; 3 D5 .45; 3.5 C5 .45",
    3: "0 B4 .9; 1 D5 .9; 2 G5 1.8",
    4: "0 D5 .45; .5 G5 .45; 1 B5 .45; 1.5 G5 .45; 2 D6 .45; 2.5 B5 .45; 3 G5 .45; 3.5 D5 .45",
    5: "0 E5 .45; .5 G5 .45; 1 C6 .45; 1.5 E6 .45; 2 G6 .9; 3 E6 .9",
    6: "0 C#6 .45; .5 E6 .45; 1 C#6 .45; 1.5 A5 .45; 2 G5 .45; 2.5 E5 .45; 3 C#5 .45; 3.5 A4 .45",
    7: "0 D5 .45; .5 F#5 .45; 1 A5 .45; 1.5 C6 .45; 2 D6 .45; 2.5 C6 .45; 3 A5 .45; 3.5 F#5 .45",
}
DERNIER_THEME = {0: THEME[0], 1: THEME[1], 2: THEME[6], 3: THEME[7]}


def section(mesure):
    mesure %= MESURES
    for debut, nom in ((FINAL, "galop"), (DERNIER, "dernier"), (CARAMBOLAGE, "carambolage"), (A3, "galop"),
                       (TURBO, "turbo"), (VIRAGE, "virage"), (A1, "galop"), (MOTEUR, "moteur")):
        if mesure >= debut:
            return nom


def ton(mesure):
    """Après le turbo, le thème monte d'un ton."""
    return 2 if A3 <= mesure % MESURES < CARAMBOLAGE else 0


def accord(mesure, temps):
    mesure %= MESURES
    noms = GRILLE[mesure].split()
    basse, quinte, cordes = ACCORDS[noms[min(int(temps // 2), len(noms) - 1)]]
    t = ton(mesure)
    return note(basse) + t, note(quinte) + t, [note(n) + t for n in cordes.split()]


def gougou(mesure, temps, bas, haut, volume=1.0):
    for m, monte, decalage in ((bas, 0, 0), (haut, 1.0, 0.5)):
        for ecart, pan in ((0, -0.35), (0.09, 0.30)):
            poser("voix", gou(note(m) + ecart, 0.18 if decalage == 0 else 0.30, monte), mesure, temps + decalage,
                  0.22 * volume, pan, 0.006)


def pouet_pouet(mesure, temps, m=57, volume=1.0, pan=0.3):
    poser("bruitages", pouet(m, 0.10), mesure, temps, 0.17 * volume, pan)
    poser("bruitages", pouet(m, 0.18), mesure, temps + 0.5, 0.18 * volume, pan)


def chanter(debut, partie, avec, t=0, volume=1.0):
    for mesure, temps, m, duree in lire(partie):
        m += t
        if "kazoo" in avec:
            poser("kazoo", kazoo(m - 12, duree * TEMPS), debut + mesure, temps, 0.15 * volume, -0.15)
        if "xylo" in avec:
            poser("xylo", marimba(m), debut + mesure, temps, 0.30 * volume, 0.25)
        if "ressort" in avec:
            poser("ressort", ressort(m - 12, 0.26, 2.0, 16), debut + mesure, temps, 0.26 * volume, 0.0)
            poser("voix", bouing(m - 12, 0.22), debut + mesure, temps, 0.14 * volume, 0.0)
        if "trombone" in avec:
            poser("trombone", wah(m - 12, max(duree, 0.45) * TEMPS), debut + mesure, temps, 0.20 * volume, -0.12)


# --------------------------------------------------------------- accompagnement

def galop(mesure):
    """Tuba sur chaque temps, banjo sur chaque contretemps, caisse claire sur 2 et 4."""
    sec = section(mesure)
    deux = " " in GRILLE[mesure]
    suivante = accord(mesure + 1, 0)[0]
    for temps in range(4):
        basse, quinte, _ = accord(mesure, temps)
        m = basse if temps % 2 == 0 else quinte
        if temps == 3 and mesure % 2 == 1 and not deux:
            m = suivante - 1 if suivante - 1 != basse else suivante + 1  # approche chromatique
        if sec == "virage" and temps == 2 and not deux:
            m = basse + 12
        poser("tuba", tuba(m, 0.17), mesure, temps, 0.36 if temps % 2 == 0 else 0.28)
    for temps in (0.5, 1.5, 2.5, 3.5):
        for i, m in enumerate(accord(mesure, temps)[2]):
            son = corde(m, 0.4, i)[:int(0.11 * SR)]
            poser("ukulele", son * enveloppe(len(son), 0.001, 0.05), mesure, temps + i * 0.012, 0.24, 0.35, 0.002)
    # Batterie.
    pied = range(4) if sec == "dernier" else (0, 2)
    for temps in pied:
        poser("batterie", grosse_caisse(), mesure, temps, 0.32)
    for temps in (1, 3):
        poser("batterie", caisse(), mesure, temps, 0.30, 0.08)
    for i in range(8):
        poser("batterie", balai(), mesure, i / 2, 0.16 if i % 2 else 0.09, -0.3, 0.002)
    if sec != "virage" and mesure % 2:
        poser("batterie", vache(), mesure, 3.5, 0.11, 0.5)
    phrase = (mesure - A1) % 8
    if phrase == 7:  # roulement de toms vers la phrase suivante
        for i, m in enumerate((50, 47, 45, 43)):
            poser("batterie", tom(m), mesure, 2 + i / 2, 0.20, -0.4 + 0.25 * i)
    elif phrase == 3:
        for i in range(4):
            poser("batterie", bloc((700, 850, 1000, 1250)[i]), mesure, 3 + i / 4, 0.13, -0.4 + 0.25 * i)
    if sec in ("galop", "dernier") and ton(mesure):  # le thème monté : la guimbarde rebondit
        for temps in (1, 3):
            poser("guimbarde", boing(accord(mesure, temps)[0] + 12, 0.25), mesure, temps, 0.16, -0.45)


def accompagner():
    for mesure in range(MESURES):
        sec = section(mesure)
        if sec in ("galop", "virage", "dernier"):
            galop(mesure)
        elif sec == "moteur":
            demarrage(mesure)
        elif sec == "turbo":
            turbo(mesure)


def demarrage(mesure):
    """Intro : le moteur ronfle sur une pédale de sol, puis la basse grimpe vers le thème."""
    i = mesure - MOTEUR
    riff = [(0, "G2"), (1, "G2"), (1.5, "Bb2"), (2, "B2"), (3, "D3"), (3.5, "G2")] if i < 2 else \
        [(0, "G2"), (1, "A2"), (2, "B2"), (3, "C3")] if i == 2 else \
        [(0, "D3"), (1, "E3"), (2, "F#3"), (2.5, "G3"), (3, "A3"), (3.5, "C3")]
    for temps, n in riff:
        poser("tuba", tuba(note(n), 0.16), mesure, temps, 0.36)
    for temps in (0.5, 1.5, 2.5, 3.5):
        for j, m in enumerate(accord(mesure, temps)[2]):
            son = corde(m, 0.4, j)[:int(0.09 * SR)]
            poser("ukulele", son * enveloppe(len(son), 0.001, 0.04), mesure, temps + j * 0.012, 0.20, 0.35, 0.002)
    for temps in (0, 2):
        poser("batterie", grosse_caisse(), mesure, temps, 0.32)
    for k in range(8):
        poser("batterie", balai(), mesure, k / 2, 0.15 if k % 2 else 0.08, -0.3, 0.002)
    if i >= 2:
        for temps in (1, 3):
            poser("batterie", caisse(), mesure, temps, 0.28, 0.08)
    if i == 3:  # roulement de caisse claire jusqu'au thème
        for k in range(8):
            poser("batterie", caisse(), mesure, 2 + k / 4, 0.12 + 0.02 * k, 0.08, 0.001)
    if i in (0, 2):
        poser("moteur", moteur(4 * TEMPS * 0.9, 31, 43), mesure, 0, 0.18, -0.2)
        pouet_pouet(mesure, 3)


def turbo(mesure):
    """Pédale de mi qui accélère, souffle qui monte, et l'eau gazeuse fait son œuvre."""
    i = mesure - TURBO
    pas = (1, 1, 0.5, 0.25)[i]
    for k in range(int(4 / pas)):
        temps = k * pas
        if pas == 0.25 and k % 2:
            continue
        poser("tuba", tuba(note("E2") + (12 if k % 2 and pas < 1 else 0), 0.15), mesure, temps, 0.30 + 0.03 * i)
        poser("batterie", caisse(), mesure, temps, 0.10 + 0.05 * i + 0.02 * temps, 0.08, 0.001)
    for temps in (0.5, 1.5, 2.5, 3.5):
        for j, m in enumerate(accord(mesure, temps)[2]):
            son = corde(m, 0.4, j)[:int(0.09 * SR)]
            poser("ukulele", son * enveloppe(len(son), 0.001, 0.04), mesure, temps + j * 0.012, 0.16 + 0.03 * i, 0.35, 0.002)
    for temps in (0, 2) if i < 3 else range(4):
        poser("batterie", grosse_caisse(), mesure, temps, 0.30)


def composer():
    accompagner()

    # Le moteur démarre, la fanfare appelle les pilotes.
    chanter(MOTEUR, FANFARE, ("kazoo", "xylo"))
    gougou(MOTEUR + 3, 3, "D4", "G4", 0.9)

    # A : kazoo et xylophone, le klaxon répond.
    chanter(A1, THEME, ("kazoo", "xylo"))
    gougou(A1 + 3, 2.5, "B4", "D5")
    pouet_pouet(A1 + 7, 1.5, 59)

    # A : les ressorts prennent le thème, les canards font des appels de phares.
    chanter(A2, THEME, ("ressort", "xylo"), volume=0.95)
    for mesure in (1, 3, 5):
        poser("bruitages", canard(), A2 + mesure, 3.5, 0.15, -0.4)
        poser("ressort", saut(67), A2 + mesure, 2.5, 0.18, 0.5)
    gougou(A2 + 3, 2.5, "B4", "D5")
    pouet_pouet(A2 + 7, 1.5, 59)

    # Virage en mi mineur : le trombone se penche, les pneus crissent.
    chanter(VIRAGE, VIRAGE_CHANT, ("trombone",))
    chanter(VIRAGE + 4, {k - 4: v for k, v in VIRAGE_CHANT.items() if k >= 4}, ("xylo",), volume=0.6)
    for mesure, pan in ((1, -0.6), (3, 0.6), (5, -0.6), (7, 0.6)):
        poser("bruitages", crissement(0.5, 89 + mesure % 3), VIRAGE + mesure, 3, 0.07, pan)
    gougou(VIRAGE + 3, 3.5, "B4", "F#5", 0.9)

    # Turbo : on secoue l'eau gazeuse… et pfffrrrout.
    poser("bruitages", montee(4 * 4 * TEMPS), TURBO, 0, 0.16)
    poser("moteur", moteur(4 * 4 * TEMPS, 33, 57), TURBO, 0, 0.14, 0.2)
    poser("bruitages", flute_a_coulisse(note("B4"), note("E6"), 8 * TEMPS), TURBO + 2, 0, 0.10, -0.2)
    gougou(TURBO + 1, 2, "E4", "G#4")
    gougou(TURBO + 2, 2, "G#4", "B4")
    gougou(TURBO + 3, 0, "B4", "E5", 1.1)
    poser("bruitages", prout(40, 0.6), TURBO + 3, 2.5, 0.55, 0.0)

    # A un ton plus haut : tout le monde, des ressorts partout.
    poser("batterie", cymbale(), A3, 0, 0.24)
    chanter(A3, THEME, ("kazoo", "xylo", "ressort"), 2, 0.85)
    for mesure in range(8):
        for temps in (0.5, 2.5):
            poser("ressort", saut(68 + 3 * (mesure % 3)), A3 + mesure, temps, 0.10, 0.6 if temps < 1 else -0.6)
    gougou(A3 + 3, 2.5, "C#5", "E5")
    pouet_pouet(A3 + 7, 1.5, 61)

    # Carambolage : bong, tout s'arrête, un ressort dévale, le moteur tousse puis repart.
    c = CARAMBOLAGE
    poser("bruitages", bidon(41, 1.0), c, 0, 0.45, -0.2)
    poser("bruitages", bidon(48, 0.8), c, 0.25, 0.35, 0.3)
    poser("batterie", cymbale(), c, 0, 0.22)
    for i, temps in enumerate((1, 1.75, 2.35, 2.8, 3.15, 3.45, 3.7, 3.9)):
        poser("ressort", ressort(76 - 2 * i, max(0.14, 0.42 - 0.04 * i), 3.5, 14 + i), c, temps, 0.30, -0.7 + 0.2 * i)
        poser("batterie", bloc(1250 - 70 * i), c, temps, 0.11, -0.7 + 0.2 * i)
    poser("bruitages", canard(57, 0.2), c + 1, 0.5, 0.18, 0.5)
    poser("bruitages", canard(60, 0.2), c + 1, 1, 0.18, 0.5)
    poser("voix", gou(note("D4"), 0.45, 5), c + 1, 2, 0.30, -0.4)  # « gou ? »
    poser("moteur", moteur(0.45, 30, 36, 0.3), c + 2, 0, 0.20, -0.2)
    poser("moteur", moteur(0.55, 30, 38, 0.3), c + 2, 1.5, 0.22, -0.2)
    poser("bruitages", prout(36, 0.3), c + 2, 3, 0.35, 0.3)
    poser("moteur", moteur(4 * TEMPS, 30, 52), c + 3, 0, 0.22, 0.0)
    for k, n in enumerate(("D3", "E3", "F#3", "A3")):
        poser("tuba", tuba(note(n), 0.16), c + 3, 2 + k / 2, 0.38)
    for k in range(8):
        poser("batterie", caisse(), c + 3, 2 + k / 4, 0.12 + 0.025 * k, 0.08, 0.001)
    pouet_pouet(c + 3, 0.5, 57, 1.1)

    # Dernier tour : la cloche sonne, xylophone et kazoo filent à toute allure.
    poser("bruitages", cloche_de_bord(84), DERNIER, 0, 0.12, 0.4)
    poser("bruitages", cloche_de_bord(84), DERNIER, 0.5, 0.12, 0.4)
    poser("batterie", cymbale(), DERNIER, 0, 0.20)
    chanter(DERNIER, DERNIER_TOUR, ("kazoo", "xylo"), volume=0.9)
    chanter(DERNIER + 4, {k - 4: v for k, v in DERNIER_TOUR.items() if k >= 4}, ("ressort",), volume=0.55)
    for mesure in (1, 3, 5):
        poser("bruitages", canard(62, 0.15), DERNIER + mesure, 3.5, 0.13, 0.5)
    gougou(DERNIER + 3, 3, "D5", "G5")

    # Le thème une dernière fois, tout le monde, puis on repart pour un tour.
    poser("batterie", cymbale(), FINAL, 0, 0.20)
    chanter(FINAL, DERNIER_THEME, ("kazoo", "xylo", "ressort"), volume=0.85)
    gougou(FINAL + 1, 3.5, "B4", "D5")
    poser("bruitages", flute_a_coulisse(note("G5"), note("D5"), 2 * TEMPS), FINAL + 3, 2, 0.08, -0.3)
    pouet_pouet(FINAL + 3, 3, 59)


if __name__ == "__main__":
    composer()
    g.exporter(SORTIE)
