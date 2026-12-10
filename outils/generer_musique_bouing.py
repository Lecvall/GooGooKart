#!/usr/bin/env python3
"""Musique de l’accueil : polka cartoon pleine de ressorts, avec les instruments de generer_musique.py.

    uv run --with numpy --with scipy --with soundfile outils/generer_musique_bouing.py

40 mesures à 152 bpm (63 s), en boucle : A A B A (un ton plus haut) puis solo de ressorts.
"""
from pathlib import Path

import numpy as np

import generer_musique as g
from generer_musique import (SR, axe, bloc, boing, bulle, caisse_grave, claquement, corde, enveloppe,
                             filtre, flute_a_coulisse, formants, gou, hz, lire, marimba, note, phase,
                             poser, pouet, tuba)

g.BPM = 152
g.TEMPS = TEMPS = 60 / g.BPM
g.MESURES = MESURES = 40
g.N = round(MESURES * 4 * TEMPS * SR)
g.SWING = 0.54
g.REVERB = dict(ressort=0.16, voix=0.18, kazoo=0.12, xylo=0.14, tuba=0.04, guimbarde=0.08,
                ukulele=0.08, batterie=0.06, bruitages=0.14)
g.NIVEAU = dict(ressort=1.0, voix=0.85, kazoo=0.8, xylo=0.7, tuba=1.15, guimbarde=1.0,
                ukulele=1.0, batterie=1.0, bruitages=1.0)
SORTIE = Path(__file__).resolve().parents[1] / "goo-goo-kart/ui/musique/accueil.ogg"
alea = np.random.default_rng(11)


# -------------------------------------------------------------- les ressorts

def ressort(m, duree=0.55, ampleur=3.5, vitesse=13.0):
    """« Boïoïoïng » : la hauteur bondit vers la note puis oscille autour d'elle."""
    t = axe(duree)
    calme = np.exp(-t / (duree * 0.45))
    onde = np.sin(phase(vitesse * (1 + 0.5 * (1 - calme))))
    f = hz(m - 9 * np.exp(-t / 0.03) + ampleur * calme * onde)
    centre = 1000 + 750 * onde * (0.4 + 0.6 * calme)
    son = formants(f, [(centre, 170, 1.0), (380, 170, 0.8), (2600, 400, 0.12)], 26)
    son *= 1 + 0.35 * onde
    return son * np.exp(-t / (duree * 0.42)) * enveloppe(len(t), 0.003, 0.08)


def saut(m, duree=0.16):
    """« Boip » : un petit rebond."""
    t = axe(duree)
    f = hz(m - 7 + 14 * (t / duree) ** 0.7)
    p = phase(f)
    return (np.sin(p) + 0.4 * np.sin(2 * p) + 0.2 * np.sin(3 * p)) * np.exp(-t / 0.06) * enveloppe(len(t), 0.004, 0.04)


def bouing(m, duree=0.5):
    """Une voix qui dit « bou-ing »."""
    t = axe(duree)
    u = t / duree
    i = 1 / (1 + np.exp(-(u - 0.30) / 0.05))   # passage de « ou » à « i »
    ng = 1 / (1 + np.exp(-(u - 0.62) / 0.05))  # puis fermeture nasale
    b = np.exp(-t / 0.02)
    f = hz(m - 4 * (1 - i) - 2 * b + 0.8 * ng * np.sin(2 * np.pi * 9 * t))
    son = formants(f, [(340 - 120 * b - 60 * i, 80, 1.0),
                       (780 - 250 * b + 1500 * i * (1 - 0.35 * ng), 150, 0.8 - 0.55 * ng),
                       (2500 + 500 * i, 260, 0.3 - 0.2 * ng)], 24)
    return son * (1 - 0.45 * ng) * enveloppe(len(t), 0.010, 0.14)


# ------------------------------------------------------------ autres pitreries

def kazoo(m, duree):
    t = axe(duree)
    f = hz(m - 1.5 * np.exp(-t / 0.03) + 0.3 * np.sin(2 * np.pi * 6.5 * t))
    son = formants(f, [(750, 300, 1.0), (1500, 350, 0.8), (3000, 700, 0.35)], 22)
    return np.tanh(2.2 * son) * (1 + 0.25 * np.sin(phase(f / 2))) * enveloppe(len(t), 0.015, 0.04)


def canard(m=57, duree=0.17):
    t = axe(duree)
    u = t / duree
    f = hz(m + 3 * np.sin(np.pi * u) - 3 * u)
    son = formants(f, [(650 + 500 * np.sin(np.pi * u), 120, 1.0), (1750, 200, 0.9), (2900, 350, 0.4)], 28)
    return np.tanh(2.5 * son) * (1 + 0.5 * np.sin(phase(f / 2))) * enveloppe(len(t), 0.012, 0.06)


