"""Marche du Palais d'injustice. uv run --with numpy --with scipy --with soundfile outils/generer_musique_palais.py"""
from pathlib import Path
import numpy as np
from scipy.io.wavfile import write
import generer_musique as g
from generer_musique_mine import basson, timbale

PROJET = Path(__file__).resolve().parents[1] / "goo-goo-kart"


def clavecin(note):
    t = g.axe(.57)
    phase = 2*np.pi*g.hz(note)*t
    corde = sum(np.sin(k*phase)*np.exp(-t*(4.7+k*1.25))/k for k in range(1,8))
    return corde*g.enveloppe(len(t),.002,.08)


def choc(grave):
    t = g.axe(.79 if grave else .16)
    f = 83 if grave else 710
    corps = sum(np.sin(2*np.pi*f*k*t)*np.exp(-t*(5 if grave else 30)*k)/k
                for k in (1,1.56,2.38))
    bruit = g.filtre(np.random.default_rng(42).normal(size=len(t)),2000,"lowpass")
    son = (corps + bruit*np.exp(-t*70)) * g.enveloppe(len(t),.001,.03)
    return son / abs(son).max()


def composer():
    g.MESURES = 16
    g.TEMPS = 60/116
    g.SWING = .52
    g.N = round(g.MESURES*4*g.TEMPS*g.SR)
    g.NIVEAU = dict(clavecin=.80,basson=1,timbales=.6,bois=.6)
    g.REVERB = dict(clavecin=.18,basson=.18,timbales=.3,bois=.22)
    racines = [50,45,50,53,55,50,45,45,53,48,55,50,46,43,45,50]
    for mesure, fondamentale in enumerate(racines):
        tierce = 3 if fondamentale in [50,55,43] else 4
        accord = [0,tierce,7,12]
        for i,k in enumerate([0,2,1,2,3,2,1,2]):
            g.poser("clavecin",clavecin(fondamentale+12+accord[k]),mesure,i/2,.27,-.28)
        for t,intervalle,duree in [(0,0,.4),(1.5,7,.19),(2,tierce,.35),(3.25,7,.18)]:
            if mesure%4==3 and t>2:
                intervalle += 1
            g.poser("basson",basson(fondamentale-12+intervalle,duree),mesure,t,.56,.14)
        g.poser("timbales",timbale(fondamentale-12),mesure,0,.32)
        g.poser("bois",g.bloc(410),mesure,2,.14,.4)
        if mesure%4==3:
            for i in range(3):
                g.poser("timbales",timbale(40+i),mesure,3+i*.25,.09+i*.05)
    g.exporter(PROJET/"ui/musique/palais.ogg")
    for nom,grave in [("toc",False),("coup",True)]:
        write(PROJET/f"assets/arenes/palais/{nom}.wav",g.SR,(choc(grave)*26000).astype("int16"))


if __name__=="__main__":
    composer()
