"""Chronométrer les vrais départs avec un joueur, sans classement ni service distant."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import threading
import time
from unittest.mock import Mock

RACINE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RACINE))
GODOT = ["nice", "-n", "12", "godot", "--headless", "--audio-driver", "Dummy",
         "--max-fps", "120", "--path", RACINE / "goo-goo-kart", "-s", "tests/defi_or_joueur.gd", "--"]
REFERENCES = {"googoo": 25510, "hmigo": 47438, "blocus_2": 51191, "alpinus": 48701, "voie_lardon": 48632}


class Lecture(BaseHTTPRequestHandler):
    def do_GET(self):
        if not self.path.startswith("/api/classement?"):
            self.send_error(404)
            return
        corps = b'{"top":[],"personnel":null}'
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(corps)))
        self.end_headers()
        self.wfile.write(corps)

    def do_POST(self):
        self.server.ecriture = True
        self.send_error(405)


def preparer(lobby, piste, mode, dossier, annuaire):
    chemin = Path(dossier, mode + "-" + piste)
    chemin.mkdir()
    client = None
    if mode == "solo":
        args = ["--solo", "--mode", "course", "--piste", lobby.PISTES[piste][1],
                "--cylindree", "1000", "--bots", "1", "--bot-or"]
        env = os.environ.copy()
    else:
        with socket.socket() as test:
            test.bind(("127.0.0.1", 0))
            port = test.getsockname()[1]
        # L'annuaire fabrique les arguments de production. Remplacer uniquement
        # le lancement du pack du Pi par celui du projet de travail local.
        lobby.lancer(port, "EssaiLocal", 2, "", piste, lobby.PISTES[piste][0], 1, "normal",
                     mode="Course", cylindree=1000, bot_or=True, speedrun=mode in ("speedrun", "retour-speedrun"))
        appel = lobby.subprocess.Popen.call_args
        commande = appel.args[0]
        args = commande[commande.index("--") + 1:]
        env = appel.kwargs["env"]
        client = GODOT + ["--client-defi"]
    env.update(XDG_DATA_HOME=str(chemin), GOOGOO_PORT_ANNUAIRE=str(annuaire.server_port))
    return chemin, GODOT + args, client, env, mode, piste


def attendre(processus, journal, motif):
    fin = time.monotonic() + 15
    while motif not in journal.read_text():
        if processus.poll() is not None or time.monotonic() > fin:
            raise RuntimeError(journal.read_text())
        time.sleep(0.05)


def mesurer(essai):
    chemin, commande, client, env, mode, piste = essai
    retour = mode.startswith("retour")
    log = chemin / "serveur.log"
    log_client = chemin / "client.log"
    log_premier = chemin / "premier.log"
    pair = premier = None
    with log.open("w") as sortie, log_client.open("w") as sortie_client, log_premier.open("w") as sortie_premier:
        jeu = subprocess.Popen(commande, env=env, stdout=sortie, stderr=subprocess.STDOUT)
        try:
            if client:
                attendre(jeu, log, "Serveur WebSocket")
                if retour:
                    premier = subprocess.Popen([*client, "--ceder"], env=env, stdout=sortie_premier, stderr=subprocess.STDOUT)
                    attendre(premier, log_premier, "Premier inscrit")
                pair = subprocess.Popen(client, env=env, stdout=sortie_client, stderr=subprocess.STDOUT)
            jeu.wait(timeout=110)
            if pair:
                pair.wait(timeout=10)
        finally:
            for proc in (jeu, pair, premier):
                if proc and proc.poll() is None:
                    proc.kill()
                    proc.wait()
    texte = log.read_text() + log_client.read_text() + log_premier.read_text()
    print(chemin.name, texte, flush=True)
    if jeu.returncode or (pair and pair.returncode) or (premier and premier.returncode) or "ERROR:" in texte:
        return False
    bilan = json.loads(next(ligne[5:] for ligne in texte.splitlines() if ligne.startswith("DÉFI ")))
    return (bilan["piste"] == piste and bilan["speedrun"] == mode.endswith("speedrun")
            and bilan["solo"] == (mode == "solo") and bilan["ms"] <= REFERENCES[piste] * .95
            and bilan["bot"] == (2 if retour else 1)
            and bilan["joueur"] == (1 if retour else 2) and not bilan["replacements"])


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--modes", nargs="+", choices=["solo", "salon", "speedrun", "retour", "retour-speedrun"],
                        default=["solo", "salon", "speedrun", "retour", "retour-speedrun"])
    parser.add_argument("--pistes", nargs="+", choices=REFERENCES, default=list(REFERENCES))
    parser.add_argument("--jobs", type=int, default=3)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as dossier, ThreadingHTTPServer(("127.0.0.1", 0), Lecture) as annuaire:
        annuaire.ecriture = False
        threading.Thread(target=annuaire.serve_forever, daemon=True).start()
        os.environ["RUNTIME_DIRECTORY"] = dossier
        from salons import lobby

        lobby.subprocess = Mock()
        essais = [preparer(lobby, piste, mode, dossier, annuaire) for mode in args.modes for piste in args.pistes]
        with ThreadPoolExecutor(max_workers=args.jobs) as pool:
            succes = list(pool.map(mesurer, essais))
        annuaire.shutdown()
        if annuaire.ecriture or not all(succes):
            raise SystemExit(1)


if __name__ == "__main__":
    main()