def prout(m=38, duree=0.4):
    """Hommage à l'eau gazeuse."""
    t = axe(duree)
    tremble = np.interp(t, np.arange(0, duree + 0.02, 0.018), alea.normal(0, 1.1, int(duree / 0.018) + 3)[:len(np.arange(0, duree + 0.02, 0.018))])
    f = hz(m + 4 * np.exp(-t / 0.06) + 3 * (t / duree) ** 3 + tremble)
    p = phase(f)
    impulsions = np.exp(-6 * (1 - np.cos(p)) / 2) - 0.2
    son = filtre(impulsions, [130, 1400], "bandpass", 1) + 0.25 * filtre(alea.normal(0, 1, len(t)), [300, 1500], "bandpass", 1) * impulsions
    return son * enveloppe(len(t), 0.01, 0.06)


def cloche():
    t = axe(1.0)
    return sum(a * np.sin(2 * np.pi * h * t) for h, a in ((2093, 1), (4186 * 1.01, 0.4), (6100, 0.2))) * np.exp(-t / 0.25)


def vache():
    t = axe(0.14)
    son = np.sign(np.sin(2 * np.pi * 560 * t)) + np.sign(np.sin(2 * np.pi * 845 * t))
    return filtre(son, [700, 2600], "bandpass", 1) * np.exp(-t / 0.035)


def balai():
    t = axe(0.1)
    return filtre(alea.normal(0, 1, len(t)), [1800, 8000], "bandpass", 1) * np.exp(-t / 0.025)


def cymbale():
    t = axe(1.2)
    return filtre(alea.normal(0, 1, len(t)), 4500, "highpass") * np.exp(-t / 0.30)


# --------------------------------------------------------------- partition

# Basse, contre-basse, ukulélé.
ACCORDS = {
    "C":  ("C3", "G2", "G4 C4 E4 C5"),  "G7": ("G2", "D3", "G4 D4 F4 B4"),
    "F":  ("F2", "C3", "A4 C4 F4 A4"),  "D7": ("D3", "A2", "A4 D4 F#4 C5"),
    "Am": ("A2", "E3", "A4 C4 E4 A4"),  "E7": ("E2", "B2", "G#4 D4 E4 B4"),
    "Dm": ("D3", "A2", "A4 D4 F4 A4"),  "B7": ("B2", "F#2", "A4 D#4 F#4 B4"),
    "G":  ("G2", "D3", "G4 D4 G4 B4"),  "Gm": ("G2", "D3", "G4 D4 G4 Bb4"),
    "D":  ("D3", "A2", "A4 D4 F#4 A4"), "A7": ("A2", "E3", "G4 C#4 E4 A4"),
}
A = ["C", "C", "G7", "C", "F", "C", "D7 G7", "C G7"]
B = ["Am", "Am", "E7", "E7", "Am", "Dm", "B7", "A7"]
SOLO = ["D", "D7", "G", "Gm", "D", "D", "G7", "G7"]
GRILLE = A + A + B + A + SOLO
DEBUT_B, DEBUT_A3, SOLO_1 = 16, 24, 32
SILENCES = {23, 36, 37, 38, 39}  # l'accompagnement se tait

THEME = {
    0: "0 E5 .45; .5 F5 .45; 1 G5 .45; 1.5 G5 .45",
    1: "0 A5 .45; .5 G5 .45; 1 E5 .45; 1.5 C5 .45",
    2: "0 D5 .45; .5 E5 .45; 1 F5 .45; 1.5 D5 .45; 2 B4 .45; 2.5 D5 .45; 3 G5 .7",
    3: "0 E5 .45; .5 G5 .45; 1 C6 .8",
    4: "0 A5 .45; .5 B5 .45; 1 C6 .45; 1.5 A5 .45",
    5: "0 G5 .45; .5 A5 .45; 1 G5 .45; 1.5 E5 .45",
    6: "0 F#5 .45; .5 A5 .45; 1 D5 .45; 1.5 F#5 .45; 2 G5 .45; 2.5 F5 .45; 3 D5 .45; 3.5 B4 .45",
    7: "0 C5 .45; .5 G4 .45; 1 C5 .7",
}
# Les « bouing bouing » qui répondent au thème.
REPONSES = {
    0: "2 C4 1; 3 G4 1", 1: "2 C4 1; 3 E4 1", 2: "3.5 G4 .5", 3: "2 E4 1; 3 C5 1",
    4: "2 F4 1; 3 A4 1", 5: "2 E4 1; 3 C4 1", 7: "3 C4 1",
}
TAPINOIS = {
    0: "0 A4 .5; 1 C5 .5; 2 B4 .5; 3 D5 .5",
    1: "0 C5 .5; 1 E5 .5; 2 D#5 .5; 2.5 E5 .5",
    2: "0 E5 .5; 1 G#5 .5; 2 F5 .5; 3 D5 .5",
    3: "0 B4 .5; 1 D5 .5; 2 G#4 .5",
    4: "0 A4 .5; 1 C5 .5; 2 B4 .5; 3 D5 .5",
    5: "0 F5 .5; 1 A5 .5; 2 D5 .5; 2.5 E5 .5; 3 F5 .5",
    6: "0 D#5 .5; 1 F#5 .5; 2 A5 .5; 3 B5 .5",
    7: "0 A5 .5; .5 A4 .5",
}


