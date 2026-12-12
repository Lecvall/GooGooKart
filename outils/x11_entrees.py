#!/usr/bin/env python3
"""Injecte de vraies entrées X11 (XTest) pour les bancs navigateur sous Xvfb.

Une commande par ligne sur l'entrée standard :
  abs X Y        déplace le curseur à une position d'écran
  rel DX DY [N [MS]]  N pas relatifs espacés de MS millisecondes
  bouton N 1|0   appuie ou relâche le bouton N
  touche NOM 1|0 appuie ou relâche la touche X11 NOM (ex. v, Escape)
Chaque commande répond « ok » une fois transmise au serveur X.
"""
import ctypes
import sys
import time

x11 = ctypes.CDLL("libX11.so.6")
xtst = ctypes.CDLL("libXtst.so.6")
x11.XOpenDisplay.restype = ctypes.c_void_p
x11.XOpenDisplay.argtypes = [ctypes.c_char_p]
x11.XFlush.argtypes = [ctypes.c_void_p]
x11.XSync.argtypes = [ctypes.c_void_p, ctypes.c_int]
x11.XStringToKeysym.restype = ctypes.c_ulong
x11.XStringToKeysym.argtypes = [ctypes.c_char_p]
x11.XKeysymToKeycode.restype = ctypes.c_ubyte
x11.XKeysymToKeycode.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
xtst.XTestFakeMotionEvent.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_ulong]
xtst.XTestFakeRelativeMotionEvent.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_ulong]
xtst.XTestFakeButtonEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong]
xtst.XTestFakeKeyEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong]

affichage = x11.XOpenDisplay(None)
if not affichage:
    sys.exit("Aucun serveur X (DISPLAY)")
# Sans gestionnaire de fenêtres, le clavier suit le pointeur (PointerRoot).
x11.XSetInputFocus.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_ulong]
x11.XSetInputFocus(affichage, 1, 1, 0)
for ligne in sys.stdin:
    mots = ligne.split()
    if not mots:
        continue
    if mots[0] == "abs":
        xtst.XTestFakeMotionEvent(affichage, -1, int(mots[1]), int(mots[2]), 0)
    elif mots[0] == "rel":
        nombre = int(mots[3]) if len(mots) > 3 else 1
        intervalle = int(mots[4]) if len(mots) > 4 else 0
        for i in range(nombre):
            if intervalle and i:
                time.sleep(intervalle / 1000)
            xtst.XTestFakeRelativeMotionEvent(affichage, int(mots[1]), int(mots[2]), 0)
            if intervalle:
                # Laisser le navigateur traiter ce pas et recentrer le pointeur verrouillé.
                x11.XSync(affichage, 0)
    elif mots[0] == "bouton":
        xtst.XTestFakeButtonEvent(affichage, int(mots[1]), int(mots[2]), 0)
    elif mots[0] == "touche":
        code = x11.XKeysymToKeycode(affichage, x11.XStringToKeysym(mots[1].encode()))
        xtst.XTestFakeKeyEvent(affichage, code, int(mots[2]), 0)
    x11.XSync(affichage, 0)
    print("ok", flush=True)
