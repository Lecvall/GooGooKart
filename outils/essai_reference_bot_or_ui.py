"""Classements Bot or : annuaire HTTP local, vrais rendus et navigation Godot.

xvfb-run -a python3 outils/essai_reference_bot_or_ui.py --captures captures/classements-bot-or
Aucun record réel lu ni écrit ; seules les sessions factices peuvent être modifiées.
"""
import argparse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import subprocess
import tempfile
import threading
import time
from urllib.parse import parse_qs, urlparse

RACINE = Path(__file__).resolve().parents[1]
# Jeu de données indépendant de la constante Godot : détecte une référence incorrecte.
REFERENCES = dict(googoo=20925, alpinus=41410, blocus_2=38349, voie_lardon=32949, hmigo=39323)
LONG = "WWWWWWWWWWWWWWWWWWWWWWWW"


def essayer():
    arguments = argparse.ArgumentParser(description=__doc__)
    arguments.add_argument("--captures", type=Path)
    args = arguments.parse_args()
    ecritures = []
    lectures = []

    class Annuaire(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass

        def repondre(self, donnees, statut=200):
            contenu = json.dumps(donnees).encode()
            self.send_response(statut)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(contenu)))
            self.end_headers()
            self.wfile.write(contenu)

        def do_GET(self):
            url = urlparse(self.path)
            q = parse_qs(url.query)
            assert "pseudo" not in q
            pseudo = self.headers.get("Authorization", "").removeprefix("Bearer ")
            lectures.append(self.path)
            if pseudo == "Indisponible":
                self.repondre({}, 503)
            elif url.path == "/api/or":
                self.repondre(dict(circuits=list(range(5)), total=5, debloque=True))
            elif url.path == "/api/classement":
                reference = REFERENCES[q["piste"][0]]
                # Ex æquo humains conservés aux rangs 4, 4, 4 puis 7.
                offsets = [-5000, -4000, -3000, 0, 0, 0, 1000, 2000, 3000, 4000]
                if pseudo == "Premier":
                    offsets = [1000 + i * 100 for i in range(10)]
                elif pseudo in ("Dernier", "Hors top"):
                    offsets = [-2000 + i * 100 for i in range(10)]
                elif pseudo == "Dixieme":
                    offsets = [-2000 + i * 100 for i in range(9)] + [1000]
                elif pseudo == "Milieu":
                    offsets = [-2000 + i * 400 for i in range(10)]
                    offsets[5] = 100
                top = []
                for i, ecart in enumerate(offsets):
                    temps = reference + ecart
                    rang = 1 + sum(o < ecart for o in offsets)
                    top.append(dict(rang=rang, pseudo=pseudo if i == 5 and pseudo != "Hors top" else LONG + str(i),
                                    pilote="dj_alpinus", temps=temps, meilleur=temps // 3, date="2026-12-15"))
                personnel = (dict(rang=14, pseudo=pseudo, temps=reference + 6000)
                             if pseudo == "Hors top" else top[5])
                if pseudo == "Vide":
                    top, personnel = [], None
                self.repondre(dict(top=top, personnel=personnel))
            else:
                self.repondre({}, 404)

        def do_POST(self):
            if self.path == "/api/compte/connexion":
                donnees = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
                self.repondre(dict(pseudo=donnees["pseudo"], jeton=donnees["pseudo"], expiration=int(time.time()) + 90 * 86400))
            elif self.path == "/api/compte/deconnexion":
                self.repondre({})
            else:
                ecritures.append(self.path)
                self.repondre({}, 405)

    with tempfile.TemporaryDirectory(prefix="ggk-reference-or-") as temporaire:
        with ThreadingHTTPServer(("127.0.0.1", 0), Annuaire) as serveur:
            fil = threading.Thread(target=serveur.serve_forever, daemon=True)
            fil.start()
            env = dict(os.environ, XDG_DATA_HOME=temporaire,
                       GGK_UI_URL=f"http://127.0.0.1:{serveur.server_port}/api/salons")
            if args.captures:
                args.captures.mkdir(parents=True, exist_ok=True)
                env["GGK_UI_CAPTURES"] = str(args.captures.resolve())
            commande = ["godot", "--resolution", "1152x648", "--max-fps", "60",
                        "--audio-driver", "Dummy", "--path", str(RACINE / "goo-goo-kart"),
                        "-s", "tests/essai_reference_bot_or_ui.gd"]
            resultat = subprocess.run(commande, env=env, timeout=180, capture_output=True, text=True)
            print(resultat.stdout, end="")
            print(resultat.stderr, end="")
            serveur.shutdown()
            fil.join()
            assert resultat.returncode == 0 and "ERROR:" not in resultat.stderr
            assert "BOT OR UI OK" in resultat.stdout
            assert not ecritures, ecritures
            for cc in (300, 500, 1000):
                assert any(f"cylindree={cc}" in url for url in lectures), cc
            print(f"HTTP local : {len(lectures)} lectures, aucune écriture ni accès aux records réels.")


if __name__ == "__main__":
    essayer()
