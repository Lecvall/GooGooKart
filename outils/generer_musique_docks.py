#!/usr/bin/env python3
"""Musique des Docks salés : chant de marins goofy, avec les instruments des deux autres musiques.

    uv run --with numpy --with scipy --with soundfile outils/generer_musique_docks.py

48 mesures de 4 temps ternaires (12/8) à 120 bpm (96 s), en boucle, en ré :
corne de brume, A A B, la grue soulève un conteneur et le lâche, puis A B un ton plus haut.
"""
from pathlib import Path

import numpy as np

import generer_musique as g
from generer_musique import (SR, axe, bloc, bulle, caisse_grave, claquement, corde, enveloppe, filtre,
                             flute_a_coulisse, formants, gou, hz, marimba, note, oeuf, phase, poser,
                             pouet, siffle, tuba, wah)
from generer_musique_bouing import balai, canard, cymbale, kazoo, prout, ressort, saut

g.BPM = 120
g.TEMPS = TEMPS = 60 / g.BPM
g.MESURES = MESURES = 48
g.N = round(MESURES * 4 * TEMPS * SR)
g.SWING = 0.5  # les croches sont déjà ternaires : une case = un tiers de temps
g.REVERB = dict(accordeon=0.16, pompe=0.10, tuba=0.04, ukulele=0.08, fut=0.18, marimba=0.14, kazoo=0.12,
                sifflet=0.28, trombone=0.18, voix=0.20, equipage=0.28, ressort=0.14, batterie=0.10,
                corne=0.40, mouettes=0.45, grue=0.16, bruitages=0.16)
g.NIVEAU = {nom: 1.0 for nom in g.REVERB} | dict(pompe=2.2, trombone=1.4, ukulele=1.2, equipage=0.8, corne=0.65, fut=0.85)
SORTIE = Path(__file__).resolve().parents[1] / "goo-goo-kart/ui/musique/docks.ogg"
alea = np.random.default_rng(23)

INTRO, A1, A2, B1, GRUE, A3, B2 = 0, 4, 12, 20, 28, 32, 40


# ------------------------------------------------------- instruments du port

def accordeon(m, duree):
    """Trois lames désaccordées (musette) et une à l'octave grave."""
    t = axe(duree + 0.04)
    soufflet = 1 + 0.10 * np.sin(2 * np.pi * 5.2 * t)
    son = np.zeros(len(t))
    for i, (ecart, gain) in enumerate(((-0.13, 0.8), (0, 1.0), (0.15, 0.8), (-12.03, 0.55))):
        f = hz(m + ecart - 0.35 * np.exp(-t / 0.018))
        p = phase(f) + i * 1.7
        for h in range(1, int(min(16, 8500 / hz(m + ecart))) + 1):
            son += gain * np.sin(h * p + h * h * 0.6) / h ** (0.75 if h % 2 else 1.15)
    clavier = filtre(alea.normal(0, 1, len(t)), [1500, 4000], "bandpass", 1) * np.exp(-t / 0.006)
    return (son * 0.5 + 0.4 * clavier) * soufflet * enveloppe(len(t), 0.016, 0.05)


def fut(m):
    """Vieux baril de pétrole accordé, façon steel-drum."""
    t = axe(0.75)
    f = hz(m + 0.25 * np.exp(-t / 0.03))
    p = phase(f)
    son = np.sin(p) * np.exp(-t / 0.22)
    son += 0.55 * np.sin(2 * p) * np.exp(-t / 0.16) * (1 - 0.7 * np.exp(-t / 0.012))
    son += 0.30 * np.sin(3.01 * p) * np.exp(-t / 0.09) + 0.12 * np.sin(4.17 * p) * np.exp(-t / 0.05)
    son += 0.10 * filtre(alea.normal(0, 1, len(t)), [900, 3500], "bandpass", 1) * np.exp(-t / 0.007)
    return son * enveloppe(len(t), 0.002, 0.15)


def bidon(m=45, force=1.0):
    """Coup de pied dans un bidon vide : « bong »."""
    t = axe(0.35)
    f = hz(m)
    son = sum(a * np.sin(2 * np.pi * f * r * t * (1 + 0.04 * np.exp(-t / 0.02))) * np.exp(-t / d)
              for r, a, d in ((1, 1, .10), (1.62, .7, .08), (2.41, .5, .06), (3.93, .4, .05), (6.1, .25, .03)))
    return force * son * enveloppe(len(t), 0.001, 0.08)


