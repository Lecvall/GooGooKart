#!/usr/bin/env python3
"""Vérifie le refus de build avant réplication, puis une connexion compatible."""
import os
import hashlib
from contextlib import ExitStack
from pathlib import Path
from subprocess import Popen
from tempfile import TemporaryDirectory

from essai_reseau import PROJET, arreter, attendre


def essayer():
    with TemporaryDirectory() as dossier, ExitStack() as ressources:
        def lancer(nom, build, *arguments, port="19438", **environnement):
            journal = Path(dossier) / nom
            sortie = ressources.enter_context(journal.open("w"))
            processus = Popen(["godot", "--headless", "--audio-driver", "Dummy", "--path", PROJET,
                              "--", "--journal", *arguments], stdout=sortie, stderr=sortie,
                             env=dict(os.environ, GOOGOO_PORT=port, GOOGOO_NOM="Version privée",
                                      GOOGOO_VERSION_TEST=build, **environnement))
            ressources.callback(arreter, processus)
            return journal, processus

        serveur, processus = lancer("serveur", "actuelle", "--serveur", "--bots", "0")
        attendre(serveur, "Serveur WebSocket", processus)
        ancien, client = lancer("ancien", "ancienne", "--rejoindre", "ws://127.0.0.1:19438", "--pseudo", "Ancien")
        attendre(ancien, "Version différente du serveur (toi : ancienne, serveur : actuelle). Mets à jour le jeu.", client)
        assert "Arrivée" not in ancien.read_text(), ancien.read_text()
        assert "Arrivée Ancien" not in serveur.read_text(), serveur.read_text()
        arreter(client)
        compatible, client = lancer("compatible", "actuelle", "--rejoindre", "ws://127.0.0.1:19438", "--pseudo", "Compatible")
        attendre(compatible, "Arrivée Compatible", client)
        attendre(serveur, "Arrivée Compatible", processus)
        protege, processus = lancer("protege", "actuelle", "--serveur", "--bots", "0", port="19439",
                                   GOOGOO_SEL="sel-essai", GOOGOO_EMPREINTE=hashlib.sha256(b"sel-essaisauce").hexdigest())
        attendre(protege, "Serveur WebSocket", processus)
        refus, client_refuse = lancer("secret-faux", "actuelle", "--rejoindre", "ws://127.0.0.1:19439",
                                     "--pseudo", "Refus", GOOGOO_SECRET_CLIENT="faux")
        attendre(refus, "Mot de passe incorrect.", client_refuse)
        accepte, client_accepte = lancer("secret-bon", "actuelle", "--rejoindre", "ws://127.0.0.1:19439",
                                        "--pseudo", "Secret", GOOGOO_SECRET_CLIENT="sauce")
        attendre(accepte, "Arrivée Secret", client_accepte)
        for journal in (serveur, ancien, compatible, protege, refus, accepte):
            assert "ERROR:" not in journal.read_text(), journal.read_text()
        print("OK : build différent refusé avant apparition, message natif correct ; build identique admis ; secret correct admis et secret incorrect refusé.")


if __name__ == "__main__":
    essayer()
