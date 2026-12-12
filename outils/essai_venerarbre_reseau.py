#!/usr/bin/env python3
"""Essai local réel : un serveur WebSocket, sept clients puis un huitième tardif."""
import argparse
import os
from pathlib import Path
import socket
import subprocess
import tempfile
import time


def main():
    options = argparse.ArgumentParser(description=__doc__)
    options.add_argument("--godot", default=str(Path.home() / ".local/bin/godot"))
    options.add_argument("--journaux", type=Path)
    options.add_argument("--verbose", action="store_true")
    args = options.parse_args()
    projet = Path(__file__).resolve().parents[1] / "goo-goo-kart"
    dossier = args.journaux or Path(tempfile.mkdtemp(prefix="venerarbre-reseau-"))
    dossier.mkdir(parents=True, exist_ok=True)
    with socket.socket() as reservation:
        reservation.bind(("127.0.0.1", 0))
        port = reservation.getsockname()[1]
    processus = []
    fichiers = []

    def lancer(nom, serveur=False):
        sortie = (dossier / f"{nom}.log").open("w")
        fichiers.append(sortie)
        env = dict(os.environ, GOOGOO_PORT=str(port), VENERARBRE_PAIR=nom)
        commande = [args.godot, "--headless", "--audio-driver", "Dummy", "--path", str(projet),
                    "--max-fps", "60", "--script", "res://tests/essai_venerarbre_reseau.gd",
                    "--", "--bots", "0"]
        if serveur:
            commande.append("--serveur-essai")
        if args.verbose:
            commande.insert(1, "--verbose")
        pair = subprocess.Popen(commande, stdout=sortie, stderr=subprocess.STDOUT, env=env)
        processus.append(pair)
        return pair

    def attendre(texte, limite=35):
        fin = time.monotonic() + limite
        while time.monotonic() < fin:
            journal = (dossier / "serveur.log").read_text()
            if texte in journal:
                return
            if processus[0].poll() is not None:
                raise RuntimeError(f"Serveur arrêté avant {texte}:\n{journal}")
            time.sleep(0.1)
        raise RuntimeError(f"Délai dépassé: {texte}\n{journal}")

    try:
        serveur = lancer("serveur", True)
        attendre("Serveur WebSocket")
        for i in range(7):
            lancer(str(i + 1))
        attendre("MARQUE_LATE")
        lancer("8")
        attendre("SUCCÈS Vénérarbre WebSocket", 45)
        for pair in processus:
            assert pair.wait(timeout=8) == 0, "Un pair a terminé en échec"
        for journal in sorted(dossier.glob("*.log")):
            contenu = journal.read_text()
            assert "ERROR:" not in contenu and "SCRIPT ERROR" not in contenu, contenu
            assert "FIN ESSAI code=0" in contenu, f"Fin absente de {journal}"
        print((dossier / "serveur.log").read_text())
        print(f"Neuf processus terminés avec code 0, zéro erreur RPC/script. Journaux : {dossier}")
    finally:
        for pair in processus:
            if pair.poll() is None:
                pair.terminate()
        for pair in processus:
            try:
                pair.wait(timeout=3)
            except subprocess.TimeoutExpired:
                pair.kill()
                pair.wait()
        for fichier in fichiers:
            fichier.close()
        print(f"Journaux conservés : {dossier}")


if __name__ == "__main__":
    main()