def chaine():
    """Un bout de chaîne secoué sur le contretemps."""
    t = axe(0.16)
    son = np.zeros(len(t))
    for i, f in enumerate(alea.uniform(3200, 8200, 7)):
        k = int(i * 0.006 * SR)
        son[k:] += np.sin(2 * np.pi * f * t[:len(t) - k]) * np.exp(-t[:len(t) - k] / 0.02)
    return son * 0.4 * enveloppe(len(t), 0.001, 0.04)


def patatras():
    """Un conteneur tombe de haut."""
    t = axe(1.9)
    son = sum(a * np.sin(2 * np.pi * f * t + i) * np.exp(-t / d) for i, (f, a, d) in enumerate((
        (74, 1.3, .30), (113, 1, .55), (187, .9, .50), (271, .8, .48), (389, .7, .42), (523, .6, .36),
        (801, .5, .30), (1193, .4, .24), (1777, .3, .18), (2671, .25, .12))))
    tole = filtre(alea.normal(0, 1, len(t)), [400, 5000], "bandpass", 1)
    son += 1.6 * tole * np.exp(-t / 0.10)
    son *= 1 + 0.4 * np.sin(2 * np.pi * 17 * t * np.exp(-t / 2)) * np.exp(-t / 0.5)
    return np.tanh(son * 0.5) * enveloppe(len(t), 0.001, 0.5)


def cloche_de_bord(m=81):
    t = axe(1.6)
    f = hz(m)
    return sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / d) for r, a, d in (
        (0.5, .4, .6), (1, 1, .55), (1.19, .5, .4), (1.56, .3, .25), (2.0, .5, .3), (2.74, .25, .12), (4.1, .15, .05)))


def corne(m, duree):
    """Corne de brume qui a un peu trop mangé."""
    t = axe(duree)
    u = t / duree
    son = np.zeros(len(t))
    for ecart in (0, 0.12, 7.02):
        f = hz(m + ecart - 3.5 * np.exp(-t / 0.07) - 5 * np.clip((u - 0.85) / 0.15, 0, 1) ** 2)
        son += formants(f, [(230, 130, 1.0), (520, 160, 0.8), (1100, 300, 0.35)], 22) * (0.6 if ecart > 5 else 1)
    return np.tanh(son * 0.7) * enveloppe(len(t), 0.05, 0.10)


def mouette(m=86, duree=0.2):
    """« Kia ! » moqueur."""
    t = axe(duree)
    u = t / duree
    f = hz(m - 4 + 6 * np.sin(np.pi * np.clip(u * 1.15, 0, 1)) ** 0.7 - 7 * u ** 3)
    son = formants(f, [(1500 + 900 * np.sin(np.pi * u), 350, 1.0), (3300, 600, 0.7)], 7)
    rape = 1 + 0.5 * np.sin(2 * np.pi * 68 * t)
    return np.tanh(1.6 * son) * rape * enveloppe(len(t), 0.02, 0.06)


def ohe(m, taille=1.0, o=0.16, e=0.42):
    """Un marin crie « o-hé ! ». taille : 0,9 costaud, 1,3 moussaillon."""
    t = axe(o + e)
    passe = 1 / (1 + np.exp(-(t - o) / 0.012))
    h = np.exp(-((t - o) / 0.022) ** 2)
    fin = np.clip((t - o) / e, 0, 1)
    f = hz(m - 5 * (1 - passe) - 1.0 * np.exp(-t / 0.03) + 0.3 * passe * np.sin(2 * np.pi * 6 * t) - 3 * fin ** 4)
    son = formants(f, [(taille * (440 - 40 * passe), 85, 1.0), (taille * (820 + 1180 * passe), 140, 0.75),
                       (taille * 2650, 240, 0.28)], 26)
    souffle = filtre(alea.normal(0, 1, len(t)), [900, 3000], "bandpass", 1)
    return (son * (1 - 0.75 * h) + 0.5 * h * souffle) * enveloppe(len(t), 0.02, 0.12)


def moteur_de_grue(duree, de=38, a=58):
    """Treuil poussif qui monte, monte, monte."""
    t = axe(duree)
    u = t / duree
    cahot = 1 + 0.5 * np.sin(phase(7 + 15 * u))
    f = hz(de + (a - de) * u ** 1.4 + 0.35 * np.sin(phase(7 + 15 * u)))
    son = formants(f, [(500 + 700 * u, 250, 1.0), (1800, 400, 0.4)], 24)
    return son * cahot * enveloppe(len(t), 0.15, 0.03) * (0.5 + 0.5 * u)


