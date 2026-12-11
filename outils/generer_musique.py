#!/usr/bin/env python3
"""Compose et synthétise la musique chill des parties (aucun échantillon externe).

    uv run --with numpy --with scipy --with soundfile outils/generer_musique.py

Tout est rendu dans un tampon circulaire : les résonances de la fin débordent sur le
début et la boucle ne s'entend pas. Le morceau dure 40 mesures à 100 bpm (96 s), en fa :
A A B A puis un pont planant C.
Option --pistes DOSSIER : écrit aussi chaque instrument en WAV.
"""
import sys
from functools import lru_cache
from pathlib import Path

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

SR = 44100
BPM = 100
TEMPS = 60 / BPM
MESURES = 40
N = round(MESURES * 4 * TEMPS * SR)
SWING = 0.61  # place de la deuxième croche dans le temps
SORTIE = Path(__file__).resolve().parents[1] / "goo-goo-kart/ui/musique/partie.ogg"

alea = np.random.default_rng(7)
pistes: dict[str, np.ndarray] = {}


# ------------------------------------------------------------------ outils

def hz(midi):
    return 440.0 * 2 ** ((np.asarray(midi, float) - 69) / 12)


def note(nom):
    """« F#4 » ou « Bb3 » vers numéro MIDI."""
    base = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}[nom[0]]
    return base + nom.count("#") - nom[1:].count("b") + 12 * (int(nom[-1]) + 1)


def instant(mesure, temps):
    """Position en échantillons, avec le balancement des croches."""
    t = mesure * 4 + temps
    e, f = divmod(t, 1)
    f = f * 2 * SWING if f < 0.5 else SWING + (f - 0.5) * 2 * (1 - SWING)
    return (e + f) * TEMPS * SR


def poser(piste, son, mesure, temps, volume=1.0, pan=0.0, flou=0.004):
    """Ajoute un son mono, en boucle, avec un léger décalage humain. pan : -1 à 1."""
    tampon = pistes.setdefault(piste, np.zeros((N, 2)))
    debut = int(instant(mesure, temps) + alea.normal(0, flou) * SR)
    volume *= 1 + alea.uniform(-0.08, 0.08)
    angle = (pan + 1) * np.pi / 4
    idx = (debut + np.arange(len(son))) % N
    tampon[idx, 0] += son * volume * np.cos(angle) * 1.414
    tampon[idx, 1] += son * volume * np.sin(angle) * 1.414


def axe(duree):
    return np.arange(int(duree * SR)) / SR


def enveloppe(n, attaque, relache):
    """Plateau à 1, bords en cosinus."""
    env = np.ones(n)
    a, r = min(int(attaque * SR), n // 2), min(int(relache * SR), n // 2)
    env[:a] = 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, a))
    env[n - r:] = 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, r))
    return env


def phase(f):
    return 2 * np.pi * np.cumsum(f) / SR


def filtre(x, f, genre, ordre=2):
    return sosfilt(butter(ordre, f, genre, fs=SR, output="sos"), x)


# -------------------------------------------------------------- instruments

def siffle(m, duree, glisse_de=None):
    """Sifflotement : sinus, souffle et vibrato qui s'installe."""
    t = axe(duree)
    depart = -1.2 if glisse_de is None else np.clip(glisse_de - m, -5, 5)
    hauteur = m + depart * np.exp(-t / 0.028)
    vibrato = 0.22 * np.clip((t - 0.18) / 0.25, 0, 1) * np.sin(2 * np.pi * 5.4 * t)
    f = hz(hauteur + vibrato)
    p = phase(f)
    son = np.sin(p) + 0.10 * np.sin(2 * p) + 0.03 * np.sin(3 * p)
    souffle = filtre(alea.normal(0, 1, len(t)), [hz(m) * 0.9, hz(m) * 1.12], "bandpass", 1)
    son = son + 0.10 * souffle / (np.std(souffle) + 1e-9)
    son *= 1 + 0.12 * np.sin(2 * np.pi * 5.4 * t + 1) * np.clip((t - 0.18) / 0.25, 0, 1)
    return son * enveloppe(len(t), 0.035, 0.07)