def ton(mesure):
    """Le dernier A monte d'un ton."""
    return 2 if DEBUT_A3 <= mesure < SOLO_1 else 0


def accord(mesure, temps):
    mesure %= MESURES
    noms = GRILLE[mesure].split()
    basse, quinte, cordes = ACCORDS[noms[min(int(temps // 2), len(noms) - 1)]]
    return note(basse) + ton(mesure), note(quinte) + ton(mesure), [note(n) + ton(mesure) for n in cordes.split()]


def double_bouing(mesure, temps, m, volume=1.0, pan=0.0, duree=0.5):
    """Le ressort et la voix ensemble."""
    poser("ressort", ressort(m, duree + 0.1), mesure, temps, 0.30 * volume, pan)
    poser("voix", bouing(m, duree), mesure, temps, 0.28 * volume, -pan)


def theme(debut, avec, reponses=True):
    t = ton(debut)
    for mesure, temps, m, duree in lire(THEME):
        for instrument in avec:
            if instrument == "kazoo":
                poser("kazoo", kazoo(m + t - 12, duree * TEMPS), debut + mesure, temps, 0.16, -0.1)
            elif instrument == "xylo":
                poser("xylo", marimba(m + t + 12), debut + mesure, temps, 0.22, 0.25)
            elif instrument == "ressort":
                poser("ressort", ressort(m + t - 12, 0.30, 2.0, 16), debut + mesure, temps, 0.34, 0.0)
                poser("voix", bouing(m + t - 12, 0.26), debut + mesure, temps, 0.20, 0.0)
    if reponses:
        for i, (mesure, temps, m, _) in enumerate(lire(REPONSES)):
            double_bouing(debut + mesure, temps, m + t, 1.0, (-0.5, 0.5)[i % 2])
    poser("bruitages", pouet(57 + t, 0.10), debut + 7, 2, 0.16, 0.3)
    poser("bruitages", pouet(57 + t, 0.16), debut + 7, 2.5, 0.17, 0.3)


def accompagner():
    for mesure in range(MESURES):
        if mesure in SILENCES:
            continue
        tapinois = DEBUT_B <= mesure < DEBUT_A3
        deux = " " in GRILLE[mesure]
        for temps in (0, 2):
            basse, quinte, _ = accord(mesure, temps)
            m = basse if temps == 0 or deux else quinte
            poser("tuba", tuba(m, 0.16 if tapinois else 0.22), mesure, temps, 0.34)
            poser("batterie", caisse_grave(), mesure, temps, 0.40)
        for temps in (1, 3):
            basse, _, cordes = accord(mesure, temps)
            for i, m in enumerate(cordes):
                son = corde(m, 0.5, i)[:int(0.16 * SR)]
                poser("ukulele", son * enveloppe(len(son), 0.001, 0.08), mesure, temps + i * 0.025, 0.28, 0.35, 0.002)
            # La guimbarde rebondit sur chaque contretemps.
            poser("guimbarde", boing(basse if basse > 40 else basse + 12, 0.30), mesure, temps, 0.22, -0.4)
            poser("batterie", claquement() if tapinois else balai(), mesure, temps, 0.35 if tapinois else 0.30, 0.1)
        if not tapinois:
            for temps in (0.5, 1.5, 2.5, 3.5):
                poser("batterie", balai(), mesure, temps, 0.12, -0.3)
            poser("batterie", vache(), mesure, 3.5 if mesure % 2 else 1.5, 0.13, 0.5)
        if mesure % 4 == 3:
            for i in range(4):
                poser("batterie", bloc((700, 850, 1000, 1250)[i]), mesure, 3 + i / 4, 0.14, -0.4 + 0.25 * i)


def composer():
    accompagner()

    # A : kazoo et xylophone, réponse « bouing bouing ». A : les ressorts chantent le thème.
    theme(0, ("kazoo", "xylo"))
    theme(8, ("ressort", "xylo"), reponses=False)
    for mesure in (0, 1, 3, 4, 5):  # l'orchestre répond cette fois aux ressorts
        poser("bruitages", canard(), 8 + mesure, 2, 0.15, -0.4)
        poser("bruitages", canard(60), 8 + mesure, 2.5, 0.15, 0.4)
        poser("ressort", saut(64), 8 + mesure, 3, 0.20, 0.5)
        poser("ressort", saut(69), 8 + mesure, 3.5, 0.20, -0.5)
    double_bouing(15, 3, note("C4"))

    # B : sur la pointe des pieds, chaque pas fait un petit « boip ».
    for i, (mesure, temps, m, _) in enumerate(lire(TAPINOIS)):
        poser("xylo", marimba(m), DEBUT_B + mesure, temps, 0.28, 0.15)
        poser("xylo", marimba(m - 12), DEBUT_B + mesure, temps, 0.20, -0.15)
        if mesure < 7 and temps == int(temps):
            poser("ressort", saut(m), DEBUT_B + mesure, temps + 0.5, 0.17, (-0.6, 0.6)[i % 2])
    double_bouing(DEBUT_B + 1, 3, note("A3"), 1.1)
    poser("bruitages", canard(), DEBUT_B + 3, 3, 0.18, 0.4)
    poser("bruitages", canard(62), DEBUT_B + 3, 3.5, 0.18, 0.4)
    for temps, m in ((2.5, "D4"), (3, "F4"), (3.5, "A4")):
        poser("ressort", ressort(note(m), 0.35), DEBUT_B + 5, temps, 0.22, 0.3)
    poser("bruitages", prout(), DEBUT_B + 7, 1, 0.45, 0.0)
    poser("bruitages", flute_a_coulisse(note("A4"), note("A5") + 2, 0.75), DEBUT_B + 7, 2, 0.14, -0.2)

    # A un ton plus haut : tout le monde, des ressorts partout.
    theme(DEBUT_A3, ("kazoo", "xylo", "ressort"))
    for mesure in range(8):
        for temps in (0.5, 2.5):
            poser("ressort", saut(66 + 3 * (mesure % 3)), DEBUT_A3 + mesure, temps, 0.12, 0.6 if temps < 1 else -0.6)

    # Solo : deux ressorts discutent, le grave bougonne, l'aigu s'excite.
    for mesure, grave, aigu in ((0, "D3", "A4"), (1, "D3", "C5"), (2, "G3", "B4"), (3, "G3", "Bb4")):
        double_bouing(SOLO_1 + mesure, 0, note(grave), 1.2, -0.4, 0.65)
        for temps in (2, 2.5, 3):
            double_bouing(SOLO_1 + mesure, temps, note(aigu) + (3 if temps == 3 else 0), 0.75, 0.5, 0.28)
        poser("bruitages", bulle(420, 1300), SOLO_1 + mesure, 3.5, 0.16, 0.2)
    # Un ressort tombe dans l'escalier, de plus en plus vite.
    for i, temps in enumerate((0, 1, 1.75, 2.35, 2.8, 3.15, 3.45, 3.7, 3.9)):
        poser("ressort", ressort(74 - 2 * i, max(0.14, 0.45 - 0.04 * i), 3.5, 14 + i), SOLO_1 + 4, temps, 0.34, -0.7 + 0.17 * i)
        poser("batterie", bloc(1200 - 70 * i), SOLO_1 + 4, temps, 0.12, -0.7 + 0.17 * i)
    poser("bruitages", prout(36, 0.55), SOLO_1 + 5, 0.5, 0.5, 0.0)
    poser("bruitages", canard(62, 0.2), SOLO_1 + 5, 2.5, 0.2, 0.5)
    poser("voix", gou(note("E4"), 0.35, 4), SOLO_1 + 5, 3.2, 0.26, -0.5)
    # Course chromatique, puis LE bouing.
    for i in range(24):
        poser("xylo", marimba(note("G4") + i), SOLO_1 + 6, i / 6, 0.10 + 0.006 * i, -0.6 + 0.05 * i, 0.001)
        poser("batterie", balai(), SOLO_1 + 6, i / 6, 0.06 + 0.010 * i, 0, 0.001)
    poser("bruitages", flute_a_coulisse(note("G4"), note("G6"), 4 * TEMPS), SOLO_1 + 6, 0, 0.12, 0.1)
    for ecart, pan in ((0, -0.5), (12.1, 0.5), (7, 0)):
        poser("ressort", ressort(note("G2") + ecart, 1.15, 6, 8), SOLO_1 + 7, 0, 0.42, pan)
    poser("voix", bouing(note("G3"), 1.0), SOLO_1 + 7, 0, 0.35)
    poser("batterie", cymbale(), SOLO_1 + 7, 0, 0.22)
    poser("batterie", caisse_grave(), SOLO_1 + 7, 0, 0.6)
    poser("bruitages", pouet(57, 0.12), SOLO_1 + 7, 3, 0.2, 0.2)
    poser("batterie", cloche(), SOLO_1 + 7, 3.5, 0.06, 0.3)


if __name__ == "__main__":
    composer()
    g.exporter(SORTIE)