def bip(m=86, duree=0.16):
    """Bip de recul."""
    t = axe(duree)
    p = 2 * np.pi * hz(m) * t
    return (np.sin(p) + 0.25 * np.sin(3 * p)) * enveloppe(len(t), 0.004, 0.02)


def couic(m=88, duree=0.22):
    """Poulie mal graissée."""
    t = axe(duree)
    u = t / duree
    f = hz(m + 5 * np.sin(np.pi * u) + 0.6 * np.sin(2 * np.pi * 31 * t))
    p = phase(f)
    return (np.sin(p) + 0.5 * np.sin(2 * p)) * enveloppe(len(t), 0.03, 0.06)


# --------------------------------------------------------------- partition

# Basse, contre-basse, accords de l'accordéon, ukulélé.
ACCORDS = {
    "Dm":  ("D3", "A2", "A3 D4 F4", "A4 D4 F4 A4"),  "C":   ("C3", "G2", "G3 C4 E4", "G4 C4 E4 G4"),
    "F":   ("F2", "C3", "A3 C4 F4", "A4 C4 F4 A4"),  "Bb":  ("Bb2", "F2", "Bb3 D4 F4", "Bb4 D4 F4 Bb4"),
    "A7":  ("A2", "E3", "A3 C#4 G4", "G4 C#4 E4 A4"), "C7":  ("C3", "G2", "Bb3 C4 E4", "G4 C4 E4 Bb4"),
    "Bbm": ("Bb2", "F2", "Bb3 Db4 F4", "Bb4 Db4 F4 Bb4"), "G7":  ("G2", "D3", "B3 D4 F4", "G4 D4 F4 B4"),
}
A = ["Dm", "C", "Dm", "F C", "Dm", "C", "Bb A7", "Dm"]
B = ["F", "Bb F", "F", "C7", "F", "Bb Bbm", "F C7", "F"]
# Le tout dernier accord, monté d'un ton, devient un la 7 qui ramène au début.
GRILLE = ["Dm", "Dm", "C", "A7"] + A + A + B + ["Dm"] * 4 + A + B[:-1] + ["F G7"]

# Une ligne par mesure, douze cases : « note:cases », R pour un silence.
COUPLET = """
D5:2 A4:1 D5:2 E5:1 F5:1 E5:1 F5:1 D5:2 R:1
E5:2 C5:1 E5:2 F5:1 G5:1 F5:1 E5:1 C5:2 R:1
D5:2 E5:1 F5:2 G5:1 A5:2 D6:1 A5:2 F5:1
A5:2 F5:1 C5:2 F5:1 E5:2 R:4
D5:2 A4:1 D5:2 E5:1 F5:1 E5:1 F5:1 A5:2 R:1
G5:2 E5:1 C5:2 E5:1 G5:1 F5:1 E5:1 C5:2 D5:1
F5:2 D5:1 Bb4:2 D5:1 E5:1 F5:1 E5:1 C#5:2 A4:1
D5:2 F5:1 E5:1 D5:1 C#5:1 D5:2 R:4
"""
REFRAIN = """
C5:2 F5:1 A5:3 G5:2 F5:1 A5:3
Bb5:2 A5:1 G5:2 F5:1 A5:2 R:4
C5:2 F5:1 A5:3 C6:2 A5:1 F5:3
G5:2 A5:1 G5:2 E5:1 C5:2 R:4
C5:2 F5:1 A5:3 G5:2 F5:1 A5:3
Bb5:2 C6:1 D6:3 Db6:2 C6:1 Bb5:3
A5:2 F5:1 C5:2 F5:1 E5:1 F5:1 G5:1 C5:2 E5:1
F5:2 A5:1 G5:1 F5:1 E5:1 F5:2 R:4
"""


def lire(partie):
    for mesure, ligne in enumerate(partie.strip().splitlines()):
        case = 0
        for evenement in ligne.split():
            nom, cases = evenement.split(":")
            if nom != "R":
                yield mesure, case / 3, note(nom), int(cases) / 3
            case += int(cases)
        assert case == 12, ligne


def ton(mesure):
    return 2 if mesure % MESURES >= A3 else 0