@lru_cache(None)
def marimba(m):
    t = axe(0.9)
    f = hz(m)
    grave = (72 - m) / 60
    son = np.sin(2 * np.pi * f * t) * np.exp(-t / (0.26 + 0.25 * grave))
    son += 0.28 * np.sin(2 * np.pi * 3.95 * f * t) * np.exp(-t / 0.055)
    son += 0.10 * np.sin(2 * np.pi * 9.6 * f * t) * np.exp(-t / 0.018)
    son += 0.05 * filtre(np.random.default_rng(m).normal(0, 1, len(t)), 2500, "lowpass") * np.exp(-t / 0.006)
    return son * enveloppe(len(t), 0.0015, 0.2)


@lru_cache(None)
def corde(m, duree=1.1, variante=0):
    """Corde pincée de ukulélé (Karplus-Strong)."""
    f = hz(m)
    n = int(duree * SR)
    retard = SR / f - 1
    k = int(retard)
    frac = retard - k
    boucle = np.convolve([0.25, 0.5, 0.25], [1 - frac, frac]) * 0.5 ** (1 / (f * 0.32))
    a = np.zeros(k + 4)
    a[0] = 1
    a[k:k + 4] -= boucle
    g = np.random.default_rng(m * 7 + variante)
    excitation = np.zeros(n)
    long = int(SR / f)
    bruit = filtre(g.uniform(-1, 1, long + 40), 4200, "lowpass", 1)[40:]
    peigne = int(long * 0.22)
    excitation[:long] = bruit
    excitation[peigne:peigne + long] -= bruit * 0.8
    son = lfilter([1], a, excitation)
    son += 0.9 * filtre(son, [380, 520], "bandpass", 1)  # petite caisse
    son = filtre(son, 160, "highpass")
    return son / np.max(np.abs(son)) * enveloppe(n, 0.001, 0.25)


def tuba(m, duree):
    t = axe(duree + 0.06)
    f = hz(m - 1.6 * np.exp(-t / 0.022))  # petit « bwom » à l'attaque
    p = phase(f)
    brillance = 2.0 + 4.5 * np.exp(-t / 0.10)
    son = np.zeros(len(t))
    for h in range(1, 14):
        son += np.sin(h * p) / h ** 0.55 * np.exp(-((h - 1) / brillance) ** 1.3)
    env = enveloppe(len(t), 0.022, 0.07) * (0.6 + 0.4 * np.exp(-t / 0.18))
    return np.tanh(son * 0.6) * env


def formants(f, resonances, harmoniques=40):
    """Source harmonique modelée par des résonances (fréquence, largeur, gain) mobiles."""
    p = phase(f)
    son = np.zeros(len(f))
    for h in range(1, harmoniques + 1):
        fh = h * f
        gain = sum(g / (1 + ((fh - fr) / lg) ** 2) for fr, lg, g in resonances)
        gain = gain * np.clip((9000 - fh) / 2000, 0, 1)
        son += np.sin(h * p + h * h * 0.4) * gain / h ** 0.55
    return son


def wah(m, duree, chute=0.0):
    """Trombone bouché « wah ». chute : demi-tons perdus en fin de note (« wah-waaah »)."""
    t = axe(duree)
    u = t / duree
    ouvert = np.sin(np.pi * np.clip(u * 1.1, 0, 1)) ** 0.8
    vib = 0.25 * np.clip((t - 0.2) / 0.2, 0, 1) * np.sin(2 * np.pi * 5.8 * t)
    f = hz(m - 0.8 * np.exp(-t / 0.03) - chute * np.clip(u * 1.6 - 0.6, 0, 1) ** 1.5 + vib)
    son = formants(f, [(320 + 480 * ouvert, 110, 1.0), (750 + 750 * ouvert, 170, 0.75),
                       (2300, 350, 0.12)], 24)
    return son * enveloppe(len(t), 0.03, 0.08) * (0.5 + 0.5 * ouvert)


