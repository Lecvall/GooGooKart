#!/usr/bin/env python3
"""Entrées relatives fractionnaires du banc Firefox, sur un Mutter de test isolé."""
import os
import sys
import time
from pathlib import Path
from gi.repository import Gio, GLib

# Le banc ne doit jamais prendre le pointeur de la session de travail.
if os.environ.get("WAYLAND_DISPLAY") != "ggk-wayland":
    sys.exit("Le banc attend le compositeur privé ggk-wayland")

bus = Gio.bus_get_sync(Gio.BusType.SESSION)
service = "org.gnome.Mutter.RemoteDesktop"
pid, = bus.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
                     "GetConnectionUnixProcessID", GLib.Variant("(s)", (service,)),
                     None, Gio.DBusCallFlags.NONE, 3000, None).unpack()
arguments = Path(f"/proc/{pid}/cmdline").read_bytes().split(b"\0")
if b"--headless" not in arguments or not any(b"ggk-wayland" in arg for arg in arguments):
    sys.exit("Le bus D-Bus doit appartenir au Mutter de test --headless")


def appeler(objet, interface, methode, signature=None, *args):
    parametres = GLib.Variant(signature, args) if signature else None
    return bus.call_sync(service, objet, interface, methode, parametres, None,
                         Gio.DBusCallFlags.NONE, 3000, None)


session, = appeler("/org/gnome/Mutter/RemoteDesktop", service, "CreateSession").unpack()


def entree(methode, signature=None, *args):
    appeler(session, service + ".Session", methode, signature, *args)


entree("Start")
for ligne in sys.stdin:
    commande, *valeurs = ligne.split()
    if commande == "rel":
        dx, dy = map(float, valeurs[:2])
        nombre = int(valeurs[2]) if len(valeurs) > 2 else 1
        intervalle = float(valeurs[3]) / 1000 if len(valeurs) > 3 else 0
        for i in range(nombre):
            if i and intervalle:
                time.sleep(intervalle)
            entree("NotifyPointerMotionRelative", "(dd)", dx, dy)
    elif commande == "abs":
        entree("NotifyPointerMotionRelative", "(dd)", -10000., -10000.)
        time.sleep(.05)  # Deux mouvements distincts malgré le regroupement du compositeur.
        entree("NotifyPointerMotionRelative", "(dd)", *map(float, valeurs))
    elif commande == "bouton":
        bouton = {"1": 0x110, "2": 0x112, "3": 0x111}[valeurs[0]]
        entree("NotifyPointerButton", "(ib)", bouton, valeurs[1] == "1")
    else:
        sys.exit(f"Commande d'entrée inconnue : {commande}")
    print("ok", flush=True)