def accord(mesure, temps):
    mesure %= MESURES
    noms = GRILLE[mesure].split()
    basse, quinte, lames, cordes = ACCORDS[noms[min(int(temps // 2), len(noms) - 1)]]
    t = ton(mesure)
    return note(basse) + t, note(quinte) + t, [note(n) + t for n in lames.split()], [note(n) + t for n in cordes.split()]


def chanter(piste, instrument, partie, debut, octave=0, volume=0.2, pan=0.0, tenue=0.86):
    """Joue une mélodie entière ; instrument(midi, secondes) rend un son."""
    for mesure, temps, m, duree in lire(partie):
        son = instrument(m + ton(debut) + 12 * octave, duree * TEMPS * tenue)
        poser(piste, son, debut + mesure, temps, volume, pan)


def equipage(mesure, temps, m, volume=1.0):
    """Tout l'équipage crie « ohé ! » ; temps est celui du « hé »."""
    m += ton(mesure)
    for ecart, taille, pan, fort in ((-12, 0.88, -0.5, 1.0), (-11.9, 0.95, 0.5, 0.9), (-5, 1.0, 0.15, 0.6), (0.1, 1.3, -0.2, 0.5)):
        poser("equipage", ohe(m + ecart, taille), mesure, temps - 1 / 3, 0.19 * fort * volume, pan, 0.010)


def gougou(mesure, temps, bas, haut):
    for m, monte, decalage, duree in ((bas, 0, 0, 0.16), (haut, 1.5, 2 / 3, 0.32)):
        for ecart, pan in ((0, -0.35), (0.1, 0.35), (-12, 0)):
            poser("voix", gou(note(m) + ton(mesure) + ecart, duree, monte), mesure, temps + decalage, 0.20, pan, 0.007)


def rire_de_mouette(mesure, temps, m=88, nombre=4, pan=0.5, volume=0.10):
    for i in range(nombre):
        poser("mouettes", mouette(m - 1.5 * i, 0.17), mesure, temps + i / 3, volume, pan - 0.15 * i)


def accompagner():
    for mesure in range(MESURES):
        if GRUE <= mesure < A3:
            continue
        refrain = B1 <= mesure < GRUE or mesure >= B2
        deux = " " in GRILLE[mesure]
        if mesure > 0:
            for temps in (0, 2):  # tuba
                basse, quinte, *_ = accord(mesure, temps)
                poser("tuba", tuba(basse if temps == 0 or deux else quinte, 0.24), mesure, temps, 0.36)
            if mesure % 2:  # petite marche vers la mesure suivante
                suivante = accord(mesure + 1, 0)[0]
                if mesure + 1 != GRUE:
                    poser("tuba", tuba(suivante - 2, 0.12), mesure, 3 + 1 / 3, 0.26)
                    poser("tuba", tuba(suivante - 1, 0.12), mesure, 3 + 2 / 3, 0.28)
            for temps in (1, 1 + 2 / 3, 3, 3 + 2 / 3):  # la pompe : poum, pa, di-poum, pa, di
                _, _, lames, cordes = accord(mesure, temps)
                fort = 1.0 if temps in (1, 3) else 0.55
                for i, m in enumerate(lames):
                    poser("pompe", accordeon(m, 0.09), mesure, temps, 0.055 * fort, -0.35, 0.002)
                for i, m in enumerate(cordes if fort == 1 else cordes[:1:-1]):
                    son = corde(m, 0.6, i)[:int(0.2 * SR)]
                    poser("ukulele", son * enveloppe(len(son), 0.001, 0.1), mesure, temps + i * 0.02, 0.16 * fort, 0.45, 0.002)
        # Sabots sur le pont, mains, maracas.
        for temps in (0, 2):
            poser("batterie", caisse_grave(), mesure, temps, 0.50)
            poser("batterie", bidon(40), mesure, temps, 0.06, 0.2)
        for temps in (1, 3):
            poser("batterie", claquement(), mesure, temps, 0.34, 0.15)
            poser("batterie", balai(), mesure, temps, 0.20, -0.1)
            if refrain:
                poser("batterie", chaine(), mesure, temps, 0.16, -0.45)
        for temps in range(4):
            poser("batterie", oeuf(True), mesure, temps, 0.08, -0.35, 0.003)
            poser("batterie", oeuf(), mesure, temps + 2 / 3, 0.15, -0.35, 0.003)
        if mesure % 4 == 3:  # roulement de bidons
            for i in range(3):
                poser("batterie", bidon(47 + 4 * i), mesure, 3 + i / 3, 0.20, -0.5 + 0.5 * i)
        elif mesure % 2:
            poser("batterie", bloc(950), mesure, 3 + 2 / 3, 0.10, 0.5)
    for mesure in (A1, B1, A3, B2):
        poser("batterie", cymbale(), mesure, 0, 0.13, 0.2)


def couplet_repondu(debut):
    equipage(debut + 3, 3, note("C5"))
    gougou(debut + 7, 2 + 2 / 3, "A4", "D5")


def refrain(debut, plein):
    """Le refrain est chanté par l'équipage, entièrement en « gou »."""
    t = ton(debut)
    chanter("accordeon", accordeon, REFRAIN, debut, 0, 0.13, -0.15)
    for mesure, temps, m, duree in lire(REFRAIN):
        long = min(0.45, max(0.15, duree * TEMPS * 0.9))
        for ecart, pan in ((-12, -0.4), (-11.88, 0.4)):
            poser("voix", gou(m + t + ecart, long), debut + mesure, temps, 0.17, pan, 0.008)
    chanter("sifflet", siffle, REFRAIN, debut, 0, 0.14 if plein else 0.08, 0.25)
    for mesure in range(8):  # barils en cascade
        for case, k in ((0, 0), (2, 1), (3, 2), (5, 1), (6, 0), (8, 1), (9, 2), (11, 1)):
            lames = accord(debut + mesure, case / 3)[2]
            poser("fut", fut(lames[k] + 12), debut + mesure, case / 3, 0.13, 0.5 if k % 2 else 0.3)
    equipage(debut + 1, 3, note("C5"), 1.1)
    equipage(debut + 3, 3, note("C5"), 1.1)
    for i, case in enumerate((8, 9)):
        poser("bruitages", pouet(57 + t, 0.10 + 0.08 * i), debut + 7, case / 3, 0.17, 0.3)


def composer():
    accompagner()

    # Le port se réveille : la corne de brume, et un tout petit klaxon qui lui répond.
    poser("corne", corne(note("D2"), 1.15), INTRO, 0, 0.34)
    poser("bruitages", pouet(62, 0.10), INTRO, 3, 0.17, 0.35)
    poser("bruitages", pouet(62, 0.16), INTRO, 3 + 2 / 3, 0.18, 0.35)
    rire_de_mouette(INTRO + 1, 2, 88, 5, 0.6)
    poser("corne", corne(note("C2"), 1.15), INTRO + 2, 0, 0.34)
    poser("bruitages", canard(60, 0.16), INTRO + 2, 3, 0.17, 0.35)
    poser("bruitages", canard(57, 0.24), INTRO + 2, 3 + 2 / 3, 0.17, 0.35)
    equipage(INTRO + 3, 1, note("A4"))
    equipage(INTRO + 3, 2, note("E5"))
    for i, nom in enumerate(("A4", "B4", "C#5")):
        poser("accordeon", accordeon(note(nom), 0.12), INTRO + 3, 3 + i / 3, 0.15, -0.1)
    for temps in (0, 1 / 3):
        poser("bruitages", cloche_de_bord(), A1, temps, 0.07, 0.4)

    # A : l'accordéon présente le thème, le marimba trottine dessus.
    chanter("accordeon", accordeon, COUPLET, A1, 0, 0.17, -0.12)
    chanter("marimba", lambda m, d: marimba(m), COUPLET, A1, 1, 0.12, 0.3)
    couplet_repondu(A1)
    for mesure, m in ((0, 69), (1, 67), (4, 69)):  # petits rebonds dans les silences
        poser("ressort", saut(m), A1 + mesure, 3 + 2 / 3, 0.18, 0.5)

    # A : kazoo fanfaron et barils, avec le trombone qui ronchonne.
    chanter("kazoo", kazoo, COUPLET, A2, -1, 0.15, -0.15)
    chanter("fut", lambda m, d: fut(m), COUPLET, A2, 0, 0.24, 0.25)
    for mesure, nom in ((0, "A3"), (1, "G3"), (4, "A3"), (5, "G3")):
        poser("trombone", wah(note(nom), 0.28), A2 + mesure, 1, 0.13, 0.35)
        poser("trombone", wah(note(nom) + 3, 0.45, 2), A2 + mesure, 3, 0.13, 0.35)
    couplet_repondu(A2)
    rire_de_mouette(A2 + 5, 3, 86, 3, -0.6, 0.08)

    refrain(B1, False)

    # La grue recule (bip, bip), hisse un conteneur… et le lâche.
    for i in range(8):
        poser("grue", bip(), GRUE + i // 4, i % 4, 0.11, 0.2, 0)
    pas = [note("D3") + k for k in (0, 1, 2, 3, 4, 5, 6, 7)]
    for i, m in enumerate(pas):  # sur la pointe des pieds
        poser("tuba", tuba(m, 0.12), GRUE + i // 4, i % 4, 0.32)
        poser("marimba", marimba(m + 24), GRUE + i // 4, i % 4 + 2 / 3, 0.22, (-0.5, 0.5)[i % 2])
        poser("batterie", claquement(), GRUE + i // 4, i % 4 + 2 / 3, 0.16, 0.3)
    poser("grue", moteur_de_grue(9 * TEMPS), GRUE, 0, 0.16, -0.15)
    for i, temps in enumerate((1.33, 3.33, 4.67, 5.67, 6.33, 7, 7.67)):
        poser("grue", couic(84 + i), GRUE, temps, 0.05, 0.5)
    for i in range(18):  # roulement de suspense
        poser("batterie", balai(), GRUE + 1, 2 + i / 6, 0.05 + 0.012 * i, 0, 0.001)
    for i in range(6):
        poser("grue", bip(86 + i), GRUE + 1, 2 + i / 3, 0.09, 0.2, 0)
    poser("batterie", bloc(1400), GRUE + 2, 1, 0.22)  # clic : le crochet s'ouvre
    poser("voix", gou(note("D4"), 0.32, 5), GRUE + 2, 1.5, 0.24, -0.3)
    poser("bruitages", flute_a_coulisse(note("D6"), note("F4"), 1.15 * 2 * TEMPS), GRUE + 2, 2 - 0.3, 0.17)
    poser("grue", patatras(), GRUE + 3, 0, 0.50, 0.1)
    poser("batterie", caisse_grave(), GRUE + 3, 0, 0.7)
    poser("batterie", cymbale(), GRUE + 3, 0, 0.25)
    poser("ressort", ressort(note("D3"), 0.9, 6, 9), GRUE + 3, 1, 0.26, -0.3)
    poser("bruitages", prout(38, 0.28), GRUE + 3, 2, 0.34, 0.2)
    rire_de_mouette(GRUE + 3, 2 + 2 / 3, 89, 3, 0.6)
    for i, nom in enumerate(("B4", "C#5", "D#5")):
        poser("accordeon", accordeon(note(nom), 0.12), GRUE + 3, 3 + i / 3, 0.17, -0.1)
        poser("batterie", bidon(47 + 4 * i), GRUE + 3, 3 + i / 3, 0.2, -0.5 + 0.5 * i)

    # A un ton plus haut : tout l'équipage est à bord.
    for temps in (0, 1 / 3):
        poser("bruitages", cloche_de_bord(83), A3, temps, 0.07, 0.4)
    chanter("accordeon", accordeon, COUPLET, A3, 0, 0.15, -0.12)
    chanter("kazoo", kazoo, COUPLET, A3, -1, 0.10, 0.15)
    chanter("ressort", lambda m, d: ressort(m, max(d, 0.2), 1.5, 16), COUPLET, A3, -1, 0.13, 0.0)
    chanter("marimba", lambda m, d: marimba(m), COUPLET, A3, 1, 0.10, 0.35)
    couplet_repondu(A3)
    for mesure in (0, 1, 4):
        poser("bruitages", canard(62), A3 + mesure, 3 + 2 / 3, 0.14, -0.4)
    poser("corne", corne(note("E2"), 0.7), A3 + 5, 2, 0.20)

    refrain(B2, True)
    for mesure, nom in enumerate(("C4", "D4", "C4", "Bb3")):
        poser("trombone", wah(note(nom) + 2, 0.5), B2 + mesure, 1, 0.10, 0.4)
        poser("trombone", wah(note(nom) + 2, 0.6, 1.5), B2 + mesure, 3, 0.10, 0.4)
    for i in range(4):
        poser("bruitages", bulle(380 + 70 * i, 1000 + 200 * i), B2 + 5, 2 + i / 3, 0.10, -0.6 + 0.4 * i)
    rire_de_mouette(B2 + 7, 3, 88, 3, 0.6, 0.08)


if __name__ == "__main__":
    composer()
    g.exporter(SORTIE)