def gou(m, duree, monte=0.0):
    """Petite voix qui dit « gou »."""
    t = axe(duree)
    vib = 0.18 * np.clip((t - 0.15) / 0.2, 0, 1) * np.sin(2 * np.pi * 6 * t)
    f = hz(m - 1.5 * np.exp(-t / 0.035) + monte * np.clip(t / duree * 1.5 - 0.5, 0, 1) + vib)
    g = np.exp(-t / 0.035)  # le g : deuxième et troisième formants pincés puis relâchés
    son = formants(f, [(370 - 110 * g, 75, 1.0), (900 + 1000 * g, 130, 0.55),
                       (2500 - 350 * g, 220, 0.14)], 22)
    son *= enveloppe(len(t), 0.018, 0.09)
    plop = filtre(alea.normal(0, 1, len(t)), [1300, 2300], "bandpass", 1) * np.exp(-t / 0.010)
    return son + 0.5 * plop


@lru_cache(None)
def rhodes(m, duree):
    t = axe(duree + 0.5)
    f = hz(m)
    cloche = 0.5 * np.sin(2 * np.pi * 14 * f * t) * np.exp(-t / 0.07) if m < 84 else 0
    indice = 0.9 * np.exp(-t / 0.5) + 0.15
    son = np.sin(2 * np.pi * f * t + indice * np.sin(2 * np.pi * f * t + 0.3 * cloche))
    son += 0.05 * cloche + 0.35 * np.sin(2 * np.pi * f * 1.0025 * t)
    env = np.exp(-t / 1.8) * enveloppe(len(t), 0.006, 0.45)
    return son * env


def bulle(grave=420, aigu=1150, duree=0.09):
    t = axe(duree)
    return np.sin(phase(grave * (aigu / grave) ** ((t / duree) ** 1.6))) * np.exp(-t / 0.05) * enveloppe(len(t), 0.004, 0.02)


def flute_a_coulisse(de, a, duree):
    t = axe(duree)
    u = t / duree
    f = hz(de + (a - de) * (u ** 1.3) + 0.25 * np.sin(2 * np.pi * 7 * t))
    p = phase(f)
    son = np.sin(p) + 0.18 * np.sin(3 * p)
    souffle = filtre(alea.normal(0, 1, len(t)), [900, 3500], "bandpass", 1)
    return (son + 0.05 * souffle) * enveloppe(len(t), 0.04, 0.06)


def pouet(m, duree):
    """Poire de klaxon."""
    t = axe(duree)
    f = hz(m + 0.8 * np.sin(np.pi * np.clip(t / duree, 0, 1)) - 1.2 * np.exp(-t / 0.02))
    son = formants(f, [(750, 220, 1.0), (1500, 260, 0.8), (2900, 500, 0.25)], 26)
    return son * enveloppe(len(t), 0.012, 0.05)


def boing(m, duree=0.7):
    """Guimbarde."""
    t = axe(duree)
    centre = 700 + 1500 * np.abs(np.sin(2 * np.pi * (2.2 * t + 1.6 * t * t)))
    son = formants(np.full(len(t), hz(m)), [(centre, 110, 1.0), (300, 120, 0.5)], 40)
    return son * np.exp(-t / 0.28) * enveloppe(len(t), 0.003, 0.15)


def caisse_grave():
    t = axe(0.22)
    return np.sin(phase(52 + 75 * np.exp(-t / 0.02))) * np.exp(-t / 0.09) * enveloppe(len(t), 0.002, 0.05)


def claquement():
    """Claquement de doigts."""
    t = axe(0.16)
    bruit = alea.normal(0, 1, len(t))
    son = filtre(bruit, [1500, 2900], "bandpass") * np.exp(-t / 0.018)
    son += 0.6 * np.sin(2 * np.pi * 1750 * t) * np.exp(-t / 0.012)
    k = int(0.011 * SR)
    son[k:] += 0.55 * son[:-k]
    return son


def oeuf(long=False):
    """Maracas."""
    t = axe(0.12)
    env = np.minimum(t / (0.018 if long else 0.008), 1) * np.exp(-t / (0.030 if long else 0.016))
    return filtre(alea.normal(0, 1, len(t)), [5200, 11000], "bandpass") * env


def bloc(f):
    t = axe(0.12)
    return (np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * f * 1.51 * t)) * np.exp(-t / 0.022)


# --------------------------------------------------------------- partition

# Basse (fondamentale, quinte) et position de ukulélé (sol do mi la, aigu).
ACCORDS = {
    "F":    ("F2", "C3", "G4 C4 F4 A4", "A3 C4 E4 G4"),
    "D7":   ("D3", "A2", "A4 D4 F#4 C5", "F#3 A3 C4 E4"),
    "Gm":   ("G2", "D3", "G4 D4 G4 Bb4", "Bb3 D4 F4 A4"),
    "C7":   ("C3", "G2", "G4 C4 E4 Bb4", "Bb3 D4 E4 A4"),
    "Am":   ("A2", "E3", "G4 C4 E4 A4", "G3 C4 E4 B4"),
    "Bb":   ("Bb2", "F3", "Bb4 D4 F4 A4", "A3 C4 D4 F4"),
    "Bbm":  ("Bb2", "F3", "Bb4 Db4 F4 G4", "G3 Bb3 Db4 F4"),
    "Abo":  ("Ab2", "D3", "Ab4 D4 F4 B4", "Ab3 B3 D4 F4"),
    "G7":   ("G2", "D3", "G4 D4 F4 B4", "F3 A3 B3 E4"),
    "Csus": ("C3", "G2", "G4 D4 F4 Bb4", "Bb3 D4 F4 G4"),
    "Eb":   ("Eb3", "Bb2", "G4 D4 G4 Bb4", "G3 Bb3 D4 F4"),
    "Db":   ("Db3", "Ab2", "Ab4 C4 F4 Ab4", "F3 Ab3 C4 Eb4"),
}

# Un accord par mesure, ou deux (une blanche chacun).
A1 = ["F", "D7", "Gm", "C7", "Am", "D7", "Gm C7", "F C7"]
A2 = ["F", "D7", "Gm", "C7", "Am", "D7", "Gm C7", "F"]
B = ["Bb", "Bbm", "Am", "Abo", "Gm", "G7", "Csus", "C7"]
C = ["F", "Eb", "F", "Eb", "Db", "Eb", "F", "Csus C7"]
GRILLE = A1 + A2 + B + A2 + C
DEBUT_B, DEBUT_A3, DEBUT_C = 16, 24, 32
PAUSE = 23  # mesure où l'orchestre s'arrête pour laisser le klaxon répondre

# Mélodies : mesure -> « temps note durée ».
THEME = {
    0: "0 C5 .4; .5 C5 .4; 1 A5 1.2; 2.5 G5 .5; 3 F5 .5; 3.5 D5 .5",
    1: "0 F#5 .9; 1.5 D5 .5; 2 C5 .5; 2.5 D5 .8",
    2: "0 Bb4 .4; .5 Bb4 .4; 1 G5 1.2; 2.5 F5 .5; 3 D5 .5; 3.5 Bb4 .5",
    3: "0 E5 .7; 1 D5 .5; 1.5 C5 1.1",
    4: "0 C5 .4; .5 C5 .4; 1 A5 .5; 1.5 C6 .9; 2.5 A5 .5; 3 G5 .5; 3.5 E5 .5",
    5: "0 F#5 .5; .5 G5 .5; 1 A5 .5; 1.5 Eb5 .9; 2.5 D5 .5; 3 C5 .9",
    6: "0 Bb4 .5; .5 D5 .5; 1 F5 .5; 1.5 G5 .5; 2 E5 .5; 2.5 C5 .5; 3 Bb4 .5; 3.5 G4 .5",
    7: "0 A4 .5; .5 C5 .5; 1 F5 1.2",
}
PONT = {
    0: "0 D5 1.4; 1.5 F5 .5; 2 A5 1.9",
    1: "0 G5 1.4; 1.5 F5 .5; 2 Db5 1.9",
    2: "0 C5 1.4; 1.5 E5 .5; 2 G5 1.4; 3.5 F#5 .5",
    3: "0 F5 1.4; 1.5 D5 .5; 2 B4 1.8",
    4: "0 Bb4 .5; .5 D5 .5; 1 F5 .9; 2 A5 .5; 2.5 G5 1.3",
    5: "0 B4 .5; .5 D5 .5; 1 F5 .9; 2 A5 .5; 2.5 G5 1.3",
    6: "0 C5 .5; .5 D5 .5; 1 F5 .5; 1.5 G5 .5; 2 Bb5 .9; 3 A5 .5; 3.5 G5 .5",
    7: "0 C6 .5",
}
PLANANT = {
    0: "1 A5 .5; 1.5 G5 .5; 2 C5 1.8",
    1: "1 G5 .5; 1.5 F5 .5; 2 Bb4 1.8",
    2: "1 A5 .5; 1.5 C6 .5; 2 G5 1.8",
    3: "1 G5 .5; 1.5 Bb5 .5; 2 F5 1.8",
    4: "0 Eb5 1.4; 1.5 F5 .5; 2 Ab5 1.8",
    5: "0 F5 1.4; 1.5 G5 .5; 2 Bb5 1.8",
    6: "0 A5 2.6",
    7: "2.5 G4 .5; 3 A4 .5; 3.5 Bb4 .4",
}


def lire(partie):
    for mesure, ligne in partie.items():
        for evenement in ligne.split(";"):
            temps, nom, duree = evenement.split()
            yield mesure, float(temps), note(nom), float(duree)


def accord(mesure, temps):
    noms = GRILLE[mesure % MESURES].split()
    return ACCORDS[noms[min(int(temps // 2), len(noms) - 1)]]


def melodie_sifflee(partie, debut, octave=0, volume=1.0):
    precedente = None
    for mesure, temps, m, duree in lire(partie):
        m += 12 * octave
        poser("sifflet", siffle(m, duree * TEMPS, precedente), debut + mesure, temps, 0.30 * volume, -0.08)
        precedente = m if duree < 1 else None


def melodie_marimba(partie, debut, octave=0, volume=1.0, pan=0.18):
    for mesure, temps, m, duree in lire(partie):
        m += 12 * octave
        poser("marimba", marimba(m), debut + mesure, temps, 0.42 * volume, pan)
        if duree > 1:  # trémolo tranquille sur les notes tenues
            for i in range(1, int(duree * 2)):
                poser("marimba", marimba(m), debut + mesure, temps + i / 2, 0.16 * volume, pan)


def gougou(mesure, temps, bas, haut, volume=1.0):
    """« Gou-gou ! », à deux petites voix."""
    for m, monte, decalage in ((bas, 0, 0), (haut, 1.0, 0.5)):
        duree = 0.20 if decalage == 0 else 0.34
        for ecart, pan in ((0, -0.35), (0.09, 0.30)):
            poser("voix", gou(note(m) + ecart, duree, monte), mesure, temps + decalage, 0.22 * volume, pan, 0.007)


def composer():
    # --- Ukulélé : bas, « tchk », haut, bas, « tchk », haut.
    for mesure in range(MESURES):
        if mesure == PAUSE:
            motif = [(0, "bas", 1.0)]
        elif mesure == MESURES - 1:
            motif = [(0, "bas", 1.0), (1.5, "haut", 0.7), (2, "bas", 0.8)]
        elif mesure >= DEBUT_C:
            motif = [(0, "bas", 0.8), (1.5, "haut", 0.7), (2.5, "haut", 0.7), (3.5, "haut", 0.45)]
        else:
            motif = [(0, "bas", 0.8), (1, "tchk", 1), (1.5, "haut", 0.75),
                     (2.5, "haut", 0.6), (3, "tchk", 1), (3.5, "haut", 0.65)]
        for temps, geste, force in motif:
            cordes = [note(n) for n in accord(mesure, temps)[2].split()]
            if geste == "haut":
                cordes = cordes[::-1][:3]
            for i, m in enumerate(cordes):
                son = corde(m, 1.1, i + int(temps * 2))
                if geste == "tchk":
                    son = son[:2400] * np.exp(-np.arange(2400) / 500)
                poser("ukulele", son, mesure, temps + i * 0.022, 0.15 * force, 0.38, 0.002)

    # --- Tuba : pompe sur 1 et 3, avec des petites levées.
    for mesure in range(MESURES):
        if mesure == PAUSE:
            poser("tuba", tuba(note("C3"), 0.18), mesure, 0, 0.40)
            continue
        f1, q1 = (note(n) for n in accord(mesure, 0)[:2])
        f3, q3 = (note(n) for n in accord(mesure, 2)[:2])
        deux = " " in GRILLE[mesure]
        suivante = note(accord(mesure + 1, 0)[0])
        if mesure >= DEBUT_C:
            notes = [(0, f1, 0.75), (1.5, q1, 0.25), (2, f3 if deux else f1, 0.6)]
        else:
            notes = [(0, f1, 0.34), (2, f3 if deux else q1, 0.34)]
            if mesure % 4 == 3:  # montée vers la mesure suivante
                notes += [(3, suivante - 2, 0.2), (3.5, suivante - 1, 0.2)]
            elif mesure % 2:
                notes += [(3.5, suivante - 1 if suivante != f1 else q1, 0.18)]
        for temps, m, duree in notes:
            poser("tuba", tuba(m, duree), mesure, temps, 0.40 if temps in (0, 2) else 0.30)

    # --- Piano électrique : discret en A, au premier plan dans le pont planant.
    for mesure in range(MESURES):
        if mesure == PAUSE:
            coups = [(0, 0.3, 0.8)]
        elif mesure >= DEBUT_C:
            coups = [(0, 2.2, 0.7), (2.5, 0.9, 0.5)] if " " not in GRILLE[mesure] else [(0, 1.0, 0.7), (2, 0.5, 0.6)]
        elif mesure >= DEBUT_B and mesure < DEBUT_A3:
            coups = [(0, 2.0, 0.75)] if " " not in GRILLE[mesure] else [(0, 1.0, 0.75), (2, 1.0, 0.75)]
        else:
            coups = [(0.5, 0.5, 0.45), (2.5, 0.7, 0.5)]
        for temps, duree, force in coups:
            for i, n in enumerate(accord(mesure, temps)[3].split()):
                poser("rhodes", rhodes(note(n), duree), mesure, temps, 0.085 * force, -0.45 + 0.1 * i)

    # --- Percussions.
    for mesure in range(MESURES):
        if mesure == PAUSE:
            poser("batterie", caisse_grave(), mesure, 0, 0.5)
            continue
        calme = mesure >= DEBUT_C
        for temps in (0, 2.5) if calme else (0, 2):
            poser("batterie", caisse_grave(), mesure, temps, 0.42 if temps == 0 else 0.32)
        for temps in (1, 3):
            poser("batterie", claquement(), mesure, temps, 0.40 if calme else 0.5, 0.12)
        for i in range(8):
            accent = 0.16 if i % 2 else 0.09
            poser("batterie", oeuf(i % 2 == 0), mesure, i / 2, accent * (0.7 if calme else 1), -0.35, 0.003)
        if mesure % 8 == 7:  # petit roulement de blocs de bois
            for i, f in enumerate((1100, 820, 1100, 620)):
                poser("batterie", bloc(f), mesure, 2 + i / 2, 0.13, (-0.5, 0, 0.5, 0)[i])
        elif mesure % 4 == 1:
            poser("batterie", bloc(900), mesure, 3.5, 0.10, 0.5)

    # --- A : marimba et sifflet à l'unisson, la voix répond.
    melodie_marimba(THEME, 0)
    melodie_sifflee(THEME, 0, 0, 0.75)
    gougou(1, 3, "A4", "D5")
    gougou(3, 3, "G4", "C5")
    gougou(7, 2.5, "C5", "F5")

    # --- A : le trombone bouché prend le thème à l'octave, le marimba brode.
    for mesure, temps, m, duree in lire(THEME):
        poser("trombone", wah(m - 12, max(duree, 0.45) * TEMPS), 8 + mesure, temps, 0.20, -0.12)
    for mesure in range(8, 15):
        for i, temps in enumerate((0.5, 1.5, 2.5, 3.5)):
            sons = [note(n) + 12 for n in accord(mesure, temps)[3].split()]
            poser("marimba", marimba(sons[(i * 3 + mesure) % 4]), mesure, temps, 0.24, 0.45)
    gougou(9, 3, "A4", "D5")
    gougou(11, 3, "G4", "C5")
    poser("trombone", wah(note("C4"), 0.30), 15, 2.5, 0.20, -0.2)
    poser("trombone", wah(note("C4"), 0.85, 3.5), 15, 3, 0.22, -0.2)

    # --- B : sifflement rêveur, trombone en soutien, puis le klaxon dans le silence.
    melodie_sifflee(PONT, DEBUT_B, 0, 1.0)
    melodie_marimba({k: v for k, v in PONT.items() if k >= 4}, DEBUT_B, -1, 0.6)
    for mesure, nom in enumerate(("F4", "G4", "E4", "F4")):
        poser("trombone", wah(note(nom), 0.5), DEBUT_B + mesure, 2.5, 0.10, 0.3)
        poser("trombone", wah(note(nom) - 1, 0.5, 1), DEBUT_B + mesure, 3.5, 0.08, 0.3)
    poser("bruitages", pouet(note("A3"), 0.13), PAUSE, 1.5, 0.16, 0.15)
    poser("bruitages", pouet(note("A3"), 0.26), PAUSE, 2, 0.18, 0.15)
    poser("bruitages", flute_a_coulisse(note("C5"), note("A5"), 0.55), PAUSE, 3, 0.07, -0.2)

    # --- A : tout le monde.
    melodie_marimba(THEME, DEBUT_A3, -1, 0.7)
    melodie_sifflee(THEME, DEBUT_A3, 0, 1.0)
    for mesure in (1, 3, 5):
        fond = note(("A4", "G4", "F#4")[mesure // 2])
        poser("trombone", wah(fond - 12, 0.4), DEBUT_A3 + mesure, 0.5, 0.11, 0.3)
        poser("trombone", wah(fond - 12, 0.6, 1.5), DEBUT_A3 + mesure, 1.5, 0.11, 0.3)
    gougou(DEBUT_A3 + 1, 3, "A4", "D5")
    gougou(DEBUT_A3 + 3, 3, "G4", "C5")
    gougou(DEBUT_A3 + 7, 2.5, "C5", "F5")

    # --- C : pont planant, bulles et guimbarde.
    melodie_sifflee(PLANANT, DEBUT_C, 0, 0.85)
    for mesure in range(8):
        sons = [note(n) + 12 for n in accord(DEBUT_C + mesure, 0)[3].split()]
        fin = 4 if mesure == 7 else 8
        for i, k in enumerate((0, 1, 2, 3, 2, 1, 3, 2)[:fin]):
            poser("marimba", marimba(sons[k]), DEBUT_C + mesure, i / 2, 0.28 if i % 2 else 0.20, 0.4)
        if mesure in (0, 2, 4):
            for i in range(3):
                poser("bruitages", bulle(380 + 90 * i, 1000 + 260 * i), DEBUT_C + mesure, 3 + i * 0.33, 0.10, (-0.6, 0.1, 0.6)[i])
    gougou(DEBUT_C + 1, 0, "F4", "Bb4", 0.8)
    gougou(DEBUT_C + 3, 0, "D5", "Bb4", 0.8)
    gougou(DEBUT_C + 6, 2.5, "A4", "C5", 0.9)
    poser("bruitages", boing(note("F2")), DEBUT_C + 7, 2, 0.10, -0.3)


# -------------------------------------------------------------------- mixage

REVERB = {"sifflet": 0.30, "marimba": 0.16, "ukulele": 0.10, "tuba": 0.05, "rhodes": 0.22,
          "batterie": 0.08, "voix": 0.28, "trombone": 0.20, "bruitages": 0.20}
NIVEAU = {"sifflet": 0.45, "marimba": 0.50, "ukulele": 1.9, "tuba": 0.80, "rhodes": 1.1,
          "batterie": 1.2, "voix": 1.0, "trombone": 1.3, "bruitages": 0.6}


def reverberer(x):
    """Petite pièce chaleureuse, par convolution circulaire."""
    n = int(1.1 * SR)
    t = np.arange(n) / SR
    g = np.random.default_rng(3)
    sortie = np.zeros_like(x)
    for canal in range(2):
        rep = filtre(g.normal(0, 1, n), 4500, "lowpass", 1) * np.exp(-t / 0.24)
        rep = filtre(rep, 220, "highpass", 1)
        rep[:int(0.012 * SR)] = 0
        rep /= np.sqrt(np.sum(rep ** 2))
        sortie[:, canal] = np.fft.irfft(np.fft.rfft(x[:, canal]) * np.fft.rfft(rep, N), N)
    return sortie


def mixer():
    sec, envoi = np.zeros((N, 2)), np.zeros((N, 2))
    for nom, piste in pistes.items():
        if nom == "ukulele":
            piste = filtre(np.vstack([piste[-SR:], piste]).T, 6000, "lowpass", 1).T[SR:]
        piste = pistes[nom] = piste * NIVEAU[nom]
        sec += piste
        envoi += piste * REVERB[nom]
    mix = sec + reverberer(envoi)
    mix -= mix.mean(axis=0)
    mix *= 0.10 / np.sqrt(np.mean(mix ** 2))
    mix = np.tanh(mix * 0.9) / 0.9  # arrondit les crêtes
    return mix * min(1, 0.84 / np.max(np.abs(mix)))


def exporter(chemin):
    import soundfile as sf
    mix = mixer()
    chemin.parent.mkdir(parents=True, exist_ok=True)
    with sf.SoundFile(chemin, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=0.55) as f:
        for i in range(0, N, 4096):  # par blocs : libsndfile plante sur un gros bloc Vorbis
            f.write(mix[i:i + 4096])
    print(f"{chemin} : {N / SR:.1f} s, {chemin.stat().st_size // 1024} Kio")
    if "--pistes" in sys.argv:
        dossier = Path(sys.argv[sys.argv.index("--pistes") + 1])
        dossier.mkdir(parents=True, exist_ok=True)
        for nom, piste in pistes.items():
            sf.write(dossier / f"{nom}.wav", piste, SR)
        sf.write(dossier / "mix.wav", mix, SR)


if __name__ == "__main__":
    composer()
    exporter(SORTIE)
